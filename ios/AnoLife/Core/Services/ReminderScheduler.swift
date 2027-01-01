import AnoCore
import Foundation
import UserNotifications

/// The parts of the notification centre that are used, so tests can replace it.
protocol NotificationScheduling {
    func scheduledIdentifiers() async -> [String]
    func schedule(_ request: UNNotificationRequest) async throws
    func cancel(_ identifiers: [String])
}

struct SystemNotifications: NotificationScheduling {
    private var center: UNUserNotificationCenter { .current() }

    func scheduledIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    func schedule(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }

    func cancel(_ identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}

/// Makes the scheduled notifications match the saved tasks, activities and goals.
struct ReminderScheduler {
    var notifications: NotificationScheduling = SystemNotifications()

    /// One notification per item: the identifier comes from the item, so scheduling
    /// again replaces the old notification and never adds a duplicate.
    func sync(_ reminders: [PlannedReminder], showsTitles: Bool, now: Date = Date()) async {
        let wanted = ReminderPlan.upcoming(reminders, now: now)
        let wantedIDs = Set(wanted.map(\.identifier))
        let stale = await notifications.scheduledIdentifiers()
            .filter { PlannedReminder.isOwn($0) && !wantedIDs.contains($0) }
        if !stale.isEmpty { notifications.cancel(stale) }

        for reminder in wanted {
            let content = UNMutableNotificationContent()
            let label = switch reminder.kind {
            case .task: "Task reminder"
            case .activity: "Coming up in your plan"
            case .goal: "Today is the target date"
            case .payment: "Due today"
            case .loan: "Loan reminder"
            case .night: "Movie night in one hour"
            case .diary: "One line is enough"
            case .practice: "A moment for prayer"
            case .review: "A few minutes in AnoMind"
            case .quote: reminder.message
            }
            // A quotation is not private, so "Show names" does not hide it. It comes without sound, many times a day.
            let isQuote = reminder.kind == .quote
            content.title = showsTitles || isQuote ? reminder.title : "AnoLife reminder"
            content.body = showsTitles || isQuote ? label : "Open AnoLife to see it."
            content.sound = isQuote ? nil : .default
            if isQuote { content.threadIdentifier = "quotes" }
            // The time zone is part of the trigger, so it fires at the same moment after travelling.
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .current
            let components = calendar.dateComponents([.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second], from: reminder.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            // Without permission iOS rejects the request; it is scheduled at the next sync after permission is given.
            try? await notifications.schedule(
                UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger))
        }
    }
}
