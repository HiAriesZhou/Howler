import Foundation
import HowlerCore
import ServiceManagement

enum ShortcutAction: CaseIterable {
    case letter, settings, capture, translate

    var standard: HotKeyCombo {
        switch self {
        case .letter: .standard
        case .settings: .settings
        case .capture: .screenshot
        case .translate: .translate
        }
    }

    var name: String {
        switch self {
        case .letter: "Open \(AppInfo.name)"
        case .settings: "Open Settings"
        case .capture: "Capture and Explain"
        case .translate: "Translate / Look Up"
        }
    }

    var defaultsKey: String {
        switch self {
        case .letter: "hotKey"
        case .settings: "settingsHotKey"
        case .capture: "screenshotHotKey"
        case .translate: "translateHotKey"
        }
    }
}

/// The only persisted state: the model service, its last check, the system prompt's
/// instructions, reply language and shortcuts (UserDefaults), plus the API key (Keychain). Conversations
/// are never stored.
/// The model service is set up from the command line (see `CLI`); this object mirrors it
/// and reloads whenever the command line changes it.
@MainActor
final class AppSettings: ObservableObject {
    enum CheckState: Equatable {
        case unchecked
        case checking
        case passed
        case failed(String)
    }

    @Published private(set) var service: ModelService?
    @Published private(set) var pendingDirectService: ModelService?
    @Published private(set) var hasKey = false
    @Published private(set) var keyAccessError: String?
    @Published private(set) var isSavingAPIKey = false
    @Published private(set) var checkState: CheckState = .unchecked
    @Published private(set) var replyLanguage: String
    @Published private(set) var translationTarget: String
    @Published private(set) var connectionVersion = UUID()
    @Published private(set) var hotKey: HotKeyCombo?
    @Published private(set) var settingsHotKey: HotKeyCombo?
    @Published private(set) var screenshotHotKey: HotKeyCombo?
    @Published private(set) var translateHotKey: HotKeyCombo?
    @Published var screenshotHotKeyRegistered = true
    @Published var settingsHotKeyRegistered = true
    @Published var translateHotKeyRegistered = true
    @Published var recordingAction: ShortcutAction = .letter
    /// Set by the app delegate after trying to register `hotKey`.
    @Published var hotKeyRegistered = true
    /// While Settings records a new shortcut, the global one is suspended.
    @Published var isRecordingHotKey = false
    @Published private(set) var launchAtLogin: LoginItemState = .off
    /// Sent after the date at the start of every conversation; see `SystemPrompt`.
    @Published private(set) var instructions: String
    @Published private(set) var instructionsAreSuggested: Bool

    let client: ChatClient
    private let defaults: UserDefaults
    private let store: ServiceStore
    /// The key read this session, so the keychain is queried once until the setup changes.
    private var keyCache: (revision: String, service: ModelService, key: String)?
    private var observedKeyRevision: String?
    private var checkingRevision: String?
    private var observer: NSObjectProtocol?

    private enum DefaultsKey {
        /// Set once the move of the default off ⌥Space has been applied to stored settings.
        static let hotKeyDefaultChecked = "hotKeyDefaultChecked"
        static let configurableSettingsShortcutChecked = "configurableSettingsShortcutChecked"
    }

    enum LoginItemState: Equatable {
        case off
        case on
        /// Registered, but the user must allow it in System Settings › Login Items.
        case needsApproval
        case failed(String)
    }

