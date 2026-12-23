import SwiftUI

/// What to tell the user after saving something with a reminder.
enum ReminderPrompt {
    case explain, denied

    /// Nil when reminders are already allowed.
    static func needed() async -> ReminderPrompt? {
        switch await NotificationPermission.status() {
        case .notDetermined: .explain
        case .denied: .denied
        default: nil
        }
    }
}

private struct ReminderPromptModifier: ViewModifier {
    @EnvironmentObject private var services: AppServices
    @Binding var prompt: ReminderPrompt?
    let done: () -> Void

    func body(content: Content) -> some View {
        content
            .alert("Allow reminders?", isPresented: isShowing(.explain)) {
                Button("Continue") {
                    Task {
                        _ = await NotificationPermission.request()
                        services.refresh(reschedulingReminders: true)
                        done()
                    }
                }
                Button("Not now", role: .cancel, action: done)
            } message: {
                Text("This is saved. To remind you at the time you chose, AnoLife needs permission to send notifications. It uses them only for reminders you set.")
            }
            .alert("Reminders are turned off", isPresented: isShowing(.denied)) {
                Button("Open Settings") {
                    NotificationPermission.openSettings()
                    done()
                }
                Button("OK", role: .cancel, action: done)
            } message: {
                Text("This is saved, but notifications for AnoLife are off in iPhone Settings, so the reminder won't appear.")
            }
    }

    private func isShowing(_ wanted: ReminderPrompt) -> Binding<Bool> {
        Binding(get: { prompt == wanted }, set: { if !$0 { prompt = nil } })
    }
}

extension View {
    /// Asks for permission only once a reminder is needed, and after explaining why.
    func reminderPrompt(_ prompt: Binding<ReminderPrompt?>, done: @escaping () -> Void) -> some View {
        modifier(ReminderPromptModifier(prompt: prompt, done: done))
    }
}
