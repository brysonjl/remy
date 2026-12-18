import XCTest
import SwiftUI
@testable import Dictate_Anywhere

@MainActor
final class SetupAssistantTests: XCTestCase {
    // MARK: - Who sees the assistant

    func testFreshInstallShowsAssistantAndProvisionsDefaults() {
        let decision = RemySetup.launchDecision(
            storedCompletion: nil, hasStoredPreferences: false, speechModelOnDisk: false)
        XCTAssertTrue(decision.presentsAssistant)
        XCTAssertTrue(decision.provisionsNewInstallDefaults)
        XCTAssertEqual(decision.completionToStore, false)
    }

    func testUpdatingInstallWithSavedPreferencesSkipsAssistant() {
        let decision = RemySetup.launchDecision(
            storedCompletion: nil, hasStoredPreferences: true, speechModelOnDisk: false)
        XCTAssertFalse(decision.presentsAssistant)
        XCTAssertFalse(decision.provisionsNewInstallDefaults)
        XCTAssertEqual(decision.completionToStore, true)
    }

    func testUpdatingInstallWithOnlyADownloadedModelSkipsAssistant() {
        let decision = RemySetup.launchDecision(
            storedCompletion: nil, hasStoredPreferences: false, speechModelOnDisk: true)
        XCTAssertFalse(decision.presentsAssistant)
        XCTAssertFalse(decision.provisionsNewInstallDefaults)
        XCTAssertEqual(decision.completionToStore, true)
    }

    func testStoredCompletionWinsAndIsNotRewritten() {
        var checkedDisk = false
        func onDisk() -> Bool { checkedDisk = true; return true }

        let finished = RemySetup.launchDecision(
            storedCompletion: true, hasStoredPreferences: false, speechModelOnDisk: onDisk())
        XCTAssertFalse(finished.presentsAssistant)
        XCTAssertNil(finished.completionToStore)

        // A new install that quit before finishing sees the assistant again,
        // even though its own launch has since saved preferences.
        let unfinished = RemySetup.launchDecision(
            storedCompletion: false, hasStoredPreferences: true, speechModelOnDisk: onDisk())
        XCTAssertTrue(unfinished.presentsAssistant)
        XCTAssertFalse(unfinished.provisionsNewInstallDefaults)
        XCTAssertNil(unfinished.completionToStore)
        XCTAssertFalse(checkedDisk, "A stored answer should not scan the model folder")
    }

    func testConfigurationVersionAloneIsNotAnExistingInstall() {
        // Startup writes the configuration version before Settings loads, even
        // on a brand-new install.
        XCTAssertFalse(RemySetup.hasStoredPreferences { $0 == RemyMigrationPreferences.schemaKey })
        XCTAssertTrue(RemySetup.hasStoredPreferences { $0 == "transcriptPostProcessingMode" })
        XCTAssertTrue(RemySetup.hasStoredPreferences { $0 == "hotkeyBindings" })
        XCTAssertFalse(RemySetup.hasStoredPreferences { _ in false })
    }

    func testEveryEarlierFirstLaunchLeavesAMarkerTheCheckSees() {
        // Every released build wrote the cleanup mode on first launch.
        XCTAssertTrue(RemyMigrationPreferences.migratableKeys.contains("transcriptPostProcessingMode"))
        XCTAssertFalse(RemyMigrationPreferences.migratableKeys.contains(RemySetup.completedKey),
                       "The completion flag must not count as an existing install")
    }

    func testTestHostNeverShowsAssistant() {
        XCTAssertFalse(AppState().isSetupAssistantPresented)
    }

    // MARK: - Launch check against a real preferences store

    private func withScratchDefaults(_ body: (UserDefaults) throws -> Void) rethrows {
        let suite = "remy.setup-assistant-tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    func testFreshInstallGetsMacLanguageRecommendedModelAndRightOption() throws {
        try withScratchDefaults { defaults in
            // Startup always writes the configuration version first.
            defaults.set(1, forKey: RemyMigrationPreferences.schemaKey)
            let presents = Settings.prepareSetupLaunch(
                in: defaults, preferredLanguages: ["de-DE"], hasNeuralEngine: true, speechModelOnDisk: false)

            XCTAssertTrue(presents)
            XCTAssertEqual(defaults.object(forKey: RemySetup.completedKey) as? Bool, false)
            // The key names Settings reads.
            XCTAssertEqual(defaults.string(forKey: "selectedLanguage"), "de")
            XCTAssertEqual(defaults.string(forKey: "parakeetModelChoice"),
                           RemySetup.recommendedModel(for: .german, hasNeuralEngine: true).rawValue)
            let data = try XCTUnwrap(defaults.data(forKey: "hotkeyBindings"))
            let bindings = try JSONDecoder().decode([HotkeyBinding].self, from: data)
            XCTAssertEqual(bindings.count, 1)
            XCTAssertEqual(RemySetup.KeyChoice.matching(bindings[0]), .rightOption)
            XCTAssertEqual(bindings[0].mode, .holdToRecord)

            // Relaunching before finishing shows it again without resetting choices.
            defaults.set("fr", forKey: "selectedLanguage")
            XCTAssertTrue(Settings.prepareSetupLaunch(
                in: defaults, preferredLanguages: ["de-DE"], hasNeuralEngine: true, speechModelOnDisk: false))
            XCTAssertEqual(defaults.string(forKey: "selectedLanguage"), "fr")
        }
    }