    init(client: ChatClient = ChatClient(), defaults: UserDefaults = .standard, keys: ServiceStore.KeyAccess = .keychain) {
        self.client = client
        self.defaults = defaults
        store = ServiceStore(defaults: defaults, keys: keys)
        let letterKey = ShortcutAction.letter.defaultsKey
        let stored = defaults.data(forKey: letterKey)
            .flatMap { try? JSONDecoder().decode(HotKeyCombo.self, from: $0) }
        if !defaults.bool(forKey: DefaultsKey.hotKeyDefaultChecked) {
            if stored == .previousStandard { defaults.removeObject(forKey: letterKey) }
            defaults.set(true, forKey: DefaultsKey.hotKeyDefaultChecked)
        }
        // Before Settings was configurable, stored ⌥, was a mistaken letter default
        // from 0.1.8/0.1.9. Migrate it once; later deliberate assignments must survive.
        if !defaults.bool(forKey: DefaultsKey.configurableSettingsShortcutChecked) {
            if stored?.matches(.settings) == true {
                defaults.removeObject(forKey: letterKey)
            }
            defaults.set(true, forKey: DefaultsKey.configurableSettingsShortcutChecked)
        }
        // Retire the old switch once. Its disabled state becomes an explicit empty
        // shortcut, which can later be recorded without an old flag disabling it again.
        if defaults.object(forKey: "captureAndExplainEnabled") as? Bool == false {
            defaults.set(try? JSONEncoder().encode(Optional<HotKeyCombo>.none),
                         forKey: ShortcutAction.capture.defaultsKey)
        }
        defaults.removeObject(forKey: "captureAndExplainEnabled")
        hotKey = Self.loadShortcut(.letter, from: defaults)
        settingsHotKey = Self.loadShortcut(.settings, from: defaults)
        replyLanguage = store.replyLanguage
        translationTarget = TranslationTarget.normalize(defaults.string(forKey: TranslationTarget.defaultsKey) ?? "")
        screenshotHotKey = Self.loadShortcut(.capture, from: defaults)
        translateHotKey = Self.loadShortcut(.translate, from: defaults)
        instructions = store.instructions
        instructionsAreSuggested = store.instructionsAreSuggested
        store.migrateLegacySetup()
        reload()
        refreshLaunchAtLogin()
        observer = DistributedNotificationCenter.default().addObserver(
            forName: ServiceStore.changed, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.reload()
            }
        }
    }

    /// Re-reads the setup. Called when the panel or Settings opens and whenever the command
    /// line changes it, so a keychain lookup that failed once (e.g. while locked) is not final.
    func reload() {
        #if DEBUG
        if demoMode { return }
        #endif
        let stored = store.service
        let keyRevision = store.keyRevision
        let connectionChanged = stored != service || observedKeyRevision != keyRevision
        observedKeyRevision = keyRevision
        if let cached = keyCache, cached.revision != store.keyRevision || cached.service != stored {
            // Reloading preferences must not cause a blocking Keychain prompt.
            keyCache = nil
        }
        if stored != service { service = stored }
        let pending = store.pendingDirectService
        if pending != pendingDirectService { pendingDirectService = pending }
        if connectionChanged { connectionVersion = UUID() }
        if replyLanguage != store.replyLanguage { replyLanguage = store.replyLanguage }
        let target = TranslationTarget.normalize(defaults.string(forKey: TranslationTarget.defaultsKey) ?? "")
        if target != translationTarget { translationTarget = target }
        let present = store.hasKey
        if !present { keyCache = nil }
        if present != hasKey { hasKey = present }
        let text = store.instructions
        if text != instructions { instructions = text }
        let suggested = store.instructionsAreSuggested
        if suggested != instructionsAreSuggested { instructionsAreSuggested = suggested }
        if checkState == .checking, checkingRevision == store.revision { return }
        checkingRevision = nil
        let state: CheckState = switch store.lastCheck {
        case .some(let record) where record.passed: .passed
        case .some(let record): .failed(record.message ?? "The last check failed.")
        case nil: .unchecked
        }
        if state != checkState { checkState = state }
    }

    var isConfigured: Bool {
        #if DEBUG
        if demoMode { return true }
        #endif
        return service?.usesMagpie == true || (service != nil && hasKey)
    }

    func selectMagpie(_ selection: MagpieSelection?) throws {
        try store.selectMagpie(selection)
        reload()
    }

    var lastMagpieSelection: MagpieSelection? { store.lastMagpieSelection }
    var savedDirectService: ModelService? { store.directService }

    func hasDirectKey(for service: ModelService) -> Bool {
        store.hasDirectKey(for: service)
    }

    var serviceRevision: String { store.revision }

    func saveDirectService(_ service: ModelService, key: String, for revision: String) async throws {
        guard !isSavingAPIKey, checkState != .checking else { throw ConfigurationFailure.busy }
        let store = self.store
        isSavingAPIKey = true
        defer { isSavingAPIKey = false; reload() }
        try await Task.detached { try store.saveDirectService(service, key: key, for: revision) }.value
        keyCache = nil
        keyAccessError = nil
        connectionVersion = UUID()
    }

    func checkAndActivateDirectService(_ service: ModelService, key raw: String, for revision: String,
                                       pending: ModelService?) async throws {
        guard !isSavingAPIKey, checkState != .checking else { throw ConfigurationFailure.busy }
        guard store.revision == revision, store.service?.usesMagpie == true,
              store.pendingDirectService == pending, !service.usesMagpie else { throw ConfigurationFailure.changed }
        let store = self.store
        isSavingAPIKey = true
        defer { isSavingAPIKey = false; reload() }
        let key = try await Task.detached {
            if !raw.isEmpty { return try ServiceStore.validatedAPIKey(raw) }
            guard let saved = try store.readDirectKey(for: service, revision: revision) else {
                throw ConfigurationFailure.missingKey
            }
            return saved
        }.value
        guard store.revision == revision, store.pendingDirectService == pending else { throw ConfigurationFailure.changed }
        try await ConnectionTester.test(
            client: client, service: service, apiKey: key, appName: AppInfo.name,
            systemPrompt: systemPrompt, replyLanguage: resolvedReplyLanguage
        )
        try Task.checkCancellation()
        try await Task.detached {
            try store.activateCheckedDirectService(service, key: raw, for: revision, pending: pending)
        }.value
        keyCache = nil
        keyAccessError = nil
    }

    #if DEBUG
    /// Demo mode (HOWLER_DEMO=1) pretends a service is configured; nothing is sent or saved.
    var demoMode = false

    func useDemoService(_ provider: Provider) {
        demoMode = true
        service = provider.service()
        hasKey = true
        checkState = .passed
    }
    #endif

    func apiKey() -> String? {
        guard let service, service == store.service else { return nil }
        if service.usesMagpie { return "" }
        let revision = store.keyRevision
        if let keyCache, keyCache.revision == revision, keyCache.service == service { return keyCache.key }
        do {
            guard let key = try store.readAPIKey(for: service), store.keyRevision == revision else {
                throw ConfigurationFailure.missingKey
            }
            keyAccessError = nil
            keyCache = (revision, service, key)
            return key
        } catch {
            keyAccessError = error.localizedDescription
            keyCache = nil
            return nil
        }
    }

    /// Sends a tiny real request with the current setup and records the outcome, which the
    /// command line's `config show` reports too.
    func check(for expected: ModelService? = nil) async {
        guard checkState != .checking, !isSavingAPIKey else { return }
        guard let service, expected == nil || expected == service else { return }
        let revision = store.revision
        let store = self.store
        checkingRevision = revision
        checkState = .checking
        defer {
            if checkingRevision == revision {
                checkingRevision = nil
                checkState = .unchecked
                reload()
            }
        }
        do {
            // Explicit checks read afresh, even if a previous conversation cached a key.
            guard let key = try await Task.detached(operation: {
                service.usesMagpie ? "" : try store.readAPIKey(for: service)
            }).value else { throw ConfigurationFailure.missingKey }
            guard revision == store.revision else { return }
            keyCache = (store.keyRevision, service, key)
            keyAccessError = nil
            try await ConnectionTester.test(
                client: client, service: service, apiKey: key, appName: AppInfo.name, systemPrompt: systemPrompt, replyLanguage: resolvedReplyLanguage
            )
            store.recordCheck(passed: true, message: nil, for: revision)
        } catch {
            guard revision == store.revision else { return }
            if error is KeychainError || error is ConfigurationFailure {
                keyCache = nil
                keyAccessError = error.localizedDescription
            }
            store.recordCheck(passed: false, message: error.localizedDescription, for: revision)
        }
    }

    // MARK: System prompt

    /// The system prompt as it would be sent now, with today's date; nil when it is off.
    var systemPrompt: String? {
        SystemPrompt.compose(instructions: instructions)
    }

    func setInstructions(_ text: String) {
        store.setInstructions(text)
        reload()
    }

    /// Back to the suggestion by forgetting the edit, so a future suggestion applies too.
    func resetInstructions() {
        store.resetInstructions()
        reload()
    }

    var resolvedReplyLanguage: String { store.resolvedReplyLanguage }

    func setReplyLanguage(_ language: String) {
        store.setReplyLanguage(language)
        reload()
    }

    func setTranslationTarget(_ raw: String) {
        let value = TranslationTarget.normalize(raw)
        guard value != translationTarget else { return }
        defaults.set(value, forKey: TranslationTarget.defaultsKey)
        translationTarget = value
    }

    // MARK: Hotkey

    /// Missing data means the default; JSON null means deliberately disabled.
    private static func loadShortcut(_ action: ShortcutAction, from defaults: UserDefaults) -> HotKeyCombo? {
        let fallback = AppInfo.developmentCommit == nil ? action.standard : nil
        guard let data = defaults.data(forKey: action.defaultsKey) else { return fallback }
        do {
            let value = try JSONDecoder().decode(HotKeyCombo?.self, from: data)
            if let value, !value.isValid { return fallback }
            return value
        } catch {
            return fallback
        }
    }

    func shortcut(for action: ShortcutAction) -> HotKeyCombo? {
        switch action {
        case .letter: hotKey
        case .settings: settingsHotKey
        case .capture: screenshotHotKey
        case .translate: translateHotKey
        }
    }

    func shortcutConflict(_ combo: HotKeyCombo, for action: ShortcutAction) -> ShortcutAction? {
        ShortcutAction.allCases.first {
            $0 != action && shortcut(for: $0).map { combo.matches($0) } == true
        }
    }

    @discardableResult
    func setShortcut(_ combo: HotKeyCombo?, for action: ShortcutAction) -> Bool {
        if let combo {
            guard combo.isValid, shortcutConflict(combo, for: action) == nil else { return false }
        }
        switch action {
        case .letter: hotKey = combo
        case .settings: settingsHotKey = combo
        case .capture: screenshotHotKey = combo
        case .translate: translateHotKey = combo
        }
        if let data = try? JSONEncoder().encode(combo) { defaults.set(data, forKey: action.defaultsKey) }
        return true
    }

    /// Forget a custom shortcut only when its default is available.
    @discardableResult
    func resetShortcut(for action: ShortcutAction) -> Bool {
        guard setShortcut(action.standard, for: action) else { return false }
        defaults.removeObject(forKey: action.defaultsKey)
        return true
    }

    // MARK: Launch at login

    func refreshLaunchAtLogin() {
        switch SMAppService.mainApp.status {
        case .enabled: launchAtLogin = .on
        case .requiresApproval: launchAtLogin = .needsApproval
        default: if case .failed = launchAtLogin {} else { launchAtLogin = .off }
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = .off
            refreshLaunchAtLogin()
        } catch {
            launchAtLogin = .failed(error.localizedDescription)
        }
    }
}
