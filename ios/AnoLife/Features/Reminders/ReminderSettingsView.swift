import SwiftUI
import UIKit
import UserNotifications

struct ReminderSettingsView: View {
    @EnvironmentObject private var services: AppServices
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.remindersEnabled) private var isEnabled = true
    @AppStorage(SettingsKey.remindersShowTitles) private var showsTitles = true
    @State private var status: UNAuthorizationStatus?

    var body: some View {
        Form {
            Section {
                Toggle("Reminders", isOn: $isEnabled)
                Toggle("Show names", isOn: $showsTitles).disabled(!isEnabled)
            } footer: {
                Text("Turn off names to keep tasks, activities, goals and payments out of notifications, for example on the Lock Screen.")
            }
            if status == .denied {
                Section {
                    Button("Open iPhone Settings") { NotificationPermission.openSettings() }
                } footer: {
                    Text("Notifications for AnoLife are turned off in iPhone Settings, so reminders can't appear.")
                }
            } else if status == .notDetermined {
                Section {
                    Text("AnoLife asks for permission when you set your first reminder.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Reminders")
        .onChange(of: isEnabled) { services.refresh() }
        .onChange(of: showsTitles) { services.refresh() }
        .task(id: scenePhase) { status = await NotificationPermission.status() }
    }
}

enum NotificationPermission {
    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func request() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    @MainActor
    static func openSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
    }
}
