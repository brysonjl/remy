//
//  HomeView.swift
//  Dictate Anywhere
//
//  "Home" page: the everyday settings in plain words. Everything else lives
//  under Advanced in the sidebar, and Home never hides a choice made there.
//

import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var appState
    @State private var pendingLanguageChange: RemyHome.LanguageChange?
    @State private var lastLanguageChange: RemyHome.LanguageChange?
    @State private var tryText = ""
    /// Render-test inputs: a pending language change and a tidy-up route shown as on.
    private let previewRoute: RemyHome.TidyUpRoute?

    init(previewLanguageChange: RemyHome.LanguageChange? = nil, previewRoute: RemyHome.TidyUpRoute? = nil) {
        _pendingLanguageChange = State(initialValue: previewLanguageChange)
        self.previewRoute = previewRoute
    }

    var body: some View {
        @Bindable var settings = appState.settings

        DSPage {
            DSSectionHeader(title: "Home", subtitle: subtitle)

            statusCard

            DSSection(overline: "Your dictation") {
                keyRow
                DSDivider()
                microphoneRow
                if !languageOptions.isEmpty {
                    DSDivider()
                    languageRow
                }
                downloadRow
            }

            if SidebarPage.aiPostProcessing.isVisible(for: settings.engineChoice) {
                DSSection(overline: "Tidy up my words") {
                    tidyUpRows
                }
            }

            if appState.usesWordList {
                CustomVocabularySection(
                    terms: $settings.customVocabulary,
                    footer: "Names and terms \(RemyIdentity.displayName) should always spell your way.",
                    overline: "My words")
            }

            HStack(spacing: 14) {
                DSInsetButton(title: "Run Setup Assistant\u{2026}") { appState.presentSetupAssistant() }
                    .disabled(appState.status != .idle)
                Text("Speech models, cleanup services, prompts and per-app styles are under Advanced.")
                    .font(DS.Fonts.ui(12.5))
                    .foregroundStyle(DS.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task(id: appState.cleanupPreparationKey) {
            await appState.prepareCleanupEngineIfNeeded()
        }
        .onChange(of: appState.practiceDictation) { _, dictation in
            guard let dictation, appState.deliversDictationToHome else { return }
            tryText += (tryText.isEmpty || tryText.hasSuffix(" ") || tryText.hasSuffix("\n") ? "" : " ") + dictation.text
        }
    }

    // MARK: - Header and status

    private var firstBinding: HotkeyBinding? { appState.settings.hotkeyBindings.first }

    private var subtitle: String {
        "Everything you need day to day. The rest is under Advanced in the sidebar."
    }

    private var statusCard: some View {
        let status = appState.serviceStatus
        return DSCard {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(status.color)
                            .frame(width: 11, height: 11)
                            .accessibilityHidden(true)
                        Text(status.text)
                            .font(DS.Fonts.display(21, .bold))
                            .foregroundStyle(DS.Colors.ink)
                    }
                    .accessibilityElement(children: .combine)
                    Text(statusDetail(for: status))
                        .font(DS.Fonts.ui(13.5))
                        .foregroundStyle(DS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    DSOverline(text: "Try it here")
                    TextEditor(text: $tryText)
                        .font(DS.Fonts.ui(13.5))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .frame(height: 64)
                        .background(DS.Colors.bgInset, in: RoundedRectangle(cornerRadius: DS.Radius.control))
                        .overlay(alignment: .topLeading) {
                            if tryText.isEmpty {
                                Text(tryPlaceholder)
                                    .font(DS.Fonts.ui(13.5))
                                    .foregroundStyle(DS.Colors.textSecondary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .allowsHitTesting(false)
                            }
                        }
                        .overlay(RoundedRectangle(cornerRadius: DS.Radius.control)
                            .strokeBorder(DS.Colors.border, lineWidth: 1))
                        .accessibilityLabel("Practice text")
                }
                .frame(width: 300)
            }
            .padding(18)
        }
    }

    private func statusDetail(for status: ServiceStatus) -> String {
        if status == .setupNeeded {
            return "\(RemyIdentity.displayName) needs something before you can dictate. The note at the top of the window says what."
        }
        return RemyHome.talkHint(for: firstBinding) ?? "Set a dictation key under Shortcuts, in Advanced."
    }

    private var tryPlaceholder: String {
        guard let firstBinding else { return "Your words appear here" }
        let verb = firstBinding.mode == .handsFreeToggle ? "Tap" : "Hold"
        return "\(verb) \(RemyHome.keyName(for: firstBinding)) and talk"
    }

    // MARK: - Your dictation

    private var keyRow: some View {
        DSDetailRow(
            label: "Dictation key",
            caption: firstBinding.map { RemyHome.keyCaption(for: $0.mode) } ?? "No dictation key is set."
        ) {
            HStack(spacing: 10) {
                if let firstBinding {
                    DSKeycap(text: firstBinding.displayName)
                }
                DSInsetButton(title: "Change\u{2026}") { appState.selectedPage = .shortcuts }
            }
        }
    }

    private var microphoneRow: some View {
        let settings = appState.settings
        let devices = appState.audioDeviceManager.availableInputDevices
        return DSInfoRow(label: "Microphone") {
            DSDropdown(
                selection: Binding<String?>(
                    get: {
                        guard let uid = settings.selectedMicrophoneUID,
                              devices.contains(where: { $0.uid == uid }) else { return nil }
                        return uid
                    },
                    set: { settings.selectedMicrophoneUID = $0 }
                ),
                options: [nil] + devices.map(\.uid),
                title: { uid in
                    guard let uid else { return appState.automaticMicrophoneTitle }
                    return devices.first { $0.uid == uid }?.name ?? appState.automaticMicrophoneTitle
                },
                accessibilityName: "Microphone"
            )
        }
    }

    private var languageOptions: [SupportedLanguage] {
        let settings = appState.settings
        switch settings.engineChoice {
        case .parakeet:
            return ParakeetModelChoice.catalogLanguageOptions(
                preserving: settings.selectedLanguage, hasNeuralEngine: Hardware.canUseAppleNeuralEngine)
        case .appleSpeech:
            return appState.appleSpeechSupportedLanguages.isEmpty
                ? [settings.appleSpeechLanguage] : appState.appleSpeechSupportedLanguages
        default:
            return []
        }
    }

    private var languageCanChange: Bool {
        appState.status == .idle
            && !appState.isPreparingEngine
            && !appState.parakeetEngine.isDownloading
            && appState.setupDownloadTask == nil
    }

    private var languageCaption: String {
        let settings = appState.settings
        if settings.engineChoice == .appleSpeech {
            return "Uses Apple\u{2019}s speech recognition."
        }
        return "Uses \(settings.parakeetModelChoice.displayName)."
    }

    @ViewBuilder
    private var languageRow: some View {
        DSDetailRow(label: "I mostly speak", caption: languageCaption) {
            DSDropdown(
                selection: Binding(
                    get: { pendingLanguageChange?.language ?? appState.dictationLanguage },
                    set: { language in chooseLanguage(language) }
                ),
                options: languageOptions,
                title: \.displayWithFlag,
                accessibilityName: "Language you mostly speak",
                isEnabled: languageCanChange
            )
        }
        if let change = pendingLanguageChange {
            VStack(alignment: .leading, spacing: 10) {
                Text(RemyHome.confirmationText(for: change))
                    .font(DS.Fonts.ui(12.5))
                    .foregroundStyle(DS.Colors.panelText)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button("Switch to \(change.language.displayName)") { apply(change) }
                        .buttonStyle(.dsPrimary)
                    Button("Keep \(appState.dictationLanguage.displayName)") { pendingLanguageChange = nil }
                        .buttonStyle(.dsSecondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.Colors.accentSoft, in: RoundedRectangle(cornerRadius: DS.Radius.control))
            .padding(.horizontal, DS.Spacing.rowHorizontal)
            .padding(.bottom, 14)
        }
    }

    private func chooseLanguage(_ language: SupportedLanguage) {
        guard language != appState.dictationLanguage else {
            pendingLanguageChange = nil
            return
        }
        let change = appState.languageChange(to: language)
        if change.needsConfirmation {
            pendingLanguageChange = change
        } else {
            apply(change)
        }
    }

    private func apply(_ change: RemyHome.LanguageChange) {
        pendingLanguageChange = nil
        lastLanguageChange = change
        appState.applyLanguageChange(change)
    }

    /// Progress for downloads Home or the assistant started, and their errors.
    @ViewBuilder
    private var downloadRow: some View {
        if let error = appState.setupDownloadError {
            DSDivider()
            HStack(spacing: 10) {
                DSFieldMessage(text: error, tone: .error)
                if let lastLanguageChange, appState.setupDownloadTask == nil,
                   lastLanguageChange.language != appState.dictationLanguage {
                    Button("Try Again") { apply(lastLanguageChange) }
                        .buttonStyle(.dsSecondary)
                }
            }
            .padding(.horizontal, DS.Spacing.rowHorizontal)
            .padding(.vertical, 12)
        } else if let progress = appState.setupDownloadProgress {
            DSDivider()
            VStack(alignment: .leading, spacing: 6) {
                Text(progress.text)
                    .font(DS.Fonts.ui(12.5))
                    .foregroundStyle(DS.Colors.textSecondary)
                Group {
                    if let fraction = progress.progress {
                        ProgressView(value: fraction)
                    } else {
                        // Still working, with no honest percentage to show.
                        ProgressView()
                    }
                }
                .progressViewStyle(.linear)
                .tint(DS.Colors.accentDeep)
                .accessibilityLabel(progress.text)
            }
            .padding(.horizontal, DS.Spacing.rowHorizontal)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Tidy up my words

    @ViewBuilder
    private var tidyUpRows: some View {
        let mode = appState.settings.transcriptPostProcessingMode
        let isOn = previewRoute != nil || RemyHome.isTidyUpOn(mode)
        let canTurnOn = appState.tidyUpModeToTurnOn != .none
        DSDetailRow(label: "Tidy up my words", caption: tidyUpCaption(isOn: isOn, canTurnOn: canTurnOn)) {
            DSSwitch(
                accessibilityName: "Tidy up my words",
                isOn: Binding(get: { isOn }, set: { appState.setTidyUp($0) })
            )
            .disabled(!isOn && (!canTurnOn || appState.setupDownloadTask != nil))
        }
        if isOn, let route = previewRoute ?? appState.tidyUpRoute {
            DSDivider()
            DSDetailRow(label: "Runs on", caption: route.caption) {
                HStack(spacing: 10) {
                    if route.staysOnThisMac {
                        DSStatusPill(text: route.title)
                    } else {
                        DSStatusPill(text: route.title, dotColor: DS.Colors.accentDeep,
                                     textColor: DS.Colors.ink, fill: DS.Colors.bgInset)
                    }
                    DSInsetButton(title: "Change\u{2026}") { appState.selectedPage = .aiPostProcessing }
                }
            }
        }
    }

    private func tidyUpCaption(isOn: Bool, canTurnOn: Bool) -> String {
        if isOn {
            return "\(RemyIdentity.displayName) tidies what you say, such as dropping \u{201C}um\u{201D}s, before typing it."
        }
        if canTurnOn {
            return "Off. \(RemyIdentity.displayName) types exactly what it heard."
        }
        return "Off. Tidying up \(appState.dictationLanguage.displayName) needs Apple Intelligence, or a cleanup service set up under Transcript Cleanup in Advanced."
    }
}
