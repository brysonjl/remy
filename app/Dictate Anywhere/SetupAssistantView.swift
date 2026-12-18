//
//  SetupAssistantView.swift
//  Dictate Anywhere
//
//  First-launch setup assistant: language, speech model, cleanup,
//  permissions, dictation key and a first try, in plain language.
//

import AppKit
import SwiftUI

struct SetupAssistantView: View {
    @Environment(AppState.self) private var appState

    enum Step: Hashable { case welcome, model, cleanup, permissions, key, tryIt, done }
    enum Path { case express, choose }
    enum SpeechChoice: Hashable {
        case keepCurrent
        case model(ParakeetModelChoice)
    }

    @State private var step: Step
    @State private var path: Path
    @State private var language: SupportedLanguage = .english
    @State private var startingLanguage: SupportedLanguage = .english
    @State private var speech: SpeechChoice = .keepCurrent
    @State private var cleanup: TranscriptPostProcessingMode = .none
    @State private var didLoad = false
    @State private var downloadsStarted = false
    @State private var keyPressBaseline = 0
    @State private var tryText = ""
    @State private var triedDictation = false
    @State private var didPromptAccessibility = false

    init(step: Step = .welcome, path: Path = .express) {
        _step = State(initialValue: step)
        _path = State(initialValue: path)
    }

    private var hasNeuralEngine: Bool { Hardware.canUseAppleNeuralEngine }