    func testUpdateFromAnEarlierVersionIsLeftAlone() {
        withScratchDefaults { defaults in
            defaults.set(1, forKey: RemyMigrationPreferences.schemaKey)
            defaults.set("none", forKey: "transcriptPostProcessingMode")
            let presents = Settings.prepareSetupLaunch(
                in: defaults, preferredLanguages: ["de-DE"], hasNeuralEngine: true, speechModelOnDisk: false)

            XCTAssertFalse(presents)
            XCTAssertEqual(defaults.object(forKey: RemySetup.completedKey) as? Bool, true)
            XCTAssertNil(defaults.object(forKey: "selectedLanguage"))
            XCTAssertNil(defaults.object(forKey: "parakeetModelChoice"))
            XCTAssertNil(defaults.object(forKey: "hotkeyBindings"), "Existing users keep the default ⌃⌥⌘ key")
        }
    }

    func testOldSingleHotkeyInstallIsLeftAlone() {
        withScratchDefaults { defaults in
            defaults.set(49, forKey: "hotkeyKeyCode")
            XCTAssertFalse(Settings.prepareSetupLaunch(
                in: defaults, preferredLanguages: ["en-US"], hasNeuralEngine: true, speechModelOnDisk: false))
            XCTAssertNil(defaults.object(forKey: "hotkeyBindings"))
        }
    }

    func testInstallWithOnlyADownloadedModelIsLeftAlone() {
        withScratchDefaults { defaults in
            XCTAssertFalse(Settings.prepareSetupLaunch(
                in: defaults, preferredLanguages: ["en-US"], hasNeuralEngine: true, speechModelOnDisk: true))
            XCTAssertEqual(defaults.object(forKey: RemySetup.completedKey) as? Bool, true)
            XCTAssertNil(defaults.object(forKey: "hotkeyBindings"))
        }
    }

    func testFinishedSetupStaysFinished() {
        withScratchDefaults { defaults in
            defaults.set(true, forKey: RemySetup.completedKey)
            XCTAssertFalse(Settings.prepareSetupLaunch(
                in: defaults, preferredLanguages: ["en-US"], hasNeuralEngine: true, speechModelOnDisk: false))
            XCTAssertNil(defaults.object(forKey: "hotkeyBindings"))
        }
    }

    // MARK: - New-install defaults

    func testInitialLanguageFollowsTheMac() {
        XCTAssertEqual(RemySetup.initialLanguage(preferredLanguages: ["de-DE", "en-US"], hasNeuralEngine: true), .german)
        XCTAssertEqual(RemySetup.initialLanguage(preferredLanguages: ["fr-CA"], hasNeuralEngine: true), .french)
        XCTAssertEqual(RemySetup.initialLanguage(preferredLanguages: ["en-GB"], hasNeuralEngine: true), .english)
    }

    func testNorwegianBokmalAndNynorskMapToNorwegian() throws {
        let available = ParakeetModelChoice.catalogLanguages(hasNeuralEngine: true)
        try XCTSkipUnless(available.contains(.norwegian), "No Norwegian model in this catalog")
        XCTAssertEqual(RemySetup.initialLanguage(preferredLanguages: ["nb-NO"], hasNeuralEngine: true), .norwegian)
        XCTAssertEqual(RemySetup.initialLanguage(preferredLanguages: ["nn-NO"], hasNeuralEngine: true), .norwegian)
    }

    func testUnsupportedLanguagesFallThroughToTheNextOrEnglish() {
        XCTAssertEqual(RemySetup.initialLanguage(preferredLanguages: ["xx-YY", "es-ES"], hasNeuralEngine: true), .spanish)
        XCTAssertEqual(RemySetup.initialLanguage(preferredLanguages: ["xx-YY"], hasNeuralEngine: true), .english)
        XCTAssertEqual(RemySetup.initialLanguage(preferredLanguages: [], hasNeuralEngine: true), .english)
    }

