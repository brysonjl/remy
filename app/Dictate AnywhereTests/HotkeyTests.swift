import XCTest
@testable import Dictate_Anywhere

final class HotkeyTests: XCTestCase {

    // MARK: - Display name formatting

    func testDisplayNameModifierOnlyCombo() {
        let name = Settings.displayName(keyCode: nil, modifiers: [.control, .option, .command])
        XCTAssertEqual(name, "\u{2303}\u{2325}\u{2318}")
    }

    func testDisplayNameSideAwareModifiers() {
        let leftCommand = Settings.displayName(keyCode: nil, modifiers: [.command, .leftCommand])
        XCTAssertEqual(leftCommand, "L\u{2318}")

        let rightCommand = Settings.displayName(keyCode: nil, modifiers: [.command, .rightCommand])
        XCTAssertEqual(rightCommand, "R\u{2318}")
    }

    func testDisplayNameIncludesFunction() {
        let name = Settings.displayName(keyCode: nil, modifiers: [.function])
        XCTAssertEqual(name, "fn")
    }

    func testDisplayNameWithKeyIsNonEmpty() {
        let name = Settings.displayName(keyCode: 49, modifiers: [.command])
        XCTAssertTrue(name.hasPrefix("\u{2318}"))
        XCTAssertGreaterThan(name.count, 1)
    }

    // MARK: - Modifier normalization

    func testNormalizedModifiersInsertsGenericForSided() {
        let normalized = Settings.normalizedHotkeyModifiers([.leftCommand])
        XCTAssertTrue(normalized.contains(.command))
        XCTAssertTrue(normalized.contains(.leftCommand))
    }

    func testNormalizedModifiersKeepsGeneric() {
        let normalized = Settings.normalizedHotkeyModifiers([.shift])
        XCTAssertTrue(normalized.contains(.shift))
    }

    func testHotkeyModifiersFromCGFlags() {
        let flags: CGEventFlags = [.maskCommand, .maskShift]
        let modifiers = Settings.hotkeyModifiers(from: flags)
        XCTAssertTrue(modifiers.contains(.command))
        XCTAssertTrue(modifiers.contains(.shift))
        XCTAssertFalse(modifiers.contains(.control))
    }

    // MARK: - Keycap tokenizer

    func testTokenizerEmpty() {
        XCTAssertEqual(HotkeyKeycapTokenizer.tokens(from: ""), [])
    }

    func testTokenizerPlainModifiers() {
        XCTAssertEqual(
            HotkeyKeycapTokenizer.tokens(from: "\u{2303}\u{2325}\u{2318}"),
            ["\u{2303}", "\u{2325}", "\u{2318}"]
        )
    }

    func testTokenizerSidedModifiers() {
        XCTAssertEqual(
            HotkeyKeycapTokenizer.tokens(from: "L\u{2303}L\u{2325}L\u{2318}"),
            ["L \u{2303}", "L \u{2325}", "L \u{2318}"]
        )
    }

    func testTokenizerFunctionKey() {
        XCTAssertEqual(HotkeyKeycapTokenizer.tokens(from: "fn"), ["fn"])
        XCTAssertEqual(HotkeyKeycapTokenizer.tokens(from: "fn\u{2318}"), ["fn", "\u{2318}"])
    }

    func testTokenizerModifierPlusKey() {
        XCTAssertEqual(
            HotkeyKeycapTokenizer.tokens(from: "\u{2318}A"),
            ["\u{2318}", "A"]
        )
        XCTAssertEqual(
            HotkeyKeycapTokenizer.tokens(from: "R\u{2318}Space"),
            ["R \u{2318}", "Space"]
        )
    }

    func testTokenizerKeyOnly() {
        XCTAssertEqual(HotkeyKeycapTokenizer.tokens(from: "F5"), ["F5"])
        XCTAssertEqual(Settings.displayName(keyCode: 53, modifiers: []), "Esc")
        XCTAssertEqual(HotkeyKeycapTokenizer.tokens(from: "⌘⎋"), ["⌘", "Esc"])
    }

    // MARK: - HotkeyBinding

    func testDefaultBindingIsHoldToRecordModifierOnly() {
        let binding = HotkeyBinding.defaultBinding
        XCTAssertNil(binding.keyCode)
        XCTAssertTrue(binding.hasBinding)
        XCTAssertTrue(binding.modifiers.contains(.control))
        XCTAssertTrue(binding.modifiers.contains(.option))
        XCTAssertTrue(binding.modifiers.contains(.command))
    }

    func testHasBindingFalseWhenEmpty() {
        let binding = HotkeyBinding(
            id: UUID(),
            keyCode: nil,
            modifiersRawValue: 0,
            displayName: "",
            mode: .holdToRecord
        )
        XCTAssertFalse(binding.hasBinding)
    }

    // MARK: - Conflict detection