    private var steps: [Step] {
        path == .express
            ? [.welcome, .permissions, .key, .tryIt, .done]
            : [.welcome, .model, .cleanup, .permissions, .key, .tryIt, .done]
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                content
                    .frame(maxWidth: 680, alignment: .leading)
                    .padding(.horizontal, 44)
                    .padding(.top, 34)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
            }
            footer
        }
        .background(DS.Colors.bgWindow)
        .onAppear(perform: loadInitialChoices)
        .onChange(of: step) { _, _ in updateHotkeyPhase() }
        .onChange(of: appState.activeEngine.isReady) { _, _ in updateHotkeyPhase() }
        .onChange(of: appState.lastTranscript) { _, transcript in
            if step == .tryIt, !transcript.isEmpty { triedDictation = true }
        }
        .onChange(of: appState.setupAssistantPracticeDictation) { _, dictation in showTryResult(dictation?.text) }
    }

    // MARK: - Frame

    private var header: some View {
        HStack(spacing: 14) {
            Text(stepLabel.uppercased())
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .tracking(1.3)
                .foregroundStyle(DS.Colors.textSecondary)
            if let index = middleSteps.firstIndex(of: step) {
                HStack(spacing: 5) {
                    ForEach(middleSteps.indices, id: \.self) { item in
                        Capsule()
                            .fill(item <= index ? DS.Colors.accentDeep : DS.Colors.border)
                            .frame(width: 22, height: 4)
                    }
                }
                .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            if step != .done {
                Button("Skip Setup") { appState.finishSetupAssistant() }
                    .buttonStyle(.plain)
                    .font(DS.Fonts.ui(12.5, .medium))
                    .foregroundStyle(DS.Colors.textSecondary)
                    .help("Close the assistant. You can run it again from General.")
            }
        }
        .padding(.leading, 84)
        .padding(.trailing, 20)
        .frame(height: 52)
        .overlay(alignment: .bottom) { Rectangle().fill(DS.Colors.borderSoft).frame(height: 1) }
        .background(WindowDragArea())
    }

    private var middleSteps: [Step] { Array(steps.dropFirst().dropLast()) }

    private var stepLabel: String {
        switch step {
        case .welcome: return "Welcome to Remy"
        case .done: return "All set"
        default:
            let index = (middleSteps.firstIndex(of: step) ?? 0) + 1
            return "Step \(index) of \(middleSteps.count)"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: welcomeStep
        case .model: modelStep
        case .cleanup: cleanupStep
        case .permissions: permissionsStep
        case .key: keyStep
        case .tryIt: tryStep
        case .done: doneStep
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            footerStatus
            Spacer(minLength: 0)
            if canGoBack {
                Button("Back", action: goBack)
                    .buttonStyle(.dsSecondary)
            }
            switch step {
            case .welcome:
                EmptyView()
            case .done:
                Button("Open Settings") { appState.finishSetupAssistant() }
                    .buttonStyle(.dsSecondary)
                Button("Done") {
                    appState.finishSetupAssistant()
                    NSApp.keyWindow?.performClose(nil)
                }
                .buttonStyle(.dsPrimary)
                .keyboardShortcut(.defaultAction)
            default:
                Button(continueTitle, action: goForward)
                    .buttonStyle(.dsPrimary)
                    .disabled(!canContinue)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, minHeight: 68, maxHeight: 68)
        .background(DS.Colors.bgSidebar)
        .overlay(alignment: .top) { Rectangle().fill(DS.Colors.borderSoft).frame(height: 1) }
    }

    @ViewBuilder
    private var footerStatus: some View {
        if let error = appState.setupAssistantDownloadError {
            HStack(spacing: 10) {
                DSFieldMessage(text: error, tone: .error)
                Button("Try Again", action: startDownloads)
                    .buttonStyle(.dsSecondary)
            }
        } else if let status = downloadStatus {
            VStack(alignment: .leading, spacing: 6) {
                Text(status.text)
                    .font(DS.Fonts.ui(12.5))
                    .foregroundStyle(status.isDone ? DS.Colors.successText : DS.Colors.textSecondary)
                    .lineLimit(1)
                if let progress = status.progress {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(DS.Colors.accentDeep)
                        .frame(width: 280)
                        .accessibilityLabel(status.text)
                }
            }
        } else if step == .welcome || step == .model || step == .cleanup, staysOnThisMac {
            Label("Speech recognition and cleanup run on this Mac. What you say stays here.", systemImage: "lock")
                .font(DS.Fonts.ui(12.5))
                .foregroundStyle(DS.Colors.textSecondary)
        }
    }

    // MARK: - Welcome

    private var welcomeStep: some View {
        HStack(alignment: .top, spacing: 32) {
            Image("RemyWaiter")
                .resizable()
                .scaledToFit()
                .frame(width: 136)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Hi, I\u{2019}m Remy.")
                        .font(DS.Fonts.display(30, .bold))
                        .foregroundStyle(DS.Colors.ink)
                    Text("I type what you say, in any app. Let\u{2019}s get you set up \u{2014} any downloads run in the background while you go.")
                        .font(DS.Fonts.ui(14.5))
                        .foregroundStyle(DS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 12) {
                    Text("I\u{2019}ll mostly speak")
                        .font(DS.Fonts.ui(13.5, .semibold))
                        .foregroundStyle(DS.Colors.ink)
                    DSDropdown(
                        selection: Binding(get: { language }, set: changeLanguage),
                        options: ParakeetModelChoice.catalogLanguageOptions(
                            preserving: language, hasNeuralEngine: hasNeuralEngine),
                        title: \.displayWithFlag,
                        accessibilityName: "Language you\u{2019}ll mostly speak"
                    )
                    .fixedSize()
                }
                DSCard {
                    VStack(alignment: .leading, spacing: 10) {
                        DSOverline(text: "Set me up will")
                        ForEach(summaryLines, id: \.title) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(DS.Colors.success)
                                    .accessibilityHidden(true)
                                (Text(line.title).fontWeight(.semibold).foregroundStyle(DS.Colors.ink)
                                    + Text(" " + line.detail).foregroundStyle(DS.Colors.textSecondary))
                                    .font(DS.Fonts.ui(13.5))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(16)
                }
                HStack(spacing: 18) {
                    Button("Set Me Up") {
                        path = .express
                        startDownloads()
                        step = .permissions
                    }
                    .buttonStyle(.dsPrimary)
                    .keyboardShortcut(.defaultAction)
                    Button("Let me choose each step") {
                        path = .choose
                        step = .model
                    }
                    .buttonStyle(.plain)
                    .font(DS.Fonts.ui(13.5, .medium))
                    .foregroundStyle(DS.Colors.accentDeep)
                }
            }
        }
    }

    private struct SummaryLine { let title: String; let detail: String }

    private var summaryLines: [SummaryLine] {
        var lines: [SummaryLine] = []
        switch speech {
        case .keepCurrent:
            lines.append(SummaryLine(title: "Keep your speech model.", detail: "\(currentSpeechName) is ready."))
        case .model(let model):
            let size = appState.parakeetEngine.checkModelOnDisk(for: model)
                ? "already downloaded." : "\(model.sizeSummary) download."
            lines.append(SummaryLine(
                title: "Speech recognition for \(language.displayName).", detail: "\(model.displayName), \(size)"))
        }
        switch cleanup {
        case .s1Mini:
            let size = appState.s1MiniModelManager.isModelDownloaded ? "already downloaded." : "\(s1MiniSize) download."
            lines.append(SummaryLine(title: "Tidy up your words.", detail: "Cleanup model for English, \(size)"))
        case .appleIntelligence:
            lines.append(SummaryLine(title: "Tidy up your words.", detail: "With Apple Intelligence, no download."))
        case .none:
            lines.append(SummaryLine(
                title: "Paste exactly what you say.",
                detail: "On-device cleanup isn\u{2019}t available for \(language.displayName) on this Mac yet."))
        default:
            lines.append(SummaryLine(title: "Keep your cleanup.", detail: cleanup.displayName + "."))
        }
        if let key = currentKeyChoice {
            let finish = firstBinding?.mode == .handsFreeToggle ? "Tap again" : "Let go"
            lines.append(SummaryLine(
                title: "\(holdVerb) \(key.spokenName) to talk.", detail: "\(finish) and your words appear."))
        } else if let binding = appState.settings.hotkeyBindings.first, binding.hasBinding {
            lines.append(SummaryLine(title: "Keep your dictation key.", detail: binding.displayName + "."))
        }
        return lines
    }

    // MARK: - Model

    private var modelStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            stepTitle("Which speech model?",
                      "This turns your voice into text, right on this Mac. You can change it later in Speech Model.")
            VStack(spacing: 10) {
                if canKeepCurrentSpeech {
                    SetupOptionRow(
                        title: "Keep my current model", badge: nil,
                        note: "\(currentSpeechName) is set up and ready.",
                        trailing: "Ready", isSelected: speech == .keepCurrent
                    ) { speech = .keepCurrent }
                }
                ForEach(Array(modelOptions.enumerated()), id: \.element) { index, model in
                    SetupOptionRow(
                        title: index == 0 ? "Best for \(language.displayName)" : Self.plainTitle(for: model),
                        badge: index == 0 ? "Recommended" : nil,
                        note: Self.plainNote(for: model, language: language),
                        trailing: model.displayName + "\n" + (appState.parakeetEngine.checkModelOnDisk(for: model)
                            ? "Downloaded" : model.sizeSummary),
                        isSelected: speech == .model(model)
                    ) { speech = .model(model) }
                }
            }
            DSHint(text: "Every model is listed on the Speech Model page once you\u{2019}re set up.")
                .padding(.top, 12)
        }
    }

    private var modelOptions: [ParakeetModelChoice] {
        RemySetup.speechModelOptions(for: language, hasNeuralEngine: hasNeuralEngine)
    }

    private static func plainTitle(for model: ParakeetModelChoice) -> String {
        switch model {
        case .englishOnly: return "Most accurate for English"
        case .compactEnglish: return "Smaller and lighter"
        case .parakeetEou320: return "Words appear as you talk"
        case .multilingual: return "Several languages"
        case .senseVoice: return "Mandarin and English"
        case .nemotronMultilingual: return "Words appear as you talk"
        default: return model.displayName
        }
    }

    private static func plainNote(for model: ParakeetModelChoice, language: SupportedLanguage) -> String {
        switch model {
        case .englishOnly: return "The most accurate English model."
        case .compactEnglish: return "Uses less space and memory. A little less accurate."
        case .parakeetEou320: return "A small live-preview model. Trades some accuracy for speed."
        case .multilingual:
            return language == .english
                ? "25 European languages. Detects which one you\u{2019}re speaking."
                : "Also understands 24 other European languages."
        case .senseVoice: return "Mandarin mixed with English. Simplified characters."
        case .nemotronMultilingual: return "Shows words while you speak. Accuracy varies by language."
        default: return model.detail
        }
    }

    // MARK: - Cleanup

    private var cleanupStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            stepTitle("Tidy up my words",
                      "Remy can drop the ums, fix punctuation and match the tone of the app you\u{2019}re writing in.")
            HStack(spacing: 10) {
                exampleCard(label: "What you said",
                            text: "\u{201C}um so I think we should uh move the meeting to thursday at like three\u{201D}",
                            highlighted: false)
                exampleCard(label: "What Remy types",
                            text: "\u{201C}I think we should move the meeting to Thursday at 3.\u{201D}",
                            highlighted: true)
            }
            .padding(.bottom, 16)
            if !cleanupOptions.contains(.s1Mini), !appState.isAppleIntelligenceCleanupAvailable {
                DSFieldMessage(
                    text: "There\u{2019}s no on-device cleanup for \(language.displayName) on this Mac yet. You can connect your own AI model later in Transcript Cleanup.",
                    tone: .warning)
                    .padding(.bottom, 10)
            }
            VStack(spacing: 8) {
                ForEach(cleanupOptions, id: \.self) { mode in
                    SetupOptionRow(
                        title: cleanupTitle(mode),
                        badge: cleanupBadge(mode),
                        note: cleanupNote(mode),
                        trailing: mode == .s1Mini ? "S1-mini by Superwhisper" : nil,
                        isSelected: cleanup == mode
                    ) { cleanup = mode }
                }
            }
        }
    }

    private var cleanupOptions: [TranscriptPostProcessingMode] {
        var options = RemySetup.cleanupOptions(
            language: language, appleIntelligenceAvailable: appState.isAppleIntelligenceCleanupAvailable)
        let current = appState.settings.transcriptPostProcessingMode
        if current != .none, !options.contains(current) { options.insert(current, at: 0) }
        return options
    }

    private func cleanupTitle(_ mode: TranscriptPostProcessingMode) -> String {
        switch mode {
        case .s1Mini: return "Cleanup model for English"
        case .appleIntelligence: return "Apple Intelligence"
        case .none: return "Not now"
        default: return "Keep my current method"
        }
    }

    private func cleanupBadge(_ mode: TranscriptPostProcessingMode) -> String? {
        let recommended = RemySetup.recommendedCleanup(
            language: language, appleIntelligenceAvailable: appState.isAppleIntelligenceCleanupAvailable)
        if mode == recommended, mode != .none { return "Recommended" }
        if mode == .appleIntelligence { return "No download" }
        return nil
    }

    private func cleanupNote(_ mode: TranscriptPostProcessingMode) -> String {
        switch mode {
        case .s1Mini:
            return appState.s1MiniModelManager.isModelDownloaded
                ? "Best results. Runs on this Mac. Already downloaded."
                : "Best results. Runs on this Mac. One-time \(s1MiniSize) download."
        case .appleIntelligence: return "Uses the model built into macOS. Nothing to download."
        case .none: return "Paste exactly what I said. Turn cleanup on any time in Transcript Cleanup."
        default: return cleanup == mode ? "\(mode.displayName), as set up now." : mode.displayName
        }
    }

    private func exampleCard(label: String, text: String, highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            DSOverline(text: label)
            Text(text)
                .font(DS.Fonts.ui(13.5))
                .foregroundStyle(highlighted ? DS.Colors.ink : DS.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(highlighted ? DS.Colors.accentSoft : DS.Colors.bgInset,
                    in: RoundedRectangle(cornerRadius: DS.Radius.control))
    }

    // MARK: - Permissions

    private var permissionsStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            stepTitle("Two quick permissions",
                      "macOS asks you to approve these yourself \u{2014} Remy can\u{2019}t switch them on for you.")
            DSCard {
                permissionRow(
                    systemImage: "mic", title: "Microphone", detail: "So Remy can hear you.",
                    granted: appState.permissions.micGranted,
                    actionTitle: appState.permissions.canPromptForMicrophone ? "Allow Microphone" : "Open System Settings"
                ) {
                    Task { await appState.permissions.resolve(.microphone) }
                }
                DSDivider()
                permissionRow(
                    systemImage: "keyboard", title: "Accessibility",
                    detail: "So Remy can type into the app you\u{2019}re using.",
                    granted: appState.permissions.accessibilityGranted,
                    actionTitle: "Open System Settings"
                ) {
                    if didPromptAccessibility {
                        appState.permissions.openAccessibilitySettings()
                    } else {
                        didPromptAccessibility = true
                        appState.permissions.promptForAccessibility()
                    }
                }
                if didPromptAccessibility, !appState.permissions.accessibilityGranted {
                    DSHint(
                        text: "In Privacy & Security \u{203A} Accessibility, switch on Remy. You may need your password. Remy notices as soon as it\u{2019}s on.",
                        icon: "hand.point.up.left")
                        .padding(.horizontal, DS.Spacing.rowHorizontal)
                        .padding(.bottom, 14)
                }
            }
        }
    }

    private func permissionRow(
        systemImage: String, title: String, detail: String, granted: Bool,
        actionTitle: String, action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(DS.Colors.accentDeep)
                .frame(width: 36, height: 36)
                .background(DS.Colors.accentSoft, in: RoundedRectangle(cornerRadius: DS.Radius.small))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(DS.Fonts.ui(14, .semibold)).foregroundStyle(DS.Colors.ink)
                Text(detail).font(DS.Fonts.ui(12.5)).foregroundStyle(DS.Colors.textSecondary)
            }
            Spacer(minLength: 12)
            if granted {
                DSStatusPill(text: "Allowed")
            } else {
                Button(actionTitle, action: action)
                    .buttonStyle(.dsPrimary)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, DS.Spacing.rowHorizontal)
        .accessibilityElement(children: .contain)
    }

    // MARK: - Key

    private var keyStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            stepTitle("Your dictation key", keyIntro)
            DSCard {
                VStack(spacing: 14) {
                    DSKeycapGroup(displayName: firstBinding?.displayName ?? "")
                        .scaleEffect(1.4)
                        .padding(.vertical, 10)
                    Text(keyPracticeMessage)
                        .font(DS.Fonts.ui(14, .semibold))
                        .foregroundStyle(keyWasPressed ? DS.Colors.successText : DS.Colors.ink)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
            }
            .padding(.bottom, 18)
            DSOverline(text: "Use a different key")
                .padding(.bottom, 10)
            VStack(spacing: 8) {
                if currentKeyChoice == nil, let binding = firstBinding, binding.hasBinding {
                    SetupOptionRow(title: "Keep \(binding.displayName)", badge: nil,
                                   note: "Your current dictation key.", trailing: nil, isSelected: true) {}
                }
                ForEach(RemySetup.KeyChoice.allCases) { choice in
                    SetupOptionRow(
                        title: choice.title, badge: choice == .rightOption ? "Recommended" : nil,
                        note: choice.note, trailing: nil, isSelected: currentKeyChoice == choice
                    ) {
                        appState.applySetupHotkey(choice, mode: firstBinding?.mode ?? .holdToRecord)
                        keyPressBaseline = appState.setupAssistantKeyPresses
                    }
                }
            }
            HStack(spacing: 12) {
                Text("How it works")
                    .font(DS.Fonts.ui(13, .medium))
                    .foregroundStyle(DS.Colors.textSecondary)
                Picker("How it works", selection: Binding(
                    get: { firstBinding?.mode ?? .holdToRecord },
                    set: { appState.setSetupHotkeyMode($0) }
                )) {
                    Text("Hold while talking").tag(HotkeyMode.holdToRecord)
                    Text("Tap to start, tap to stop").tag(HotkeyMode.handsFreeToggle)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            .padding(.top, 14)
        }
    }

    private var firstBinding: HotkeyBinding? { appState.settings.hotkeyBindings.first }
    private var currentKeyChoice: RemySetup.KeyChoice? { RemySetup.KeyChoice.matching(firstBinding) }
    private var holdVerb: String { firstBinding?.mode == .handsFreeToggle ? "Tap" : "Hold" }
    private var keyName: String { currentKeyChoice?.spokenName ?? firstBinding?.displayName ?? "your key" }
    private var keyWasPressed: Bool { appState.setupAssistantKeyPresses > keyPressBaseline }

    private var keyIntro: String {
        firstBinding?.mode == .handsFreeToggle
            ? "Tap \(keyName) to start talking, and tap it again when you\u{2019}re done."
            : "Hold \(keyName) while you talk. Let go, and your words appear wherever you\u{2019}re typing."
    }

    private var keyPracticeMessage: String {
        if !appState.permissions.accessibilityGranted {
            return "Remy needs Accessibility before it can hear your key."
        }
        return keyWasPressed
            ? "\u{2713} Got it \u{2014} that\u{2019}s your key."
            : "Try it now: press \(keyName)."
    }

    // MARK: - Try it

    private var tryStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            stepTitle("Give it a try",
                      "Click in the box, \(holdVerb.lowercased()) \(keyName) and say: \u{201C}Um, so this is my first dictation with Remy.\u{201D}")
            TextEditor(text: $tryText)
                .font(DS.Fonts.ui(15))
                .scrollContentBackground(.hidden)
                .padding(10)
                .frame(minHeight: 110, maxHeight: 150)
                .background(DS.Colors.bgCard, in: RoundedRectangle(cornerRadius: DS.Radius.control))
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.control)
                    .strokeBorder(triedDictation ? DS.Colors.accentDeep : DS.Colors.border, lineWidth: triedDictation ? 2 : 1))
                .accessibilityLabel("Practice text")
            Group {
                if triedDictation {
                    Text(cleanup == .none ? "\u{2713} It works." : "\u{2713} It works \u{2014} and Remy tidied it up.")
                        .foregroundStyle(DS.Colors.successText)
                } else if !appState.activeEngine.isReady {
                    Text("You can try as soon as the speech model is ready. It\u{2019}s downloading below.")
                        .foregroundStyle(DS.Colors.textSecondary)
                } else {
                    Text("Your words will appear in the box.")
                        .foregroundStyle(DS.Colors.textSecondary)
                }
            }
            .font(DS.Fonts.ui(13.5, .semibold))
            .padding(.top, 12)
        }
    }

    // MARK: - Done

    private var doneStep: some View {
        VStack(spacing: 12) {
            Image("RemyWaiter")
                .resizable()
                .scaledToFit()
                .frame(width: 100)
                .accessibilityHidden(true)
            Text("You\u{2019}re all set")
                .font(DS.Fonts.display(28, .bold))
                .foregroundStyle(DS.Colors.ink)
            Text("Remy waits in your menu bar. \(holdVerb) \(keyName) in any app to start talking.")
                .font(DS.Fonts.ui(14.5))
                .foregroundStyle(DS.Colors.textSecondary)
                .multilineTextAlignment(.center)
            HStack(alignment: .top, spacing: 10) {
                tip(title: "\(holdVerb) \(keyName)", detail: "to dictate in any app.")
                tip(title: "Press Esc", detail: "to cancel a dictation you don\u{2019}t want.")
                tip(title: "Change anything later", detail: "Every setting is in Remy\u{2019}s settings window.")
            }
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
    }

    private func tip(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(DS.Fonts.ui(13.5, .semibold)).foregroundStyle(DS.Colors.ink)
            Text(detail).font(DS.Fonts.ui(12.5)).foregroundStyle(DS.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(DS.Colors.bgCard, in: RoundedRectangle(cornerRadius: DS.Radius.control))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.control).strokeBorder(DS.Colors.borderSoft, lineWidth: 1))
    }

    // MARK: - Shared pieces

    private func stepTitle(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(DS.Fonts.display(26, .bold))
                .foregroundStyle(DS.Colors.ink)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(DS.Fonts.ui(14))
                .foregroundStyle(DS.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 20)
    }

    private var s1MiniSize: String {
        ByteCountFormatter.string(fromByteCount: S1MiniModelSpec.byteCount, countStyle: .file)
    }

    private var currentSpeechName: String {
        appState.settings.engineChoice == .appleSpeech
            ? "Apple Speech" : appState.settings.parakeetModelChoice.displayName
    }

    /// Keeping the current speech setup is offered when it already works for
    /// the chosen language, so a rerun never forces a new download.
    private var canKeepCurrentSpeech: Bool {
        appState.activeEngine.isReady && language == startingLanguage
    }

    private var staysOnThisMac: Bool {
        [.none, .s1Mini, .appleIntelligence, .fluidAudioVocabulary].contains(cleanup)
    }

    // MARK: - Navigation

    private var canGoBack: Bool {
        guard let index = steps.firstIndex(of: step), index > 0, step != .done else { return false }
        // Choices before the downloads started are locked once they run.
        let previous = steps[index - 1]
        return !(downloadsStarted && [.welcome, .model, .cleanup].contains(previous))
    }

    private var canContinue: Bool {
        switch step {
        case .permissions: return appState.permissions.micGranted && appState.permissions.accessibilityGranted
        default: return true
        }
    }

    private var continueTitle: String {
        switch step {
        case .cleanup: return downloadsStarted ? "Continue" : "Download and Continue"
        case .tryIt: return triedDictation ? "Finish" : "Skip for Now"
        default: return "Continue"
        }
    }

    private func goForward() {
        if step == .cleanup { startDownloads() }
        guard let index = steps.firstIndex(of: step), index + 1 < steps.count else { return }
        step = steps[index + 1]
    }

    private func goBack() {
        guard let index = steps.firstIndex(of: step), index > 0 else { return }
        step = steps[index - 1]
    }

    // MARK: - Choices and downloads

    private func loadInitialChoices() {
        guard !didLoad else { return }
        didLoad = true
        let settings = appState.settings
        language = settings.selectedLanguage
        startingLanguage = language
        downloadsStarted = appState.isSetupDownloadRunning
        resetChoices()
        updateHotkeyPhase()
    }

    private func changeLanguage(_ newLanguage: SupportedLanguage) {
        guard newLanguage != language else { return }
        language = newLanguage
        resetChoices()
    }

    /// Recommended choices for the language, keeping what already works.
    private func resetChoices() {
        let settings = appState.settings
        speech = canKeepCurrentSpeech
            ? .keepCurrent : .model(RemySetup.recommendedModel(for: language, hasNeuralEngine: hasNeuralEngine))
        let current = settings.transcriptPostProcessingMode
        let recommended = RemySetup.recommendedCleanup(
            language: language, appleIntelligenceAvailable: appState.isAppleIntelligenceCleanupAvailable)
        let keepsCurrent = current != .none && (current != .s1Mini || language == .english)
        cleanup = keepsCurrent ? current : recommended
    }

    private func startDownloads() {
        downloadsStarted = true
        let model: ParakeetModelChoice?
        if case .model(let choice) = speech { model = choice } else { model = nil }
        appState.startSetupDownloads(language: language, speechModel: model, cleanup: cleanup)
    }

    private struct DownloadStatus { let text: String; let progress: Double?; let isDone: Bool }

    private var downloadStatus: DownloadStatus? {
        guard downloadsStarted else { return nil }
        let engine = appState.parakeetEngine
        let s1Mini = appState.s1MiniModelManager
        if engine.isDownloading {
            let percent = Int(engine.downloadProgress * 100)
            return DownloadStatus(
                text: "Downloading \(appState.settings.parakeetModelChoice.displayName) \u{00B7} \(percent)%",
                progress: engine.downloadProgress, isDone: false)
        }
        if appState.isPreparingEngine {
            return DownloadStatus(text: "Preparing the speech model\u{2026}", progress: nil, isDone: false)
        }
        if s1Mini.isDownloading {
            let percent = Int(s1Mini.downloadProgress * 100)
            return DownloadStatus(
                text: "Downloading the cleanup model \u{00B7} \(percent)%", progress: s1Mini.downloadProgress, isDone: false)
        }
        if s1Mini.isVerifying {
            return DownloadStatus(text: "Checking the cleanup model\u{2026}", progress: nil, isDone: false)
        }
        if appState.isSetupDownloadRunning {
            return DownloadStatus(text: "Getting things ready\u{2026}", progress: nil, isDone: false)
        }
        if appState.activeEngine.isReady {
            return DownloadStatus(text: "\u{2713} Everything\u{2019}s downloaded and ready.", progress: nil, isDone: true)
        }
        return nil
    }

    // MARK: - Shortcut presses

    private func updateHotkeyPhase() {
        switch step {
        case .key:
            appState.setupAssistantHotkeyPhase = .practice
        case .tryIt:
            appState.setupAssistantHotkeyPhase = appState.activeEngine.isReady ? .dictate : .ignore
        default:
            appState.setupAssistantHotkeyPhase = .ignore
        }
        if step == .key { keyPressBaseline = appState.setupAssistantKeyPresses }
    }

    /// Remy never pastes into its own window, so the try-it dictation
    /// arrives here and is added to the practice box.
    private func showTryResult(_ transcript: String?) {
        guard step == .tryIt, let transcript, !transcript.isEmpty else { return }
        triedDictation = true
        let existing = tryText.trimmingCharacters(in: .whitespacesAndNewlines)
        tryText = existing.isEmpty ? transcript : existing + " " + transcript
    }
}