    func testInitialLanguageIsAlwaysOneAModelHere() {
        for neural in [true, false] {
            let available = ParakeetModelChoice.catalogLanguages(hasNeuralEngine: neural)
            for identifier in ["de-DE", "zh-Hans-CN", "nb-NO", "ja-JP", "en-US"] {
                let language = RemySetup.initialLanguage(preferredLanguages: [identifier], hasNeuralEngine: neural)
                XCTAssertTrue(available.contains(language), "\(identifier) → \(language) on neural=\(neural)")
            }
        }
    }

    func testRecommendedModelMatchesTheCatalogRecommendation() {
        XCTAssertEqual(RemySetup.recommendedModel(for: .english, hasNeuralEngine: true), .englishOnly)
        XCTAssertEqual(RemySetup.recommendedModel(for: .german, hasNeuralEngine: true), .multilingual)
        for language in ParakeetModelChoice.catalogLanguages(hasNeuralEngine: true) {
            let model = RemySetup.recommendedModel(for: language, hasNeuralEngine: true)
            XCTAssertTrue(model.supportsLanguage(language), "\(model) should support \(language)")
        }
    }

    func testNewInstallKeyIsHoldRightOption() {
        let binding = RemySetup.newInstallHotkeyBinding()
        XCTAssertNil(binding.keyCode)
        XCTAssertEqual(binding.mode, .holdToRecord)
        XCTAssertEqual(binding.modifiers, Settings.normalizedHotkeyModifiers([.option, .rightOption]))
        XCTAssertTrue(binding.modifiers.contains(.rightOption))
        XCTAssertFalse(binding.modifiers.contains(.leftOption))
        XCTAssertEqual(binding.displayName, "R\u{2325}")
        XCTAssertEqual(RemySetup.KeyChoice.matching(binding), .rightOption)
    }

    func testExistingUsersDefaultKeyIsUnchanged() {
        // Installs that never changed their key rely on this unsaved default.
        let binding = HotkeyBinding.defaultBinding
        XCTAssertEqual(binding.modifiers, Settings.normalizedHotkeyModifiers([.control, .option, .command]))
        XCTAssertEqual(binding.mode, .holdToRecord)
    }

    func testKeyChoicesRoundTripAndKeepTheBindingID() {
        for choice in RemySetup.KeyChoice.allCases {
            let id = UUID()
            let binding = choice.binding(id: id, mode: .handsFreeToggle)
            XCTAssertEqual(binding.id, id)
            XCTAssertEqual(binding.mode, .handsFreeToggle)
            XCTAssertEqual(RemySetup.KeyChoice.matching(binding), choice)
        }
        XCTAssertNil(RemySetup.KeyChoice.matching(HotkeyBinding(
            id: UUID(), keyCode: 49, modifiersRawValue: HotkeyModifiers.option.rawValue,
            displayName: "⌥Space", mode: .holdToRecord)))
    }

    // MARK: - Cleanup

    func testCleanupIsOnByDefaultWherePossible() {
        XCTAssertEqual(RemySetup.recommendedCleanup(language: .english, appleIntelligenceAvailable: true), .s1Mini)
        XCTAssertEqual(RemySetup.recommendedCleanup(language: .english, appleIntelligenceAvailable: false), .s1Mini)
        XCTAssertEqual(RemySetup.recommendedCleanup(language: .german, appleIntelligenceAvailable: true), .appleIntelligence)
        XCTAssertEqual(RemySetup.recommendedCleanup(language: .german, appleIntelligenceAvailable: false), .none)
    }

    func testEnglishCleanupModelIsOnlyOfferedForEnglish() {
        XCTAssertEqual(RemySetup.cleanupOptions(language: .english, appleIntelligenceAvailable: true),
                       [.s1Mini, .appleIntelligence, .none])
        XCTAssertEqual(RemySetup.cleanupOptions(language: .french, appleIntelligenceAvailable: true),
                       [.appleIntelligence, .none])
        XCTAssertEqual(RemySetup.cleanupOptions(language: .french, appleIntelligenceAvailable: false), [.none])
    }

    // MARK: - Shortcut presses while the assistant is open

