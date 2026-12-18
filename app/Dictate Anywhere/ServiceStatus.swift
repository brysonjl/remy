//
//  ServiceStatus.swift
//  Dictate Anywhere
//
//  One status line shared by the sidebar, Home and the menu bar.
//

import SwiftUI

enum ServiceStatus: Equatable {
    case finishingCancelledCleanup
    case setupNeeded
    case preparing
    case ready
    case loadsOnFirstDictation
    case listening
    case transcribing
    case error

    var text: String {
        switch self {
        case .finishingCancelledCleanup: return "Finishing cancelled cleanup…"
        case .setupNeeded: return "Setup needed"
        case .preparing: return "Preparing speech model…"
        case .ready: return "Ready to dictate"
        case .loadsOnFirstDictation: return "Loads on first dictation"
        case .listening: return "Listening…"
        case .transcribing: return "Transcribing…"
        case .error: return "Something went wrong"
        }
    }

    var color: Color {
        switch self {
        case .setupNeeded: return DS.Colors.accentDeep
        case .ready: return DS.Colors.success
        case .listening, .transcribing: return DS.Colors.accent
        case .error: return DS.Colors.destructive
        case .finishingCancelledCleanup, .preparing, .loadsOnFirstDictation: return DS.Colors.textSecondary
        }
    }
}

extension AppState {
    var serviceStatus: ServiceStatus {
        switch status {
        case .idle:
            if isCleanupDraining { return .finishingCancelledCleanup }
            if attentionIssues.contains(where: { !$0.isOptional }) { return .setupNeeded }
            if isPreparingEngine { return .preparing }
            return activeEngine.isReady ? .ready : .loadsOnFirstDictation
        case .recording: return .listening
        case .processing: return .transcribing
        case .error: return .error
        }
    }
}
