import SwiftUI

/// Annonce ponctuelle VoiceOver (jamais en continu).
@MainActor
func announce(_ message: String) {
    AccessibilityNotification.Announcement(message).post()
}
