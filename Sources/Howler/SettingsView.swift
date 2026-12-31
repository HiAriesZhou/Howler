import AppKit
import HowlerCore
import SwiftUI

/// The tabs of the Settings window, in toolbar order.
enum SettingsTab: String, CaseIterable {
    case general
    case prompt
    case shortcut

    var title: String {
        switch self {
        case .general: return "General"
        case .prompt: return "Prompt"
        case .shortcut: return "Shortcut"
        }
    }

    /// SF Symbols; the scroll is what the model is handed first.
    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .prompt: return "scroll"
        case .shortcut: return "keyboard"
        }
    }

    @MainActor
    func pane(_ settings: AppSettings, updater: Updater) -> AnyView {
        switch self {
        case .general: return AnyView(GeneralPane(settings: settings, updater: updater))
        case .prompt: return AnyView(PromptPane(settings: settings))
        case .shortcut: return AnyView(ShortcutPane(settings: settings))
        }
    }
}

/// One tab's page. General and Shortcut report their natural heights; a page that
/// `fills` stretches to that height instead, so switching tabs never resizes the window.
private struct SettingsPage<Content: View>: View {
    var fills = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        let page = VStack(alignment: .leading, spacing: 16) {
            content()
        }
        .padding(.horizontal, 20)
        .padding(.top, 26) // a little air below the title bar
        .padding(.bottom, 20)
        .frame(width: SettingsWindowController.width)
        if fills {
            page.frame(maxHeight: .infinity, alignment: .top)
        } else {
            page.fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The model that answers, reply language, launching at login, updates, and where what you
/// send goes.
struct GeneralPane: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var updater: Updater

    var body: some View {
        SettingsPage {
            SettingsSection(nil) {
                ModelSettings(settings: settings)
            }
            SettingsSection(nil) {
                VStack(alignment: .leading, spacing: 12) {
                    SettingsRow("Reply language", detail: "Used for explanations, and as the native language for translation.") {
                        Picker("Reply language", selection: Binding(get: { settings.replyLanguage },
                                                                     set: { settings.setReplyLanguage($0) })) {
                            Text("Follow System").tag("system")
                            Text("简体中文").tag("zh-Hans")
                            Text("繁體中文").tag("zh-Hant")
                            Text("English").tag("en")
                            Text("日本語").tag("ja")
                            Text("한국어").tag("ko")
                            Text("Français").tag("fr")
                            Text("Deutsch").tag("de")
                            Text("Español").tag("es")
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                    Divider()
                    TranslationTargetRow(settings: settings)
                    Divider()
                    SettingsRow("Launch at login", detail: nil) {
                        Toggle("Launch at login", isOn: Binding(
                            get: { settings.launchAtLogin == .on || settings.launchAtLogin == .needsApproval },
                            set: { settings.setLaunchAtLogin($0) }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .labelsHidden()
                    }
                    loginItemNote
                    if updater.isEnabled {
                        Divider()
                        UpdateRow(updater: updater)
                    }
                    Divider()
                    SettingsRow("Feedback", detail: "Report a problem or suggest an idea on GitHub.") {
                        Button("Send Feedback…", action: Feedback.open)
                            .help("Opens a feedback form on GitHub, with this version filled in")
                    }
                }
            }
            Text("Chats aren't saved. Sent content goes only to your model service. Avoid sharing secrets.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VersionFootnote(available: updater.available, canCheck: updater.canCheck, installUpdate: updater.installAvailableUpdate)
        }
    }

    @ViewBuilder
    private var loginItemNote: some View {
        switch settings.launchAtLogin {
        case .needsApproval:
            HStack {
                Text("Allow \(AppInfo.name) in System Settings › General › Login Items.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Open Login Items") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .controlSize(.small)
            }
        case .failed(let message):
            Text("Couldn't change the login item: \(message)")
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        case .on, .off:
            EmptyView()
        }
    }
}

/// One foreign language. Common names fill the field; any other name is kept as typed.
private struct TranslationTargetRow: View {
    @ObservedObject var settings: AppSettings
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        SettingsRow("Translate into", detail: "Your reply language is translated into this. Other text is translated into your reply language.") {
            HStack(spacing: 6) {
                TextField("English", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 132)
                    .focused($focused)
                    .onSubmit(commit)
                Menu {
                    ForEach(TranslationTarget.choices, id: \.code) { choice in
                        Button(choice.label) { settings.setTranslationTarget(choice.code) }
                    }
                } label: {
                    Image(systemName: "chevron.down")
                }
                .menuStyle(.borderlessButton)
                .frame(width: 28)
                .accessibilityLabel("Common translation languages")
            }
        }
        .onAppear { draft = TranslationTarget.label(settings.translationTarget) }
        .onChange(of: settings.translationTarget) { _, value in
            draft = TranslationTarget.label(value)
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { commit() }
        }
    }

    private func commit() {
        settings.setTranslationTarget(draft)
        draft = TranslationTarget.label(settings.translationTarget)
    }
}

/// What the model is told before the conversation; the editor takes the page's spare height.
struct PromptPane: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        SettingsPage(fills: true) {
            SettingsSection("System Prompt") {
                SystemPromptSettings(settings: settings)
            } accessory: {
                SystemPromptReset(settings: settings)
            }
        }
    }
}

struct ShortcutPane: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        SettingsPage {
            SettingsSection(nil) {
                VStack(alignment: .leading, spacing: 12) {
                    SettingsRow("Open \(AppInfo.name)", detail: "Show or hide the letter from any app.") {
                        HotKeyRecorder(settings: settings)
                    }
                    if let combo = settings.hotKey, !settings.hotKeyRegistered {
                        Text("\(combo.display) is already used by another app. Choose a different shortcut, or open \(AppInfo.name) from the menu bar.")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Divider()
                    SettingsRow("Open Settings", detail: "Available from any app.") {
                        HotKeyRecorder(settings: settings, action: .settings)
                    }
                    if let combo = settings.settingsHotKey, !settings.settingsHotKeyRegistered {
                        Text("\(combo.display) is unavailable. Choose another shortcut, or open Settings from the menu bar.")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            SettingsSection(nil) {
                VStack(alignment: .leading, spacing: 12) {
                    SettingsRow("Capture and Explain", detail: "Select a region to send it and start an explanation.") {
                        HotKeyRecorder(settings: settings, action: .capture)
                    }
                    if let combo = settings.screenshotHotKey, !settings.screenshotHotKeyRegistered {
                        Text("\(combo.display) is unavailable. Choose another capture shortcut.")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Divider()
                    SettingsRow("Translate / Look Up", detail: "Read the selection, or open the letter to translate.") {
                        HotKeyRecorder(settings: settings, action: .translate)
                    }
                    if let combo = settings.translateHotKey, !settings.translateHotKeyRegistered {
                        Text("\(combo.display) is unavailable. Choose another translation shortcut.")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Text("Leave a shortcut empty to disable it. Use the clear button, or press Delete while recording. Menu actions remain available.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Screenshots are sent to your model immediately. Leave out passwords and other secrets.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A group on a quiet card, like System Settings. A page whose window title already names
/// it needs no title; an accessory (e.g. Reset) follows the title.
private struct SettingsSection<Content: View, Accessory: View>: View {
    let title: String?
    @ViewBuilder let content: () -> Content
    @ViewBuilder let accessory: () -> Accessory

    init(_ title: String?, @ViewBuilder content: @escaping () -> Content, @ViewBuilder accessory: @escaping () -> Accessory) {
        self.title = title
        self.content = content
        self.accessory = accessory
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    accessory()
                }
            }
            content()
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 0.5)
                )
        }
    }
}

extension SettingsSection where Accessory == EmptyView {
    init(_ title: String?, @ViewBuilder content: @escaping () -> Content) {
        self.init(title, content: content, accessory: { EmptyView() })
    }
}

private struct SettingsRow<Control: View>: View {
    let title: String
    let detail: String?
    @ViewBuilder let control: () -> Control

    init(_ title: String, detail: String?, @ViewBuilder control: @escaping () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control
    }

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            control()
        }
    }
}

/// One switch for the daily update check. Checking by hand lives in the menu.
private struct UpdateRow: View {
    @ObservedObject var updater: Updater

    var body: some View {
        SettingsRow("Check for updates automatically", detail: nil) {
            Toggle("Check for updates automatically", isOn: Binding(
                get: { updater.checksAutomatically },
                set: { updater.setChecksAutomatically($0) }
            ))
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()
        }
    }
}

/// One quiet footer slot: the running version, or the action to install a waiting update.
struct VersionFootnote: View {
    let available: String?
    let canCheck: Bool
    let installUpdate: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Spacer(minLength: 0)
            if let version = available {
                Button("Update", action: installUpdate)
                    .buttonStyle(.link)
                    .foregroundStyle(Color.accentColor)
                    .help("Install \(AppInfo.name) \(version) and restart")
                    .accessibilityLabel("Update \(AppInfo.name) to \(version)")
                    .disabled(!canCheck)
            } else {
                Text(AppInfo.developmentCommit.map { "\(AppInfo.name) · \($0)" } ?? "\(AppInfo.name) \(AppInfo.version)")
                    .textSelection(.enabled)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