/// One selectable choice in the setup assistant.
private struct SetupOptionRow: View {
    let title: String
    let badge: String?
    let note: String
    let trailing: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .strokeBorder(isSelected ? DS.Colors.accentDeep : DS.Colors.toggleOff,
                                  lineWidth: isSelected ? 5 : 2)
                    .frame(width: 18, height: 18)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(DS.Fonts.ui(14, .semibold))
                            .foregroundStyle(DS.Colors.ink)
                        if let badge {
                            Text(badge.uppercased())
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .tracking(0.8)
                                .foregroundStyle(DS.Colors.onAccent)
                                .padding(.vertical, 2)
                                .padding(.horizontal, 6)
                                .background(DS.Colors.accentDeep, in: RoundedRectangle(cornerRadius: 5))
                        }
                    }
                    Text(note)
                        .font(DS.Fonts.ui(12.5))
                        .foregroundStyle(DS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                if let trailing {
                    Text(trailing)
                        .font(DS.Fonts.ui(12))
                        .foregroundStyle(DS.Colors.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? DS.Colors.accentSoft : DS.Colors.bgCard,
                        in: RoundedRectangle(cornerRadius: DS.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.control)
                .strokeBorder(isSelected ? DS.Colors.accentDeep : DS.Colors.border, lineWidth: isSelected ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.control))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
