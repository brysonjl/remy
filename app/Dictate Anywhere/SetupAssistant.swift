//
//  SetupAssistant.swift
//  Dictate Anywhere
//
//  First-launch setup assistant: who sees it, new-install defaults, and the
//  AppState actions its screens call.
//

import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Setup assistant policy. Decisions are pure so tests need no live Mac state.
enum RemySetup {
    static let completedKey = "remySetupAssistantCompleted"

    struct LaunchDecision: Equatable {
        /// Show the assistant at launch.
        let presentsAssistant: Bool
        /// Store new-install defaults (language, model, key) before Settings reads them.
        let provisionsNewInstallDefaults: Bool
        /// Value to store for `completedKey` when none is stored yet.
        let completionToStore: Bool?
    }

    /// An install that already has Remy preferences or a speech model on disk
    /// is recorded as set up, so updating never shows the assistant.
    static func launchDecision(
        storedCompletion: Bool?,
        hasStoredPreferences: Bool,
        speechModelOnDisk: @autoclosure () -> Bool
    ) -> LaunchDecision {
        if let storedCompletion {
            return LaunchDecision(
                presentsAssistant: !storedCompletion, provisionsNewInstallDefaults: false, completionToStore: nil)
        }
        if hasStoredPreferences || speechModelOnDisk() {
            return LaunchDecision(
                presentsAssistant: false, provisionsNewInstallDefaults: false, completionToStore: true)
        }
        return LaunchDecision(presentsAssistant: true, provisionsNewInstallDefaults: true, completionToStore: false)
    }

    /// Any Remy-owned preference means an earlier build has run here. The
    /// configuration-version key is excluded: startup writes it before Settings loads.
    static func hasStoredPreferences(isStored: (String) -> Bool) -> Bool {
        RemyMigrationPreferences.migratableKeys.contains {
            $0 != RemyMigrationPreferences.schemaKey && isStored($0)
        }
    }

    /// The first of the Mac's preferred languages that a speech model on this
    /// Mac supports, else English.
    static func initialLanguage(preferredLanguages: [String], hasNeuralEngine: Bool) -> SupportedLanguage {
        let available = ParakeetModelChoice.catalogLanguages(hasNeuralEngine: hasNeuralEngine)
        for identifier in preferredLanguages {
            guard let code = Locale(identifier: identifier).language.languageCode?.identifier else { continue }
            let normalized = (code == "nb" || code == "nn") ? SupportedLanguage.norwegian.rawValue : code
            if let language = SupportedLanguage(rawValue: normalized), available.contains(language) {
                return language
            }
        }
        return .english
    }

    /// Speech model progress is estimated, and stops at 90% while the real
    /// download and preparation finish; past that point, say so instead of
    /// showing a percentage that no longer moves.
    static func speechDownloadProgress(model: ParakeetModelChoice, progress: Double) -> SetupDownloadProgress {
        if model != .englishOnly, progress >= 0.9 {
            return SetupDownloadProgress(
                text: "Finishing \(model.displayName)\u{2026} this can take a few minutes", progress: nil)
        }
        return SetupDownloadProgress(
            text: "Downloading \(model.displayName) \u{00B7} \(Int(progress * 100))%", progress: progress)
    }

    static func recommendedModel(for language: SupportedLanguage, hasNeuralEngine: Bool) -> ParakeetModelChoice {
        ParakeetModelChoice.recommendedCatalogChoices(for: language, hasNeuralEngine: hasNeuralEngine).first
            ?? ParakeetModelChoice.availableFallback(for: language, hasNeuralEngine: hasNeuralEngine)
    }

    /// The models "Let me choose" offers, recommended first.
    static func speechModelOptions(for language: SupportedLanguage, hasNeuralEngine: Bool) -> [ParakeetModelChoice] {
        let recommended = ParakeetModelChoice.recommendedCatalogChoices(for: language, hasNeuralEngine: hasNeuralEngine)
        if !recommended.isEmpty { return recommended }
        let compatible = ParakeetModelChoice.compatibleCatalogChoices(for: language, hasNeuralEngine: hasNeuralEngine)
        return compatible.isEmpty
            ? [ParakeetModelChoice.availableFallback(for: language, hasNeuralEngine: hasNeuralEngine)]
            : Array(compatible.prefix(3))
    }

