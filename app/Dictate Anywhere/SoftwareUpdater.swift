//
//  SoftwareUpdater.swift
//  Dictate Anywhere
//
//  Opt-in Sparkle updates. Nothing Sparkle-related is created unless this is a
//  distribution build whose Info.plist carries both a feed URL and a public key.
//

import Foundation
import Observation
#if DISTRIBUTION_BUILD
import Sparkle
#endif

@Observable
@MainActor
final class SoftwareUpdater {
    static let shared = SoftwareUpdater()

    static let unavailableReason = "In-app update checks are not available in this build. Install new versions manually."

    /// True only for distribution builds with a configured feed and signing key.
    static let isEnabled: Bool = {
        #if DISTRIBUTION_BUILD
        return trustConfigured(info: Bundle.main.infoDictionary ?? [:])
        #else
        return false
        #endif
    }()

    nonisolated static func trustConfigured(info: [String: Any]) -> Bool {
        ["SUFeedURL", "SUPublicEDKey"].allSatisfy { key in
            guard let value = info[key] as? String else { return false }
            return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// Scheduled checks must never run while dictating, so no window can steal the paste target.
    nonisolated static func mayCheck(userInitiated: Bool, dictationIdle: Bool) -> Bool {
        userInitiated || dictationIdle
    }

    /// Version of an update found by a scheduled check that has not been shown yet.
    private(set) var availableUpdateVersion: String?

    /// Mirrors Sparkle's stored preference; the user's choice persists in Sparkle's own defaults.
    var automaticallyChecksForUpdates = false {
        didSet {
            #if DISTRIBUTION_BUILD
            controller?.updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates
            #endif
        }
    }

    var canCheckForUpdates: Bool {
        #if DISTRIBUTION_BUILD
        controller?.updater.canCheckForUpdates ?? false
        #else
        false
        #endif
    }

    #if DISTRIBUTION_BUILD
    private var controller: SPUStandardUpdaterController?
    private var sparkleDelegate: SparkleDelegate?
    #endif

    private init() {}

    /// Starts Sparkle's scheduler. No-op unless updates are enabled; call once after launch.
    func start(dictationIsIdle: @escaping () -> Bool) {
        #if DISTRIBUTION_BUILD
        guard Self.isEnabled, controller == nil else { return }
        let delegate = SparkleDelegate(owner: self, dictationIsIdle: dictationIsIdle)
        let controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: delegate,
            userDriverDelegate: delegate
        )
        sparkleDelegate = delegate
        self.controller = controller
        automaticallyChecksForUpdates = controller.updater.automaticallyChecksForUpdates
        #endif
    }

    func checkForUpdates() {
        #if DISTRIBUTION_BUILD
        controller?.checkForUpdates(nil)
        #endif
    }

    fileprivate func setAvailableUpdateVersion(_ version: String?) {
        availableUpdateVersion = version
    }
}

#if DISTRIBUTION_BUILD
/// Sparkle holds its delegates weakly; SoftwareUpdater keeps this alive.
@MainActor
private final class SparkleDelegate: NSObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    private unowned let owner: SoftwareUpdater
    private let dictationIsIdle: () -> Bool

    init(owner: SoftwareUpdater, dictationIsIdle: @escaping () -> Bool) {
        self.owner = owner
        self.dictationIsIdle = dictationIsIdle
    }

    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard SoftwareUpdater.mayCheck(
            userInitiated: updateCheck == .updates,
            dictationIdle: dictationIsIdle()
        ) else {
            throw NSError(domain: "RemyUpdater", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Update check postponed while dictating."
            ])
        }
    }

    var supportsGentleScheduledUpdateReminders: Bool { true }

    /// Scheduled finds never open a window; the UI shows an "Update available" control instead.
    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem,
        andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        if !handleShowingUpdate {
            owner.setAvailableUpdateVersion(update.displayVersionString)
        }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        owner.setAvailableUpdateVersion(nil)
    }

    func standardUserDriverWillFinishUpdateSession() {
        owner.setAvailableUpdateVersion(nil)
    }
}
#endif
