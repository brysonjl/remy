import XCTest
import SwiftUI
@testable import Dictate_Anywhere

/// Home page and menu bar policy. Pure decisions, so no test touches the
/// test host's stored settings.
@MainActor
final class HomeTests: XCTestCase {

    // MARK: - Sidebar

    func testOnlyHomeAndHistorySitAboveAdvanced() {
        XCTAssertEqual(SidebarPage.allCases.filter { !$0.isAdvanced }, [.home, .history])
        XCTAssertEqual(SidebarPage.allCases.first, .home)
    }

    func testWindowOpensOnHome() {
        XCTAssertEqual(AppState().selectedPage, .home)
    }

    // MARK: - Dictation key

    func testRightOptionReadsAsWordsInHints() {
        let binding = RemySetup.KeyChoice.rightOption.binding()
        XCTAssertEqual(RemyHome.keyName(for: binding), "right \u{2325}")
        XCTAssertEqual(RemyHome.talkHint(for: binding), "Hold right \u{2325} in any app to talk.")
    }

    func testTapModeHintSaysToTapAgain() {
        let binding = RemySetup.KeyChoice.function.binding(mode: .handsFreeToggle)
        XCTAssertEqual(RemyHome.talkHint(for: binding),
                       "Tap fn in any app to talk, and tap it again when you\u{2019}re done.")
        XCTAssertEqual(RemyHome.keyCaption(for: .handsFreeToggle), "Tap to start talking, tap again to insert.")
    }

    func testKeyedShortcutUsesItsOwnName() {
        let binding = HotkeyBinding(id: UUID(), keyCode: 96, modifiersRawValue: 0, displayName: "F5", mode: .holdToRecord)
        XCTAssertEqual(RemyHome.keyName(for: binding), "F5")
        XCTAssertEqual(RemyHome.talkHint(for: binding), "Hold F5 in any app to talk.")
    }

    func testFnShortcutIsSpacedInSentences() {
        let binding = HotkeyBinding(id: UUID(), keyCode: 96, modifiersRawValue: 0, displayName: "fnF5", mode: .handsFreeToggle)
        XCTAssertEqual(RemyHome.keyName(for: binding), "fn F5")
    }

    func testNoKeyGivesNoHint() {
        XCTAssertNil(RemyHome.talkHint(for: nil))
    }

    // MARK: - Tidy up my words

    func testOnlyOffCountsAsOff() {
        for mode in TranscriptPostProcessingMode.allCases {
            XCTAssertEqual(RemyHome.isTidyUpOn(mode), mode != .none, mode.rawValue)
        }
    }

    func testSwitchingOnRestoresTheRememberedMethod() {
        for remembered in [TranscriptPostProcessingMode.ollama, .openRouter, .openAICompatible, .profile, .s1Mini] {
            XCTAssertEqual(
                RemyHome.tidyUpModeWhenTurningOn(
                    remembered: remembered, language: .english,
                    appleIntelligenceAvailable: false, vocabularyCorrectionAvailable: false),
                remembered)
        }
    }

    func testSwitchingOnSkipsARememberedMethodThatNoLongerApplies() {
        XCTAssertEqual(
            RemyHome.tidyUpModeWhenTurningOn(
                remembered: .s1Mini, language: .german,
                appleIntelligenceAvailable: true, vocabularyCorrectionAvailable: false),
            .appleIntelligence, "English cleanup model, German speech")
        XCTAssertEqual(
            RemyHome.tidyUpModeWhenTurningOn(
                remembered: .appleIntelligence, language: .english,
                appleIntelligenceAvailable: false, vocabularyCorrectionAvailable: false),
            .s1Mini, "Apple Intelligence turned off since")
        XCTAssertEqual(
            RemyHome.tidyUpModeWhenTurningOn(
                remembered: .fluidAudioVocabulary, language: .english,
                appleIntelligenceAvailable: false, vocabularyCorrectionAvailable: false),
            .s1Mini, "Vocabulary correction needs a model that supports it")
    }

    func testSwitchingOnWithNothingRememberedUsesTheSetupRecommendation() {
        XCTAssertEqual(
            RemyHome.tidyUpModeWhenTurningOn(
                remembered: nil, language: .english,
                appleIntelligenceAvailable: true, vocabularyCorrectionAvailable: false),
            .s1Mini)
        XCTAssertEqual(
            RemyHome.tidyUpModeWhenTurningOn(
                remembered: nil, language: .german,
                appleIntelligenceAvailable: false, vocabularyCorrectionAvailable: false),
            TranscriptPostProcessingMode.none, "Nothing to switch on")
    }

    // MARK: - Runs on