    /// On-device cleanup choices, recommended first. Cleanup is on by default:
    /// the English cleanup model where it applies, else Apple Intelligence.
    static func cleanupOptions(
        language: SupportedLanguage, appleIntelligenceAvailable: Bool
    ) -> [TranscriptPostProcessingMode] {
        var options: [TranscriptPostProcessingMode] = []
        if language == .english { options.append(.s1Mini) }
        if appleIntelligenceAvailable { options.append(.appleIntelligence) }
        options.append(.none)
        return options
    }

    static func recommendedCleanup(
        language: SupportedLanguage, appleIntelligenceAvailable: Bool
    ) -> TranscriptPostProcessingMode {
        cleanupOptions(language: language, appleIntelligenceAvailable: appleIntelligenceAvailable).first ?? .none
    }

    /// Single-key dictation shortcuts the assistant offers.
    enum KeyChoice: CaseIterable, Identifiable {
        case rightOption
        case function
        case controlOptionCommand

        var id: Self { self }

        var modifiers: HotkeyModifiers {
            switch self {
            case .rightOption: return [.option, .rightOption]
            case .function: return [.function]
            case .controlOptionCommand: return [.control, .option, .command]
            }
        }

        var title: String {
            switch self {
            case .rightOption: return "Right \u{2325} Option"
            case .function: return "fn / Globe"
            case .controlOptionCommand: return "\u{2303} \u{2325} \u{2318} together"
            }
        }

        /// How the key reads inside a sentence ("Hold right ⌥ to talk").
        var spokenName: String {
            switch self {
            case .rightOption: return "right \u{2325}"
            case .function: return "fn"
            case .controlOptionCommand: return "\u{2303}\u{2325}\u{2318}"
            }
        }

        var note: String {
            switch self {
            case .rightOption:
                return "One key, just right of the space bar."
            case .function:
                return "If it opens the emoji picker, set \u{201C}Press Globe key to\u{201D} to \u{201C}Do Nothing\u{201D} in Keyboard settings."
            case .controlOptionCommand:
                return "Hold all three. Remy\u{2019}s previous default."
            }
        }

        static func matching(_ binding: HotkeyBinding?) -> KeyChoice? {
            guard let binding, binding.keyCode == nil else { return nil }
            return allCases.first {
                Settings.normalizedHotkeyModifiers($0.modifiers) == binding.modifiers
            }
        }

        func binding(id: UUID = UUID(), mode: HotkeyMode = .holdToRecord) -> HotkeyBinding {
            let normalized = Settings.normalizedHotkeyModifiers(modifiers)
            return HotkeyBinding(
                id: id, keyCode: nil, modifiersRawValue: normalized.rawValue,
                displayName: Settings.displayName(keyCode: nil, modifiers: normalized), mode: mode)
        }
    }

    /// New installs hold right ⌥ to talk. Existing installs keep their binding.
    static func newInstallHotkeyBinding() -> HotkeyBinding {
        KeyChoice.rightOption.binding()
    }
}

/// A try-it dictation for the assistant or Home. Each one is distinct, so
/// saying the same words twice still shows up.
struct PracticeDictation: Equatable {
    let id = UUID()
    let text: String
}

struct SetupDownloadProgress: Equatable {
    let text: String
    let progress: Double?
}

/// What a dictation shortcut press does while the assistant is open.
enum SetupAssistantHotkeyPhase {
    /// Before the key step: a press must not start a half-configured dictation.
    case ignore
    /// The key step counts presses so the person can see the key works.
    case practice
    /// The try-it step dictates normally.
    case dictate
}

extension AppState {
    var isAppleIntelligenceCleanupAvailable: Bool {
        guard #available(macOS 26, *) else { return false }
        return AIPostProcessingService.availability == .available
    }

    func presentSetupAssistant() {
        if setupDownloadTask == nil { setupDownloadError = nil }
        setupAssistantHotkeyPhase = .ignore
        isSetupAssistantPresented = true
    }

    /// Finishing or skipping both record setup as done; downloads keep going.
    func finishSetupAssistant() {
        settings.setupAssistantCompleted = true
        setupAssistantHotkeyPhase = .ignore
        isSetupAssistantPresented = false
    }

    /// True when the assistant handled the shortcut press itself. With its
    /// window closed, the shortcut works as usual.
    func consumeSetupAssistantHotkey() -> Bool {
        guard isSetupAssistantPresented, isMainWindowVisible() else { return false }
        switch setupAssistantHotkeyPhase {
        case .ignore:
            return true
        case .practice:
            setupAssistantKeyPresses += 1
            return true
        case .dictate:
            return false
        }
    }

