import XCTest
@testable import Dictate_Anywhere

final class PermissionsTests: XCTestCase {
    @MainActor
    func testRefreshUpdatesMicrophonePermissionAfterReturningFromSettings() async {
        let status = MutablePermissionStatus(microphoneGranted: false)
        let permissions = Permissions(statusProvider: {
            (mic: status.microphoneGranted, accessibility: false)
        })

        await permissions.refresh()
        XCTAssertFalse(permissions.micGranted)

        // Simulate enabling Microphone in System Settings before returning to
        // the app, which triggers its active-state permission refresh.
        status.microphoneGranted = true
        await permissions.refresh()

        XCTAssertTrue(permissions.micGranted)
    }

    @MainActor
    func testStartupAndUseChecksSharePermissionStateWithoutPrompting() async {
        let status = MutablePermissionStatus(microphoneGranted: true)
        status.accessibilityGranted = true
        let permissions = Permissions(statusProvider: { status.coreStatus })

        await permissions.refresh()
        XCTAssertTrue(permissions.micGranted)
        XCTAssertTrue(permissions.accessibilityGranted)

        status.microphoneGranted = false
        status.accessibilityGranted = false
        await permissions.refreshForDictation()
        XCTAssertFalse(permissions.micGranted)
        XCTAssertFalse(permissions.accessibilityGranted)
    }
}

private final class MutablePermissionStatus: @unchecked Sendable {
    private let lock = NSLock()
    private var microphoneValue: Bool
    private var accessibilityValue = false

    init(microphoneGranted: Bool) {
        microphoneValue = microphoneGranted
    }

    var microphoneGranted: Bool {
        get { lock.withLock { microphoneValue } }
        set { lock.withLock { microphoneValue = newValue } }
    }

    var accessibilityGranted: Bool {
        get { lock.withLock { accessibilityValue } }
        set { lock.withLock { accessibilityValue = newValue } }
    }

    var coreStatus: (mic: Bool, accessibility: Bool) {
        lock.withLock { (microphoneValue, accessibilityValue) }
    }
}