    func testOnlyOnDeviceMethodsSayWordsStayOnThisMac() {
        for mode in TranscriptPostProcessingMode.allCases where mode != .none {
            let route = RemyHome.route(for: mode, model: "m", server: "http://localhost:11434", profileName: "Work")
            let onDevice: Set<TranscriptPostProcessingMode> = [.s1Mini, .appleIntelligence, .fluidAudioVocabulary]
            XCTAssertEqual(route?.staysOnThisMac, onDevice.contains(mode), mode.rawValue)
            if !onDevice.contains(mode) {
                XCTAssertFalse(route?.caption.contains("leave") ?? true, "\(mode.rawValue) must not claim privacy")
            }
        }
        XCTAssertNil(RemyHome.route(for: .none))
    }

    func testRemoteRoutesNameTheModelAndServer() {
        XCTAssertEqual(
            RemyHome.route(for: .ollama, model: "gemma4:31b", server: "http://192.168.1.20:11434"),
            RemyHome.TidyUpRoute(title: "Ollama \u{00B7} gemma4:31b",
                                 caption: "Your words go to the Ollama server at 192.168.1.20.", staysOnThisMac: false))
        XCTAssertEqual(RemyHome.route(for: .openAICompatible, model: "x", server: "https://api.example.com/v1")?.title,
                       "api.example.com \u{00B7} x")
        XCTAssertEqual(RemyHome.route(for: .profile, model: "x", server: "https://api.example.com", profileName: "Work")?.title,
                       "Profile \u{00B7} Work \u{00B7} x")
    }

    // MARK: - My words

    func testWordListShowsOnlyWhereItChangesWhatRemyTypes() {
        XCTAssertFalse(RemyHome.usesWordList(engine: .parakeet, tidyUp: .s1Mini))
        XCTAssertFalse(RemyHome.usesWordList(engine: .parakeet, tidyUp: .none))
        XCTAssertTrue(RemyHome.usesWordList(engine: .parakeet, tidyUp: .appleIntelligence))
        XCTAssertTrue(RemyHome.usesWordList(engine: .parakeet, tidyUp: .fluidAudioVocabulary))
        XCTAssertTrue(RemyHome.usesWordList(engine: .assemblyAI, tidyUp: .none))
    }

    // MARK: - Language

    private func change(
        to language: SupportedLanguage,
        engine: TranscriptionEngineChoice = .parakeet,
        model: ParakeetModelChoice,
        tidyUp: TranscriptPostProcessingMode,
        appleIntelligence: Bool = true,
        onDisk: Set<ParakeetModelChoice> = []
    ) -> RemyHome.LanguageChange {
        RemyHome.languageChange(
            to: language, engine: engine, currentModel: model, currentTidyUp: tidyUp,
            hasNeuralEngine: true, appleIntelligenceAvailable: appleIntelligence,
            modelOnDisk: { onDisk.contains($0) })
    }

    func testAModelThatUnderstandsTheNewLanguageIsKept() {
        let result = change(to: .german, model: .multilingual, tidyUp: .appleIntelligence)
        XCTAssertNil(result.speechModel)
        XCTAssertNil(result.tidyUp)
        XCTAssertFalse(result.needsConfirmation, "Nothing else changes, so no confirmation")
    }

    func testEnglishOnlyModelMovesToOneForTheNewLanguage() throws {
        let result = change(to: .german, model: .englishOnly, tidyUp: .appleIntelligence)
        let model = try XCTUnwrap(result.speechModel)
        XCTAssertTrue(model.supportsLanguage(.german))
        XCTAssertEqual(model, RemySetup.recommendedModel(for: .german, hasNeuralEngine: true))
        XCTAssertTrue(result.downloadsSpeechModel)
        XCTAssertTrue(result.needsConfirmation)
    }

    func testAModelAlreadyOnDiskNeedsNoDownload() throws {
        let recommended = RemySetup.recommendedModel(for: .german, hasNeuralEngine: true)
        let result = change(to: .german, model: .englishOnly, tidyUp: .none, onDisk: [recommended])
        XCTAssertEqual(result.speechModel, recommended)
        XCTAssertFalse(result.downloadsSpeechModel)
    }

    func testEnglishCleanupModelGivesWayForOtherLanguages() {
        XCTAssertEqual(change(to: .german, model: .multilingual, tidyUp: .s1Mini).tidyUp, .appleIntelligence)
        XCTAssertEqual(change(to: .german, model: .multilingual, tidyUp: .s1Mini, appleIntelligence: false).tidyUp,
                       TranscriptPostProcessingMode.none)
        XCTAssertNil(change(to: .english, model: .multilingual, tidyUp: .s1Mini).tidyUp)
        XCTAssertNil(change(to: .german, model: .multilingual, tidyUp: .ollama).tidyUp, "Other methods are kept")
    }

