//
//  HomePolicy.swift
//  Dictate Anywhere
//
//  What the Home page and the menu bar say and change. Decisions are pure so
//  tests need no live Mac state.
//

import Foundation

enum RemyHome {

    // MARK: - Dictation key

    /// How the key reads inside a sentence: "right ⌥", "fn", or the
    /// shortcut's own name ("F5") for anything else.
    static func keyName(for binding: HotkeyBinding) -> String {
        if let choice = RemySetup.KeyChoice.matching(binding) { return choice.spokenName }
        // "fnF5" reads as one word in a sentence; "fn F5" doesn't.
        let name = binding.displayName
        if name.hasPrefix("fn"), name.count > 2 { return "fn " + name.dropFirst(2) }
        return name
    }

    /// "Hold right ⌥ in any app to talk." Nil when no dictation key is set.
    static func talkHint(for binding: HotkeyBinding?) -> String? {
        guard let binding else { return nil }
        let name = keyName(for: binding)
        switch binding.mode {
        case .holdToRecord:
            return "Hold \(name) in any app to talk."
        case .handsFreeToggle:
            return "Tap \(name) in any app to talk, and tap it again when you\u{2019}re done."
        }
    }

    static func keyCaption(for mode: HotkeyMode) -> String {
        switch mode {
        case .holdToRecord: return "Hold to talk, let go to insert."
        case .handsFreeToggle: return "Tap to start talking, tap again to insert."
        }
    }

    // MARK: - Tidy up my words

    static func isTidyUpOn(_ mode: TranscriptPostProcessingMode) -> Bool { mode != .none }

    /// The method that switching tidy-up back on uses: the one that was on
    /// before, if it still applies, else the setup recommendation. `.none`
    /// means there's no method to switch on for this language on this Mac.
    static func tidyUpModeWhenTurningOn(
        remembered: TranscriptPostProcessingMode?,
        language: SupportedLanguage,
        appleIntelligenceAvailable: Bool,
        vocabularyCorrectionAvailable: Bool
    ) -> TranscriptPostProcessingMode {
        if let remembered, remembered != .none,
           remembered != .s1Mini || language == .english,
           remembered != .appleIntelligence || appleIntelligenceAvailable,
           remembered != .fluidAudioVocabulary || vocabularyCorrectionAvailable {
            return remembered
        }
        return RemySetup.recommendedCleanup(language: language, appleIntelligenceAvailable: appleIntelligenceAvailable)
    }

    /// Where tidy-up runs, for the "Runs on" row.
    struct TidyUpRoute: Equatable {
        let title: String
        let caption: String
        let staysOnThisMac: Bool
    }

    /// Never claims a remote method keeps words on this Mac: a server's own
    /// address, even a local one, is named instead.
    static func route(
        for mode: TranscriptPostProcessingMode,
        model: String = "",
        server: String = "",
        profileName: String? = nil
    ) -> TidyUpRoute? {
        let model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        let host = URL(string: server)?.host ?? server
        func titled(_ name: String) -> String { model.isEmpty ? name : "\(name) \u{00B7} \(model)" }
        switch mode {
        case .none:
            return nil
        case .s1Mini:
            return TidyUpRoute(title: "This Mac",
                caption: "The cleanup model for English. Your words never leave this Mac.", staysOnThisMac: true)
        case .appleIntelligence:
            return TidyUpRoute(title: "This Mac",
                caption: "Apple Intelligence. Your words never leave this Mac.", staysOnThisMac: true)
        case .fluidAudioVocabulary:
            return TidyUpRoute(title: "This Mac",
                caption: "Fixes the spelling of your words only. Nothing leaves this Mac.", staysOnThisMac: true)
        case .ollama:
            return TidyUpRoute(title: titled("Ollama"),
                caption: host.isEmpty ? "Your words go to your Ollama server." : "Your words go to the Ollama server at \(host).",
                staysOnThisMac: false)
        case .openRouter:
            return TidyUpRoute(title: titled("OpenRouter"),
                caption: "Your words are sent to OpenRouter.", staysOnThisMac: false)
        case .openAICompatible:
            return TidyUpRoute(title: titled(host.isEmpty ? "Custom server" : host),
                caption: "Your words are sent to that server.", staysOnThisMac: false)
        case .profile:
            let name = profileName.map { "Profile \u{00B7} \($0)" } ?? "Saved profile"
            return TidyUpRoute(title: titled(name),
                caption: host.isEmpty ? "Your words are sent to the profile\u{2019}s server." : "Your words are sent to \(host).",
                staysOnThisMac: false)
        }
    }