    /// A dictation started from the assistant's own window on the try-it step
    /// goes to the assistant rather than the clipboard.
    var deliversDictationToSetupAssistant: Bool {
        isSetupAssistantPresented && setupAssistantHotkeyPhase == .dictate && isMainWindowVisible()
    }

    /// Replaces the first dictation shortcut, keeping any others.
    func applySetupHotkey(_ choice: RemySetup.KeyChoice, mode: HotkeyMode) {
        if let first = settings.hotkeyBindings.first {
            settings.updateBinding(choice.binding(id: first.id, mode: mode))
        } else {
            settings.hotkeyBindings = [choice.binding(mode: mode)]
        }
        if permissions.accessibilityGranted { hotkeyService.restartMonitoring() }
    }

    func setSetupHotkeyMode(_ mode: HotkeyMode) {
        guard var first = settings.hotkeyBindings.first, first.mode != mode else { return }
        first.mode = mode
        settings.updateBinding(first)
        if permissions.accessibilityGranted { hotkeyService.restartMonitoring() }
    }

    var isSetupDownloadRunning: Bool { setupDownloadTask != nil }

    /// Starts the speech model, then cleanup, in the background. A nil model
    /// keeps the speech setup that is already working.
    func startSetupDownloads(
        language: SupportedLanguage,
        speechModel: ParakeetModelChoice?,
        cleanup: TranscriptPostProcessingMode
    ) {
        guard setupDownloadTask == nil else { return }
        setupDownloadError = nil
        setupDownloadTask = Task { [weak self] in
            await self?.runSetupDownloads(language: language, speechModel: speechModel, cleanup: cleanup)
            self?.setupDownloadTask = nil
        }
    }

    enum SetupDownloadFailure {
        case speech(Error)
        case cleanup(Error)
    }

    /// Returns which download failed, if one did. The message for the person
    /// is stored in `setupDownloadError` either way.
    @discardableResult
    func runSetupDownloads(
        language: SupportedLanguage,
        speechModel: ParakeetModelChoice?,
        cleanup: TranscriptPostProcessingMode
    ) async -> SetupDownloadFailure? {
        if let speechModel {
            if settings.selectedLanguage != language { settings.selectedLanguage = language }
            if settings.engineChoice != .parakeet || settings.parakeetModelChoice != speechModel {
                settings.parakeetModelChoice = speechModel
                await parakeetEngine.recheckModelOnDisk(for: speechModel)
                if settings.engineChoice != .parakeet {
                    await handleEngineSelectionChange(.parakeet)
                } else {
                    await handleParakeetModelSelectionChange(userInitiated: true)
                }
            }
            if !parakeetEngine.isModelDownloaded {
                do {
                    try await parakeetEngine.downloadModel()
                    await handleParakeetModelSelectionChange(userInitiated: true)
                } catch {
                    setupDownloadError = "The speech model could not be downloaded. \(error.localizedDescription)"
                    return .speech(error)
                }
            } else if !activeEngine.isReady {
                await prepareActiveEngine()
            }
        }
        if settings.transcriptPostProcessingMode != cleanup {
            settings.transcriptPostProcessingMode = cleanup
        }
        if cleanup == .s1Mini, !s1MiniModelManager.isModelDownloaded {
            do {
                try await s1MiniModelManager.downloadModel()
            } catch {
                setupDownloadError = "The cleanup model could not be downloaded. \(error.localizedDescription)"
                return .cleanup(error)
            }
        }
        await prepareCleanupEngineIfNeeded()
        return nil
    }

    /// The line Home and the assistant show while a download or preparation runs.
    var setupDownloadProgress: SetupDownloadProgress? {
        let engine = parakeetEngine
        let s1Mini = s1MiniModelManager
        if engine.isDownloading {
            return RemySetup.speechDownloadProgress(model: settings.parakeetModelChoice, progress: engine.downloadProgress)
        }
        if isPreparingEngine {
            return SetupDownloadProgress(text: "Preparing the speech model\u{2026}", progress: nil)
        }
        if s1Mini.isDownloading {
            let percent = Int(s1Mini.downloadProgress * 100)
            return SetupDownloadProgress(
                text: "Downloading the cleanup model \u{00B7} \(percent)%", progress: s1Mini.downloadProgress)
        }
        if s1Mini.isVerifying {
            return SetupDownloadProgress(text: "Checking the cleanup model\u{2026}", progress: nil)
        }
        if isSetupDownloadRunning {
            return SetupDownloadProgress(text: "Getting things ready\u{2026}", progress: nil)
        }
        return nil
    }
}
