import SwiftUI
import UIKit
import UserNotifications

struct ReminderSettingsView: View {
    @EnvironmentObject private var services: AppServices
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.remindersEnabled) private var isEnabled = true
    @AppStorage(SettingsKey.remindersShowTitles) private var showsTitles = true
    @AppStorage(SettingsKey.reviewReminder) private var remindsReviews = false
    @AppStorage(SettingsKey.reviewReminderTime) private var reviewTime = SettingsKey.defaultReviewReminderTime
    @AppStorage(SettingsKey.hourlyQuotes) private var sendsQuotes = false
    @AppStorage(SettingsKey.hourlyQuotesFrom) private var quotesFrom = SettingsKey.defaultHourlyQuotesFrom
    @AppStorage(SettingsKey.hourlyQuotesTo) private var quotesTo = SettingsKey.defaultHourlyQuotesTo
    @State private var prompt: ReminderPrompt?
    @State private var status: UNAuthorizationStatus?

    var body: some View {
        BrandForm {
            Section {
                Toggle("Reminders", isOn: $isEnabled)
                Toggle("Show names", isOn: $showsTitles).disabled(!isEnabled)
            } footer: {
                Text("Turn off names to keep tasks, activities, goals and payments out of notifications and out of the Lock Screen's Reminders widget.")
            }
            Section {
                Toggle("Flashcard reviews", isOn: $remindsReviews).disabled(!isEnabled)
                if remindsReviews {
                    DatePicker("Time", selection: Binding(get: {
                        Calendar.current.date(bySettingHour: reviewTime / 60, minute: reviewTime % 60, second: 0, of: Date()) ?? Date()
                    }, set: { new in
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: new)
                        reviewTime = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                    }), displayedComponents: .hourAndMinute)
                }
            } footer: {
                Text("Only on days when cards are waiting.")
            }
            Section {
                Toggle("A quote every hour", isOn: $sendsQuotes).disabled(!isEnabled)
                if sendsQuotes {
                    Picker("First", selection: $quotesFrom) { ForEach(0...quotesTo, id: \.self) { Text(hourName($0)).tag($0) } }
                    Picker("Last", selection: $quotesTo) { ForEach(quotesFrom...23, id: \.self) { Text(hourName($0)).tag($0) } }
                    NavigationLink("Topics") { QuoteCategoriesView() }
                }
                NavigationLink("Browse quotes") { QuoteBrowserView() }
            } footer: {
                Text("Without sound. iPhone holds only a few days of them, so open AnoLife every few days to get more.")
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
                        .foregroundStyle(Color.secondary)
                }
            }
        }
        .navigationTitle("Reminders")
        .onChange(of: isEnabled) { services.refresh() }
        .onChange(of: showsTitles) { services.refresh() }
        .onChange(of: reviewTime) { services.refresh() }
        .onChange(of: remindsReviews) {
            services.refresh()
            if remindsReviews { Task { prompt = await ReminderPrompt.needed() } }
        }
        .onChange(of: sendsQuotes) {
            services.refresh()
            if sendsQuotes { Task { prompt = await ReminderPrompt.needed() } }
        }
        .onChange(of: quotesFrom) { services.refresh() }
        .onChange(of: quotesTo) { services.refresh() }
        .reminderPrompt($prompt) { Task { status = await NotificationPermission.status() } }
        .task(id: scenePhase) { status = await NotificationPermission.status() }
    }

    private func hourName(_ hour: Int) -> String {
        (Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()) ?? Date()).formatted(date: .omitted, time: .shortened)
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