    // MARK: - My words

    /// Whether the word list changes what Remy types. Matches the menu bar's
    /// rule for showing "Add a Word…".
    static func usesWordList(engine: TranscriptionEngineChoice, tidyUp: TranscriptPostProcessingMode) -> Bool {
        engine == .assemblyAI || tidyUp.supportedFeatures.contains(.customVocabulary)
    }

    // MARK: - Language

    /// What else changes when the language changes on Home.
    struct LanguageChange: Equatable {
        let language: SupportedLanguage
        /// The speech model to switch to; nil keeps the current one.
        let speechModel: ParakeetModelChoice?
        let downloadsSpeechModel: Bool
        /// The tidy-up method to switch to; nil keeps the current one.
        let tidyUp: TranscriptPostProcessingMode?
        /// Why tidy-up changes, as a sentence for the confirmation.
        var tidyUpReason: String? = nil

        /// Anything beyond the language itself is confirmed first.
        var needsConfirmation: Bool { speechModel != nil || tidyUp != nil }
    }

    /// Keeps the speech model when it understands the new language, and
    /// otherwise moves to the recommended one. The English cleanup model gives
    /// way to Apple Intelligence, or tidy-up turns off.
    static func languageChange(
        to language: SupportedLanguage,
        engine: TranscriptionEngineChoice,
        currentModel: ParakeetModelChoice,
        currentTidyUp: TranscriptPostProcessingMode,
        hasNeuralEngine: Bool,
        appleIntelligenceAvailable: Bool,
        modelOnDisk: (ParakeetModelChoice) -> Bool
    ) -> LanguageChange {
        var model: ParakeetModelChoice?
        if engine == .parakeet, !currentModel.supportsLanguage(language) {
            model = RemySetup.recommendedModel(for: language, hasNeuralEngine: hasNeuralEngine)
        }
        var tidyUp: TranscriptPostProcessingMode?
        var reason: String?
        if currentTidyUp == .s1Mini, language != .english {
            tidyUp = appleIntelligenceAvailable ? .appleIntelligence : TranscriptPostProcessingMode.none
            reason = appleIntelligenceAvailable
                ? "Tidy-up switches to Apple Intelligence, because the cleanup model only handles English."
                : "Tidy-up turns off, because the cleanup model only handles English."
        } else if currentTidyUp == .fluidAudioVocabulary, let model, !model.supportsFluidAudioVocabulary {
            tidyUp = TranscriptPostProcessingMode.none
            reason = "Vocabulary correction turns off, because \(model.displayName) can\u{2019}t do it."
        }
        return LanguageChange(
            language: language, speechModel: model,
            downloadsSpeechModel: model.map { !modelOnDisk($0) } ?? false, tidyUp: tidyUp, tidyUpReason: reason)
    }

    /// The confirmation shown under the language menu.
    static func confirmationText(for change: LanguageChange) -> String {
        var sentences: [String] = []
        if let model = change.speechModel {
            if change.downloadsSpeechModel {
                sentences.append("\(change.language.displayName) needs \(model.displayName). Remy downloads it (\(model.sizeSummary)) in the background, and dictation waits until it\u{2019}s ready.")
            } else {
                sentences.append("\(change.language.displayName) uses \(model.displayName), which is already on this Mac.")
            }
        }
        if let reason = change.tidyUpReason { sentences.append(reason) }
        return sentences.joined(separator: " ")
    }
}

extension AppState {
    /// The language the active engine listens for.
    var dictationLanguage: SupportedLanguage {
        settings.engineChoice == .appleSpeech ? settings.appleSpeechLanguage : settings.selectedLanguage
    }

    /// A dictation started from Remy's own window while Home is on screen goes
    /// to Home's try-it box rather than the clipboard.
    var deliversDictationToHome: Bool {
        !isSetupAssistantPresented && selectedPage == .home && isRemyActive() && isMainWindowVisible()
    }

    var usesWordList: Bool {
        RemyHome.usesWordList(engine: settings.engineChoice, tidyUp: settings.transcriptPostProcessingMode)
    }

    var tidyUpRoute: RemyHome.TidyUpRoute? {
        let mode = settings.transcriptPostProcessingMode
        switch mode {
        case .ollama:
            return RemyHome.route(for: mode, model: settings.ollamaModel, server: settings.ollamaBaseURL)
        case .openRouter:
            return RemyHome.route(for: mode, model: settings.openRouterModel)
        case .openAICompatible:
            return RemyHome.route(for: mode, model: settings.openAICompatibleModel, server: settings.openAICompatibleBaseURL)
        case .profile:
            let profile = cleanupProfiles?.selectedProfile
            return RemyHome.route(for: mode, model: profile?.model ?? "", server: profile?.baseURL ?? "",
                                  profileName: profile?.name)
        default:
            return RemyHome.route(for: mode)
        }
    }