    func testVocabularyCorrectionTurnsOffWhenTheNewModelCantDoIt() throws {
        let result = change(to: .german, model: .compactEnglish, tidyUp: .fluidAudioVocabulary)
        let model = try XCTUnwrap(result.speechModel)
        XCTAssertFalse(model.supportsFluidAudioVocabulary, "Premise: the German model lacks vocabulary correction")
        XCTAssertEqual(result.tidyUp, TranscriptPostProcessingMode.none)
        XCTAssertTrue(RemyHome.confirmationText(for: result)
            .hasSuffix("Vocabulary correction turns off, because \(model.displayName) can\u{2019}t do it."))
    }

    func testAppleSpeechNeverSwitchesSpeechModel() {
        let result = change(to: .german, engine: .appleSpeech, model: .englishOnly, tidyUp: .s1Mini)
        XCTAssertNil(result.speechModel)
        XCTAssertEqual(result.tidyUp, .appleIntelligence)
    }

    func testConfirmationSaysWhatDownloadsAndWhatTidyUpBecomes() {
        let result = change(to: .german, model: .englishOnly, tidyUp: .s1Mini, appleIntelligence: false)
        let model = result.speechModel!
        let text = RemyHome.confirmationText(for: result)
        XCTAssertTrue(text.contains("German needs \(model.displayName)"), text)
        XCTAssertTrue(text.contains(model.sizeSummary), text)
        XCTAssertTrue(text.contains("dictation waits"), text)
        XCTAssertTrue(text.hasSuffix("Tidy-up turns off, because the cleanup model only handles English."), text)
    }

    // MARK: - Download progress

    func testSpeechDownloadShowsPercentUntilTheEstimateStops() {
        let early = RemySetup.speechDownloadProgress(model: .senseVoice, progress: 0.42)
        XCTAssertEqual(early.progress, 0.42)
        XCTAssertTrue(early.text.hasSuffix("42%"), early.text)

        let capped = RemySetup.speechDownloadProgress(model: .senseVoice, progress: 0.9)
        XCTAssertNil(capped.progress, "The estimate stops at 90%, so no percentage")
        XCTAssertEqual(capped.text, "Finishing \(ParakeetModelChoice.senseVoice.displayName)\u{2026} this can take a few minutes")
    }

    func testRealProgressKeepsItsPercentage() {
        // Parakeet v2 reports real progress, so 95% means 95%.
        let real = RemySetup.speechDownloadProgress(model: .englishOnly, progress: 0.95)
        XCTAssertEqual(real.progress, 0.95)
    }

    // MARK: - Screen

    /// Writes Home to a PNG so the layout can be checked by eye.
    func testHomeRenders() async throws {
        let appState = AppState(permissions: Permissions(statusProvider: { (true, true) }))
        try await render(HomeView().environment(appState), width: 860, name: "remy-home.png")
        let pending = RemyHome.languageChange(
            to: .german, engine: .parakeet, currentModel: .compactEnglish, currentTidyUp: .s1Mini,
            hasNeuralEngine: true, appleIntelligenceAvailable: false, modelOnDisk: { _ in false })
        try await render(HomeView(previewLanguageChange: pending, previewRoute: RemyHome.route(
            for: .openAICompatible, model: "gpt-oss-120b-long-model-name",
            server: "https://inference.example-cloud-provider.com/v1")).environment(appState),
            width: 680, name: "remy-home-narrow.png")
    }

    private func render(_ view: some View, width: CGFloat, name: String) async throws {
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: 1100),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        host.display()
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try png.write(to: url)
        window.close()
        print("HOME_SCREENSHOT \(url.path)")
    }

    // MARK: - Try it here

    func testHomeTakesDictationsOnlyWhileItIsOnScreen() {
        let appState = AppState()
        appState.isMainWindowVisible = { true }
        appState.isRemyActive = { true }
        appState.selectedPage = .home
        XCTAssertTrue(appState.deliversDictationToHome)

        appState.isRemyActive = { false }
        XCTAssertFalse(appState.deliversDictationToHome, "Another app is in front")
        appState.isRemyActive = { true }

        appState.selectedPage = .settings
        XCTAssertFalse(appState.deliversDictationToHome, "Another page")

        appState.selectedPage = .home
        appState.isMainWindowVisible = { false }
        XCTAssertFalse(appState.deliversDictationToHome, "Window closed")

        appState.isMainWindowVisible = { true }
        appState.isSetupAssistantPresented = true
        XCTAssertFalse(appState.deliversDictationToHome, "The assistant replaces Home")
    }
}
