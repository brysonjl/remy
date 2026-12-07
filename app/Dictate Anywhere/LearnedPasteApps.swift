//
//  LearnedPasteApps.swift
//  Dictate Anywhere
//
//  Offers to auto-paste into an app after the user pastes a copied-only
//  dictation there themselves. Never adds an app without asking.
//

import AppKit
import Carbon
import SwiftUI

/// Apps the user chose to auto-paste into. The paste gate treats them like
/// known terminals, so multi-line text is still only copied. Stored as plain
/// bundle-ID arrays so the off-main target capture can read them.
nonisolated enum LearnedPasteApps {
    static let allowedKey = "learnedPasteAllowedApps"
    static let declinedKey = "learnedPasteDeclinedApps"
    /// How long after a copied-only result the user's own paste still counts.
    static let offerWindow: TimeInterval = 10

    static func allows(_ bundleIdentifier: String?, defaults: UserDefaults = .standard) -> Bool {
        guard let bundleIdentifier else { return false }
        return defaults.stringArray(forKey: allowedKey)?.contains(bundleIdentifier) == true
    }

    /// A copied-only dictation waiting for the user's own Cmd+V.
    struct PendingOffer: Equatable, Sendable {
        let bundleIdentifier: String
        let copiedAt: Date
    }

    /// Only a genuinely copied-only result whose target was refused for a reason
    /// the allow list can fix arms an offer. A claimed paste may already have
    /// landed, and apps already allowed, known terminals and declined apps are
    /// never asked about.
    static func pendingOffer(result: TextInsertionResult, pasteClaimed: Bool, learnableTarget: Bool,
                             bundleIdentifier: String?, treatedAsTerminal: Bool,
                             declined: [String], at now: Date) -> PendingOffer? {
        guard case .copiedOnly = result, !pasteClaimed, learnableTarget, let bundleIdentifier,
              !treatedAsTerminal, !declined.contains(bundleIdentifier) else { return nil }
        return PendingOffer(bundleIdentifier: bundleIdentifier, copiedAt: now)
    }

    static func offers(_ pending: PendingOffer, pastedInto bundleIdentifier: String?, at now: Date) -> Bool {
        let elapsed = now.timeIntervalSince(pending.copiedAt)
        return bundleIdentifier == pending.bundleIdentifier && elapsed >= 0 && elapsed <= offerWindow
    }
}

/// Watches for Cmd+V only during the offer window after a copied-only result,
/// then asks in a small non-activating panel that never takes keyboard focus.
final class LearnedPasteOffer {
    private var monitor: Any?
    private var expiry: Task<Void, Never>?
    private var panel: NSPanel?
    private var dismissal: Task<Void, Never>?

    func arm(_ pending: LearnedPasteApps.PendingOffer?) {
        disarm()
        guard let pending, !IsSecureEventInputEnabled() else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // Only Cmd+V is inspected; nothing about any keystroke is recorded.
            guard !IsSecureEventInputEnabled(),
                  event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock) == .command,
                  event.charactersIgnoringModifiers?.lowercased() == "v" else { return }
            self?.disarm()
            let frontmost = NSWorkspace.shared.frontmostApplication
            guard LearnedPasteApps.offers(pending, pastedInto: frontmost?.bundleIdentifier, at: Date()) else { return }
            self?.present(bundleIdentifier: pending.bundleIdentifier, app: frontmost)
        }
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(LearnedPasteApps.offerWindow))
            guard !Task.isCancelled else { return }
            self?.disarm()
        }
    }

    func disarm() {
        expiry?.cancel()
        expiry = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func present(bundleIdentifier: String, app: NSRunningApplication?) {
        let name = app?.localizedName ?? bundleIdentifier
        let view = LearnedPasteOfferView(appName: name, icon: app?.icon) { [weak self] allow in
            Settings.shared.recordLearnedPasteDecision(bundleIdentifier, allow: allow)
            self?.close()
        }
        close()
        let panel = LearnedPasteOfferPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 120),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isExcludedFromWindowsMenu = true
        let host = FirstClickHostingView(rootView: view)
        panel.contentView = host
        panel.setContentSize(host.fittingSize)
        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main {
            let frame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.minY + 72))
        }
        panel.orderFrontRegardless()
        self.panel = panel
        // Unanswered offers go away without recording a decision.
        dismissal = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled else { return }
            self?.close()
        }
    }

    private func close() {
        dismissal?.cancel()
        dismissal = nil
        panel?.orderOut(nil)
        panel = nil
    }
}

/// Buttons answer without first activating Remy or taking the user's focus.
private final class LearnedPasteOfferPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct LearnedPasteOfferView: View {
    let appName: String
    let icon: NSImage?
    let answer: (Bool) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 32, height: 32)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Always paste into \(appName)?")
                        .font(DS.Fonts.ui(13.5, .semibold))
                        .foregroundStyle(DS.Colors.ink)
                    Text("\(RemyIdentity.displayName) will paste single-line dictation here automatically.")
                        .font(DS.Fonts.ui(12))
                        .foregroundStyle(DS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Button("Don\u{2019}t Ask Again") { answer(false) }
                        .buttonStyle(.dsSecondary)
                    Button("Always Paste") { answer(true) }
                        .buttonStyle(.dsPrimary)
                }
            }
        }
        .padding(14)
        .frame(width: 360)
        .background(DS.Colors.bgCard, in: RoundedRectangle(cornerRadius: DS.Radius.panel))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.panel).strokeBorder(DS.Colors.border, lineWidth: 1))
    }
}
