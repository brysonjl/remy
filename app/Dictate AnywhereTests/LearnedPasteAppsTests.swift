import XCTest
@testable import Dictate_Anywhere

final class LearnedPasteAppsTests: XCTestCase {
    private let app = "com.example.editor"
    private let start = Date(timeIntervalSinceReferenceDate: 1_000)

    private func pending(_ result: TextInsertionResult = .copiedOnly, pasteClaimed: Bool = false,
                         learnableTarget: Bool = true, bundle: String? = "com.example.editor",
                         treatedAsTerminal: Bool = false, declined: [String] = []) -> LearnedPasteApps.PendingOffer? {
        LearnedPasteApps.pendingOffer(result: result, pasteClaimed: pasteClaimed, learnableTarget: learnableTarget,
            bundleIdentifier: bundle, treatedAsTerminal: treatedAsTerminal, declined: declined, at: start)
    }

    func testOnlyGenuineCopiedOnlyResultArmsAnOffer() {
        XCTAssertEqual(pending(), .init(bundleIdentifier: app, copiedAt: start))
        XCTAssertNil(pending(pasteClaimed: true), "uncertain: a claimed paste may already have landed")
        XCTAssertNil(pending(.success))
        XCTAssertNil(pending(.failed))
        XCTAssertNil(pending(learnableTarget: false), "refusals the allow list can't fix")
        XCTAssertNil(pending(bundle: nil))
    }

    func testAllowedTerminalAndDeclinedAppsAreNeverOffered() {
        XCTAssertNil(pending(treatedAsTerminal: true))
        XCTAssertNil(pending(declined: [app]))
        XCTAssertNotNil(pending(declined: ["com.example.other"]))
    }

    func testOfferRequiresSameAppWithinWindow() throws {
        let offer = try XCTUnwrap(pending())
        XCTAssertTrue(LearnedPasteApps.offers(offer, pastedInto: app, at: start.addingTimeInterval(3)))
        XCTAssertTrue(LearnedPasteApps.offers(offer, pastedInto: app, at: start.addingTimeInterval(LearnedPasteApps.offerWindow)))
        XCTAssertFalse(LearnedPasteApps.offers(offer, pastedInto: app, at: start.addingTimeInterval(LearnedPasteApps.offerWindow + 0.1)))
        XCTAssertFalse(LearnedPasteApps.offers(offer, pastedInto: app, at: start.addingTimeInterval(-1)))
        XCTAssertFalse(LearnedPasteApps.offers(offer, pastedInto: "com.example.other", at: start.addingTimeInterval(3)))
        XCTAssertFalse(LearnedPasteApps.offers(offer, pastedInto: nil, at: start.addingTimeInterval(3)))
    }

    func testAllowedBundleMakesCaptureUseTerminalPolicy() throws {
        let suite = "LearnedPasteAppsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        // A terminal-like text area: neither AXEditable nor value-settable.
        let facts = RemyInsertionTarget.Editability(role: "AXTextArea")

        XCTAssertFalse(RemyInsertionTarget.treatsAsTerminal(app, defaults: defaults))
        XCTAssertFalse(RemyInsertionTarget.supports(facts, terminal: RemyInsertionTarget.treatsAsTerminal(app, defaults: defaults)))
        XCTAssertTrue(RemyInsertionTarget.treatsAsTerminal("com.apple.Terminal", defaults: defaults))
        XCTAssertTrue(RemyInsertionTarget.refusedLearnable.learnable)
        XCTAssertFalse(RemyInsertionTarget.unavailable.learnable)
        XCTAssertFalse(RemyInsertionTarget.refusedLearnable.permitsPaste(processIdentifier: 1, payload: "x"))

        defaults.set([app], forKey: LearnedPasteApps.allowedKey)
        let terminal = RemyInsertionTarget.treatsAsTerminal(app, defaults: defaults)
        XCTAssertTrue(terminal)
        XCTAssertTrue(RemyInsertionTarget.supports(facts, terminal: terminal))
        XCTAssertFalse(RemyInsertionTarget.treatsAsTerminal("com.example.other", defaults: defaults))
        XCTAssertFalse(RemyInsertionTarget.treatsAsTerminal(nil, defaults: defaults))

        // Unsafe fields and non-text roles are still rejected, and multi-line
        // text is never auto-pasted.
        XCTAssertFalse(RemyInsertionTarget.supports(.init(role: "AXTextArea", readOnly: true), terminal: terminal))
        XCTAssertFalse(RemyInsertionTarget.supports(.init(role: "AXTextField", subrole: "AXSecureTextField"), terminal: terminal))
        XCTAssertFalse(RemyInsertionTarget.supports(.init(role: "AXWebArea"), terminal: terminal))
        let target = RemyInsertionTarget(terminal: terminal, check: { _ in true })
        XCTAssertFalse(target.permitsPaste(processIdentifier: 1, payload: "two\nlines"))
        XCTAssertTrue(target.permitsPaste(processIdentifier: 1, payload: "one line"))
    }

    @MainActor
    func testDecisionsPersistWithoutDuplicates() {
        let settings = Settings.shared
        let savedAllowed = settings.learnedPasteApps
        let savedDeclined = settings.declinedLearnedPasteApps
        defer {
            settings.learnedPasteApps = savedAllowed
            settings.declinedLearnedPasteApps = savedDeclined
        }
        settings.learnedPasteApps = []
        settings.declinedLearnedPasteApps = []

        settings.recordLearnedPasteDecision(app, allow: true)
        settings.recordLearnedPasteDecision(app, allow: true)
        settings.recordLearnedPasteDecision("com.example.other", allow: false)
        settings.recordLearnedPasteDecision("com.example.other", allow: false)

        XCTAssertEqual(settings.learnedPasteApps, [app])
        XCTAssertEqual(settings.declinedLearnedPasteApps, ["com.example.other"])
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: LearnedPasteApps.allowedKey), [app])
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: LearnedPasteApps.declinedKey), ["com.example.other"])
        XCTAssertTrue(LearnedPasteApps.allows(app))
        XCTAssertFalse(LearnedPasteApps.allows("com.example.other"))

        settings.learnedPasteApps.removeAll { $0 == app }
        XCTAssertFalse(LearnedPasteApps.allows(app))
    }
}
