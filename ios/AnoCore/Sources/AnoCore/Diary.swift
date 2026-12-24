import Foundation

/// How a day felt, from 1 to 5.
public enum DiaryMood: Int16, CaseIterable, Identifiable, Sendable {
    case hard = 1, low, okay, good, great

    public var id: Int16 { rawValue }
}

public enum DiaryMediaKind: String, CaseIterable, Codable, Sendable {
    case photo, video, audio
}

/// Small questions, because a blank page is what stops people from writing.
public enum DiaryPrompt {
    /// What happened today, for questions about the user's own day.
    public struct Day: Equatable, Sendable {
        public var tasksDone: Int
        public var movie: String?
        public var goal: String?
        public var learned: Bool
        public var prayed: Bool

        public init(tasksDone: Int = 0, movie: String? = nil, goal: String? = nil, learned: Bool = false, prayed: Bool = false) {
            (self.tasksDone, self.movie, self.goal, self.learned, self.prayed) = (tasksDone, movie, goal, learned, prayed)
        }
    }

    public static func questions(for day: Day) -> [String] {
        var list: [String] = []
        if let goal = day.goal { list.append("You reached “\(goal)”. How does that feel?") }
        if let movie = day.movie { list.append("You watched \(movie). What stayed with you?") }
        if day.tasksDone > 0 { list.append("You finished \(day.tasksDone) \(day.tasksDone == 1 ? "task" : "tasks") today. Which one mattered most?") }
        if day.learned { list.append("What did you learn today that you want to remember?") }
        if day.prayed { list.append("What did you bring to God today?") }
        return list
    }

    /// One for each calendar day; the list is used up before any comes back.
    public static func ofTheDay(_ date: Date, skipping offset: Int = 0, calendar: Calendar = .current) -> String {
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? .distantPast
        let day = (calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0) + offset
        return general[((day % general.count) + general.count) % general.count]
    }

    public static let general = [
        "What was the best moment of today?", "What made you smile today?", "Who did you enjoy talking to?",
        "What are you grateful for tonight?", "What did you do today that you were putting off?", "What surprised you today?",
        "What would you like to remember about today in ten years?", "What did you eat today that was worth it?",
        "What is one thing you did well today?", "What was hard today, and how did you carry on?", "Whom did you help today, or who helped you?",
        "What did you see today that was beautiful?", "What is on your mind right now?", "What would make tomorrow a good day?",
        "What did today teach you?", "Which song or sound belongs to today?", "What did you say no to, and was it right?",
        "What are you looking forward to?", "What did you worry about that never happened?", "Describe today in three words.",
        "What did you build, fix or finish?", "What did you hear today that you want to keep?", "When did you feel most like yourself today?",
        "What would you tell yourself from this morning?", "What gave you energy today?", "What took your energy today?",
        "Which small thing went right?", "What did you notice on the way today?", "Who are you proud of, and why?", "What are you proud of?",
        "What do you want to let go of tonight?", "What was the funniest thing today?", "What question are you living with at the moment?",
        "What did you do for your body today?", "What did you do for your mind today?", "What did you do for your soul today?",
        "If today were a film, what would its title be?", "Which decision are you glad you made?", "What would you do again tomorrow?",
        "What did money buy you today that was worth it?", "Which promise did you keep?", "Who crossed your mind today?",
        "What are you becoming better at?", "What did you read, watch or hear that made you think?", "Where were you happiest today?",
        "What is one sentence your future self should read?", "What did you create today?", "What is a problem you are close to solving?",
        "What did somebody teach you without knowing it?", "What does your home feel like tonight?", "What is changing in your life?",
        "What did you almost forget to be thankful for?", "What did you do slowly today?", "Which fear became smaller?",
        "What would you like to ask your parents or grandparents?", "What did you dream of as a child that is still true?",
        "What did you do today that nobody saw?", "Which moment would you photograph again?", "What needs your patience at the moment?", "What is good about your life as it is now?",
    ]
}

extension ReminderPlan {
    /// One question an evening for the coming week, not on days that already have an entry.
    public static func diary(writtenDays: [Date], minute: Int, now: Date, calendar: Calendar = .current) -> [PlannedReminder] {
        (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  !writtenDays.contains(where: { calendar.isDate($0, inSameDayAs: day) }),
                  let date = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day), date > now else { return nil }
            // A fixed identifier for each weekday, so planning again replaces the reminder.
            let id = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, UInt8(calendar.component(.weekday, from: day))))
            return PlannedReminder(kind: .diary, itemID: id, title: DiaryPrompt.ofTheDay(day, calendar: calendar), date: date)
        }
    }
}