    /// The method switching tidy-up on would use; `.none` when none applies.
    var tidyUpModeToTurnOn: TranscriptPostProcessingMode {
        RemyHome.tidyUpModeWhenTurningOn(
            remembered: settings.tidyUpModeBeforeOff,
            language: dictationLanguage,
            appleIntelligenceAvailable: isAppleIntelligenceCleanupAvailable,
            vocabularyCorrectionAvailable: settings.engineChoice == .parakeet
                && settings.parakeetModelChoice.supportsFluidAudioVocabulary)
    }

    /// Home's and the menu bar's switch. Switching on downloads the English
    /// cleanup model in the background when it isn't on this Mac yet.
    func setTidyUp(_ on: Bool) {
        guard on != RemyHome.isTidyUpOn(settings.transcriptPostProcessingMode) else { return }
        guard on else {
            // A deliberate "off" must not be undone by a pending automatic restore.
            settings.pendingVocabularyModeRestore = false
            settings.transcriptPostProcessingMode = .none
            return
        }
        let mode = tidyUpModeToTurnOn
        guard mode != .none, setupDownloadTask == nil else { return }
        if mode == .s1Mini, !s1MiniModelManager.isModelDownloaded {
            setupDownloadError = nil
            setupDownloadTask = Task { [weak self] in
                guard let self else { return }
                let failure = await self.runSetupDownloads(
                    language: self.dictationLanguage, speechModel: nil, cleanup: .s1Mini)
                // Without its model the switch would read "on" but tidy nothing.
                if case .cleanup = failure { self.settings.transcriptPostProcessingMode = .none }
                self.setupDownloadTask = nil
            }
        } else {
            settings.transcriptPostProcessingMode = mode
        }
    }

    func languageChange(to language: SupportedLanguage) -> RemyHome.LanguageChange {
        RemyHome.languageChange(
            to: language,
            engine: settings.engineChoice,
            currentModel: settings.parakeetModelChoice,
            currentTidyUp: settings.transcriptPostProcessingMode,
            hasNeuralEngine: Hardware.canUseAppleNeuralEngine,
            appleIntelligenceAvailable: isAppleIntelligenceCleanupAvailable,
            modelOnDisk: { [parakeetEngine] in parakeetEngine.checkModelOnDisk(for: $0) })
    }

    /// Applies a language change from Home. When it needs a new speech model
    /// and that download fails, the previous language and model come back, so
    /// a working setup is never left without a model.
    func applyLanguageChange(_ change: RemyHome.LanguageChange) {
        guard setupDownloadTask == nil else { return }
        setupDownloadError = nil
        if settings.engineChoice == .appleSpeech {
            if let tidyUp = change.tidyUp { settings.transcriptPostProcessingMode = tidyUp }
            Task { await handleAppleSpeechLanguageChange(change.language) }
            return
        }
        guard let model = change.speechModel else {
            settings.selectedLanguage = change.language
            if let tidyUp = change.tidyUp { settings.transcriptPostProcessingMode = tidyUp }
            return
        }
        let previousLanguage = settings.selectedLanguage
        let previousModel = settings.parakeetModelChoice
        let previousTidyUp = settings.transcriptPostProcessingMode
        // Switch tidy-up with the language, not after the download, so the
        // English-only cleanup model never runs against the new language.
        if let tidyUp = change.tidyUp { settings.transcriptPostProcessingMode = tidyUp }
        let tidyUp = settings.transcriptPostProcessingMode
        setupDownloadTask = Task { [weak self] in
            guard let self else { return }
            let failure = await self.runSetupDownloads(language: change.language, speechModel: model, cleanup: tidyUp)
            if case .speech(let error) = failure {
                self.settings.selectedLanguage = previousLanguage
                self.settings.parakeetModelChoice = previousModel
                self.settings.transcriptPostProcessingMode = previousTidyUp
                await self.parakeetEngine.recheckModelOnDisk(for: previousModel)
                await self.handleParakeetModelSelectionChange(userInitiated: true)
                self.setupDownloadError = "Remy couldn\u{2019}t download \(model.displayName), so it kept \(previousLanguage.displayName). \(error.localizedDescription)"
            }
            self.setupDownloadTask = nil
        }
    }
}