    func testInternalConflictDetectsDuplicates() {
        let modifiers = HotkeyModifiers([.control, .option, .command]).rawValue
        let a = HotkeyBinding(id: UUID(), keyCode: nil, modifiersRawValue: modifiers, displayName: "x", mode: .holdToRecord)
        let b = HotkeyBinding(id: UUID(), keyCode: nil, modifiersRawValue: modifiers, displayName: "x", mode: .handsFreeToggle)
        XCTAssertNotNil(ConflictDetector.internalConflict(for: a, in: [a, b]))
    }

    func testInternalConflictNilWhenUnique() {
        let a = HotkeyBinding(
            id: UUID(), keyCode: nil,
            modifiersRawValue: HotkeyModifiers([.control, .option]).rawValue,
            displayName: "a", mode: .holdToRecord
        )
        let b = HotkeyBinding(
            id: UUID(), keyCode: nil,
            modifiersRawValue: HotkeyModifiers([.command, .shift]).rawValue,
            displayName: "b", mode: .holdToRecord
        )
        XCTAssertNil(ConflictDetector.internalConflict(for: a, in: [a, b]))
    }

    func testInternalConflictNilForUnboundBinding() {
        let unbound = HotkeyBinding(id: UUID(), keyCode: nil, modifiersRawValue: 0, displayName: "", mode: .holdToRecord)
        XCTAssertNil(ConflictDetector.internalConflict(for: unbound, in: [unbound]))
    }

    func testSystemConflictForCommandQ() {
        // ⌘Q (keyCode 12) is a well-known system shortcut.
        let binding = HotkeyBinding(
            id: UUID(), keyCode: 12,
            modifiersRawValue: HotkeyModifiers([.command]).rawValue,
            displayName: "\u{2318}Q", mode: .holdToRecord
        )
        // Whether flagged or not must not crash; if flagged, message must be non-empty.
        if let message = ConflictDetector.systemConflict(for: binding) {
            XCTAssertFalse(message.isEmpty)
        }
    }

    // MARK: - HotkeyMode

    func testHotkeyModeDisplayNames() {
        XCTAssertEqual(HotkeyMode.holdToRecord.displayName, "Hold to Record")
        XCTAssertEqual(HotkeyMode.handsFreeToggle.displayName, "Tap to Toggle")
        XCTAssertEqual(HotkeyMode.allCases.count, 2)
    }
}

@MainActor
final class MacroHotkeyTests: XCTestCase {
    private func toggle(_ modifiers: HotkeyModifiers) -> HotkeyBinding {
        HotkeyBinding(id: UUID(), keyCode: 46, modifiersRawValue: modifiers.rawValue,
                      displayName: Settings.displayName(keyCode: 46, modifiers: modifiers),
                      mode: .handsFreeToggle)
    }