    func testShortcutDoesNotDictateUntilTheTryStep() {
        let appState = AppState()
        appState.isSetupAssistantPresented = true
        appState.isSetupAssistantWindowVisible = { true }

        appState.setupAssistantHotkeyPhase = .ignore
        XCTAssertTrue(appState.consumeSetupAssistantHotkey())
        XCTAssertEqual(appState.setupAssistantKeyPresses, 0)

        appState.setupAssistantHotkeyPhase = .practice
        XCTAssertTrue(appState.consumeSetupAssistantHotkey())
        XCTAssertTrue(appState.consumeSetupAssistantHotkey())
        XCTAssertEqual(appState.setupAssistantKeyPresses, 2)

        appState.setupAssistantHotkeyPhase = .dictate
        XCTAssertFalse(appState.consumeSetupAssistantHotkey())

        // Closing the window mid-setup must not leave a dead shortcut.
        appState.setupAssistantHotkeyPhase = .ignore
        appState.isSetupAssistantWindowVisible = { false }
        XCTAssertFalse(appState.consumeSetupAssistantHotkey())
        appState.isSetupAssistantWindowVisible = { true }

        appState.isSetupAssistantPresented = false
        appState.setupAssistantHotkeyPhase = .ignore
        XCTAssertFalse(appState.consumeSetupAssistantHotkey(), "A closed assistant never swallows the key")
    }

    func testOnlyTheTryStepTakesDictationsFromRemysOwnWindow() {
        let appState = AppState()
        appState.isSetupAssistantWindowVisible = { true }
        appState.setupAssistantHotkeyPhase = .dictate
        XCTAssertFalse(appState.deliversDictationToSetupAssistant, "Closed assistant")

        appState.isSetupAssistantPresented = true
        XCTAssertTrue(appState.deliversDictationToSetupAssistant)

        appState.setupAssistantHotkeyPhase = .practice
        XCTAssertFalse(appState.deliversDictationToSetupAssistant)

        appState.setupAssistantHotkeyPhase = .dictate
        appState.isSetupAssistantWindowVisible = { false }
        XCTAssertFalse(appState.deliversDictationToSetupAssistant)
    }

    func testRepeatedPracticeDictationsAreDistinct() {
        XCTAssertNotEqual(SetupAssistantPracticeDictation(text: "Hello."),
                          SetupAssistantPracticeDictation(text: "Hello."))
    }

    func testApplyingAKeyReplacesOnlyTheFirstShortcut() {
        let settings = Settings.shared
        let saved = settings.hotkeyBindings
        defer { settings.hotkeyBindings = saved }
        let first = HotkeyBinding.defaultBinding
        let second = HotkeyBinding(id: UUID(), keyCode: 49, modifiersRawValue: HotkeyModifiers.option.rawValue,
                                   displayName: "⌥Space", mode: .handsFreeToggle)
        settings.hotkeyBindings = [first, second]

        let appState = AppState(permissions: Permissions(statusProvider: { (true, false) }))
        appState.applySetupHotkey(.rightOption, mode: .holdToRecord)

        XCTAssertEqual(settings.hotkeyBindings.count, 2)
        XCTAssertEqual(settings.hotkeyBindings[0].id, first.id)
        XCTAssertEqual(RemySetup.KeyChoice.matching(settings.hotkeyBindings[0]), .rightOption)
        XCTAssertEqual(settings.hotkeyBindings[1], second)

        appState.setSetupHotkeyMode(.handsFreeToggle)
        XCTAssertEqual(settings.hotkeyBindings[0].mode, .handsFreeToggle)
        XCTAssertEqual(RemySetup.KeyChoice.matching(settings.hotkeyBindings[0]), .rightOption)
    }

    func testFinishingRecordsCompletion() {
        let settings = Settings.shared
        let saved = settings.setupAssistantCompleted
        defer { settings.setupAssistantCompleted = saved }
        let appState = AppState()
        appState.presentSetupAssistant()
        XCTAssertTrue(appState.isSetupAssistantPresented)
        appState.setupAssistantHotkeyPhase = .practice
        appState.finishSetupAssistant()
        XCTAssertFalse(appState.isSetupAssistantPresented)
        XCTAssertTrue(settings.setupAssistantCompleted)
        XCTAssertEqual(appState.setupAssistantHotkeyPhase, .ignore)
    }

    // MARK: - Screens

    /// Writes each step to a PNG so the layout can be checked by eye.
    func testSetupAssistantStepsRender() async throws {
        let appState = AppState(permissions: Permissions(statusProvider: { (false, false) }))
        appState.presentSetupAssistant()
        let steps: [SetupAssistantView.Step] = [.welcome, .model, .cleanup, .permissions, .key, .tryIt, .done]
        for step in steps {
            let host = NSHostingView(rootView: SetupAssistantView(step: step, path: .choose).environment(appState))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 720),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.orderFront(nil)
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(200))
            host.display()
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("remy-setup-\(step).png")
            try png.write(to: url)
            window.close()
            print("SETUP_SCREENSHOT \(url.path)")
        }
    }
}
