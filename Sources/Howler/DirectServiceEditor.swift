import HowlerCore
import Security
import SwiftUI

struct DirectServiceEditor: View {
    let settings: AppSettings
    let onClose: () -> Void
    let copySetupPrompt: () -> Void
    let copied: Bool
    @State private var current: ModelService?
    @State private var revision: String
    @State private var hasSavedKey: Bool
    @State private var pending: ModelService?
    @State private var checksBeforeSwitching: Bool
    @State private var provider: Provider?
    @State private var format: WireFormat
    @State private var baseURL: String
    @State private var model: String
    @State private var key = ""
    @State private var saving = false
    @State private var error: String?

    @MainActor
    init(settings: AppSettings, onClose: @escaping () -> Void, copySetupPrompt: @escaping () -> Void, copied: Bool) {
        self.settings = settings
        self.onClose = onClose
        self.copySetupPrompt = copySetupPrompt
        self.copied = copied
        let switching = settings.service?.usesMagpie == true
        let pending = switching ? settings.pendingDirectService : nil
        let current = pending ?? settings.savedDirectService
        _current = State(initialValue: current)
        _pending = State(initialValue: pending)
        _checksBeforeSwitching = State(initialValue: switching)
        _revision = State(initialValue: settings.serviceRevision)
        _hasSavedKey = State(initialValue: current.map { settings.hasDirectKey(for: $0) } ?? false)
        let initial = current ?? Provider.openAI.service()
        let preset = initial.knownProvider.flatMap {
            $0.baseURL == initial.baseURL && $0.wireFormat == initial.format ? $0 : nil
        }
        _provider = State(initialValue: preset)
        _format = State(initialValue: initial.format)
        _baseURL = State(initialValue: initial.baseURL.absoluteString)
        _model = State(initialValue: initial.model)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 8) {
                field("Provider") {
                    Picker("Provider", selection: $provider) {
                        ForEach(Provider.allCases) { Text($0.displayName).tag(Optional($0)) }
                        Text("Custom").tag(nil as Provider?)
                    }
                    .labelsHidden()
                    .accessibilityLabel("Provider")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                if provider == nil {
                    field("Request format") {
                        Picker("Request format", selection: $format) {
                            ForEach(WireFormat.allCases, id: \.self) { Text($0.displayName).tag($0) }
                        }
                        .labelsHidden()
                        .accessibilityLabel("Request format")
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    field("Base URL") {
                        TextField("Base URL", text: $baseURL, prompt: Text("https://example.com/v1"))
                            .labelsHidden().accessibilityLabel("Base URL")
                    }
                }
                field("Model") { TextField("Model", text: $model).labelsHidden().accessibilityLabel("Model") }
                field("API key") {
                    SecureField("API key", text: $key, prompt: Text(canKeepKey ? "Saved · leave blank to keep" : "Paste your API key"))
                        .labelsHidden().accessibilityLabel("API key")
                }
            }
            .textFieldStyle(.roundedBorder)
            .disabled(saving)
            if let error {
                Text(error).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button(copied ? "Copied" : "Copy Setup Prompt", action: copySetupPrompt)
                    .buttonStyle(.link)
                    .font(.caption)
                    .disabled(saving)
                Spacer()
                if saving { ProgressView().controlSize(.small) }
                Button("Cancel", action: onClose).disabled(saving)
                Button("Save & Check", action: save)
                    .disabled(saving || (key.isEmpty && !canKeepKey) || model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .help("Send a short test request and save the key in macOS Keychain")
            }
        }
        .onChange(of: provider) { _, preset in
            guard let preset else { return }
            format = preset.wireFormat
            baseURL = preset.baseURL.absoluteString
            model = preset.defaultModel
        }
        .onDisappear { key = "" }
    }

    private var canKeepKey: Bool {
        hasSavedKey && current?.format == format && current?.baseURL.absoluteString == baseURL
    }

    private func field<Content: View>(_ name: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(name)
            Spacer(minLength: 12)
            content().frame(width: 245)
        }
    }

    private func save() {
        do {
            let candidate = try ServiceConfig.apply([
                "format=\(format.rawValue)", "base-url=\(baseURL)", "model=\(model)",
            ], to: nil)
            var service = candidate
            if let current, current.baseURL == candidate.baseURL, current.format == candidate.format {
                service = try ServiceConfig.apply(["model=\(model)"], to: current)
            }
            let secret = key
            key = ""
            saving = true
            error = nil
            Task {
                defer { saving = false }
                do {
                    if checksBeforeSwitching {
                        try await settings.checkAndActivateDirectService(service, key: secret, for: revision, pending: pending)
                    } else {
                        try await settings.saveDirectService(service, key: secret, for: revision)
                    }
                    onClose()
                    if !checksBeforeSwitching { await settings.check(for: service) }
                } catch {
                    if checksBeforeSwitching, !(error is KeychainError), !(error is ConfigurationFailure) {
                        self.error = error.localizedDescription
                    } else {
                        self.error = Self.saveErrorMessage(for: error)
                    }
                }
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    static func saveErrorMessage(for error: Error) -> String {
        // The CLI retains the diagnostic status; the editor only needs the outcome.
        if let error = error as? KeychainError {
            switch error.status {
            case errSecAuthFailed, errSecInteractionNotAllowed:
                return "Keychain denied access. The key wasn’t saved."
            case errSecUserCanceled:
                return "Saving was cancelled."
            default:
                return "Couldn’t save the key to Keychain."
            }
        }
        if let error = error as? ConfigurationFailure {
            return error.localizedDescription
        }
        return "Couldn’t save the API key."
    }
}