    private func send(_ type: CGEventType, key: CGKeyCode = 46, flags: CGEventFlags,
                      to service: HotkeyService, repeatKey: Bool = false) -> Bool {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: type == .keyDown)!
        event.flags = flags
        event.setIntegerValueField(.keyboardEventAutorepeat, value: repeatKey ? 1 : 0)
        return service.handleEvent(type: type, event: event)
    }

    func testMacroWithoutSideFlagsTogglesOncePerPress() async {
        let service = HotkeyService()
        let binding = toggle([.leftCommand, .leftControl])
        service.configureBindings(recording: [binding], cancellation: .defaultCancelBinding, requiresHold: false)
        var presses: [UUID] = []
        service.onKeyDown = { presses.append($0.id) }

        let chord: CGEventFlags = [.maskCommand, .maskControl]
        for releaseModifiersFirst in [false, true] {
            XCTAssertFalse(send(.flagsChanged, key: 55, flags: .maskCommand, to: service))
            XCTAssertFalse(send(.flagsChanged, key: 59, flags: chord, to: service))
            XCTAssertTrue(send(.keyDown, flags: chord, to: service))
            XCTAssertTrue(send(.keyDown, flags: chord, to: service, repeatKey: true))
            if !releaseModifiersFirst {
                XCTAssertTrue(send(.keyUp, flags: chord, to: service))
            }
            XCTAssertFalse(send(.flagsChanged, key: 59, flags: .maskCommand, to: service))
            XCTAssertFalse(send(.flagsChanged, key: 55, flags: [], to: service))
            if releaseModifiersFirst {
                XCTAssertTrue(send(.keyUp, flags: [], to: service))
            }
        }
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
        XCTAssertEqual(presses, [binding.id, binding.id])
    }

    func testMacroCannotOverrideReportedSideOrOmitAModifier() {
        let service = HotkeyService()
        service.configureBindings(recording: [toggle([.leftCommand, .leftControl])],
                                  cancellation: .defaultCancelBinding, requiresHold: false)
        XCTAssertFalse(send(.keyDown, flags: .maskCommand, to: service))
        XCTAssertFalse(send(.keyDown, flags: [.maskCommand, .maskControl, .maskShift], to: service))
        let wrongSide = HotkeyModifiers([.rightCommand, .control])
        XCTAssertFalse(send(.keyDown, flags: CGEventFlags(rawValue: wrongSide.rawValue), to: service))
        let partial = HotkeyModifiers([.leftCommand, .control])
        XCTAssertTrue(send(.keyDown, flags: CGEventFlags(rawValue: partial.rawValue), to: service))
    }

    func testOneGenericFlagCannotSatisfyBothSides() {
        let service = HotkeyService()
        service.configureBindings(recording: [toggle([.leftCommand, .rightCommand])],
                                  cancellation: .defaultCancelBinding, requiresHold: false)
        XCTAssertFalse(send(.keyDown, flags: .maskCommand, to: service))
    }

    func testExistingGenericMatchTakesPrecedence() async {
        let service = HotkeyService()
        let generic = toggle([.command])
        service.configureBindings(recording: [toggle([.leftCommand]), generic],
                                  cancellation: .defaultCancelBinding, requiresHold: false)
        var presses: [UUID] = []
        service.onKeyDown = { presses.append($0.id) }
        XCTAssertTrue(send(.keyDown, flags: .maskCommand, to: service))
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
        XCTAssertEqual(presses, [generic.id])
    }

    func testMacroCannotChooseBetweenLeftAndRightShortcuts() {
        let service = HotkeyService()
        service.configureBindings(recording: [toggle([.leftCommand])],
                                  cancellation: .defaultCancelBinding, requiresHold: false,
                                  transforms: [toggle([.rightCommand])])
        XCTAssertFalse(send(.keyDown, flags: .maskCommand, to: service))
        let left = CGEventFlags(rawValue: HotkeyModifiers.leftCommand.rawValue)
        XCTAssertTrue(send(.keyDown, flags: left, to: service))
    }

    func testKeyedShortcutRejectsExtraModifiers() {
        let service = HotkeyService()
        let leftCmdSpace = HotkeyBinding(
            id: UUID(), keyCode: 49,
            modifiersRawValue: HotkeyModifiers([.command, .leftCommand]).rawValue,
            displayName: "L⌘Space", mode: .handsFreeToggle
        )
        service.configureBindings(recording: [leftCmdSpace],
                                  cancellation: .defaultCancelBinding, requiresHold: false)

        let extraControl = HotkeyModifiers([.command, .leftCommand, .control, .leftControl])
        XCTAssertFalse(send(.keyDown, key: 49, flags: CGEventFlags(rawValue: extraControl.rawValue), to: service))

        let extraShift = HotkeyModifiers([.command, .leftCommand, .shift, .leftShift])
        XCTAssertFalse(send(.keyDown, key: 49, flags: CGEventFlags(rawValue: extraShift.rawValue), to: service))

        let extraOption = HotkeyModifiers([.command, .leftCommand, .option, .leftOption])
        XCTAssertFalse(send(.keyDown, key: 49, flags: CGEventFlags(rawValue: extraOption.rawValue), to: service))

        let extraFn = HotkeyModifiers([.command, .leftCommand, .function])
        XCTAssertFalse(send(.keyDown, key: 49, flags: CGEventFlags(rawValue: extraFn.rawValue), to: service))

        let bothCommands = HotkeyModifiers([.command, .leftCommand, .rightCommand])
        XCTAssertFalse(send(.keyDown, key: 49, flags: CGEventFlags(rawValue: bothCommands.rawValue), to: service))

        let exact = HotkeyModifiers([.command, .leftCommand])
        XCTAssertTrue(send(.keyDown, key: 49, flags: CGEventFlags(rawValue: exact.rawValue), to: service))
        // Key up still releases an active binding even if an extra modifier is held on release.
        XCTAssertTrue(send(.keyUp, key: 49, flags: CGEventFlags(rawValue: extraControl.rawValue), to: service))
    }

    func testBareKeyShortcutRejectsAddedModifiers() {
        let service = HotkeyService()
        let bareF5 = HotkeyBinding(
            id: UUID(), keyCode: 96,
            modifiersRawValue: 0,
            displayName: "F5", mode: .handsFreeToggle
        )
        service.configureBindings(recording: [bareF5],
                                  cancellation: .defaultCancelBinding, requiresHold: false)

        let withCommand = HotkeyModifiers([.command, .leftCommand])
        XCTAssertFalse(send(.keyDown, key: 96, flags: CGEventFlags(rawValue: withCommand.rawValue), to: service))
        XCTAssertTrue(send(.keyDown, key: 96, flags: [], to: service))
        XCTAssertTrue(send(.keyUp, key: 96, flags: [], to: service))
    }
}
