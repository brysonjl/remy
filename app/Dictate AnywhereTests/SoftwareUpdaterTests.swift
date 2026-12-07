import XCTest
@testable import Dictate_Anywhere

final class SoftwareUpdaterTests: XCTestCase {
    func testTrustRequiresFeedAndKey() {
        XCTAssertFalse(SoftwareUpdater.trustConfigured(info: [:]))
        XCTAssertFalse(SoftwareUpdater.trustConfigured(info: ["SUPublicEDKey": "key"]))
        XCTAssertFalse(SoftwareUpdater.trustConfigured(info: ["SUFeedURL": "https://example.com/appcast.xml"]))
        XCTAssertFalse(SoftwareUpdater.trustConfigured(info: ["SUFeedURL": "", "SUPublicEDKey": "key"]))
        XCTAssertFalse(SoftwareUpdater.trustConfigured(info: ["SUFeedURL": "https://example.com/appcast.xml", "SUPublicEDKey": "  "]))
        XCTAssertFalse(SoftwareUpdater.trustConfigured(info: ["SUFeedURL": 1, "SUPublicEDKey": "key"]))
        XCTAssertTrue(SoftwareUpdater.trustConfigured(info: ["SUFeedURL": "https://example.com/appcast.xml", "SUPublicEDKey": "key"]))
    }

    func testMayCheckMatrix() {
        XCTAssertTrue(SoftwareUpdater.mayCheck(userInitiated: true, dictationIdle: true))
        XCTAssertTrue(SoftwareUpdater.mayCheck(userInitiated: true, dictationIdle: false))
        XCTAssertTrue(SoftwareUpdater.mayCheck(userInitiated: false, dictationIdle: true))
        XCTAssertFalse(SoftwareUpdater.mayCheck(userInitiated: false, dictationIdle: false))
    }

    @MainActor
    func testDisabledInTestHost() {
        XCTAssertFalse(SoftwareUpdater.isEnabled)
        XCTAssertFalse(SoftwareUpdater.shared.canCheckForUpdates)
        SoftwareUpdater.shared.start { true }
        XCTAssertFalse(SoftwareUpdater.shared.canCheckForUpdates)
        XCTAssertNil(SoftwareUpdater.shared.availableUpdateVersion)
    }
}
