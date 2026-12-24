import Foundation

extension BackupDocument {
    /// Everything in AnoMind. Records point to each other by identifier.
    public struct Mind: Codable, Equatable, Sendable {
        public struct Objective: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var position: Int
            public var completedAt: Date?
            public init(id: UUID, title: String, position: Int, completedAt: Date?) {
                (self.id, self.title, self.position, self.completedAt) = (id, title, position, completedAt)
            }
        }

        public struct Session: Codable, Equatable, Sendable {
            public var id: UUID
            public var startedAt: Date
            public var minutes: Int
            public var notes: String
            public init(id: UUID, startedAt: Date, minutes: Int, notes: String) {
                (self.id, self.startedAt, self.minutes, self.notes) = (id, startedAt, minutes, notes)
            }
        }

        public struct Subject: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var notes: String
            public var createdAt: Date?
            public var objectives: [Objective]
            public var sessions: [Session]
            public init(id: UUID, title: String, notes: String, createdAt: Date?, objectives: [Objective], sessions: [Session]) {
                (self.id, self.title, self.notes, self.createdAt) = (id, title, notes, createdAt)
                (self.objectives, self.sessions) = (objectives, sessions)
            }
        }

        public struct Attachment: Codable, Equatable, Sendable {
            public var id: UUID
            public var name: String
            public var data: Data
            public init(id: UUID, name: String, data: Data) {
                (self.id, self.name, self.data) = (id, name, data)
            }
        }

        public struct Note: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var body: String
            public var category: String
            public var tags: String
            public var isFavourite: Bool
            public var createdAt: Date?
            public var updatedAt: Date?
            public var subject: UUID?
            public var related: [UUID]
            public var attachments: [Attachment]
            public init(id: UUID, title: String, body: String, category: String, tags: String, isFavourite: Bool, createdAt: Date?,
                        updatedAt: Date?, subject: UUID?, related: [UUID], attachments: [Attachment]) {
                (self.id, self.title, self.body, self.category, self.tags) = (id, title, body, category, tags)
                (self.isFavourite, self.createdAt, self.updatedAt) = (isFavourite, createdAt, updatedAt)
                (self.subject, self.related, self.attachments) = (subject, related, attachments)
            }
        }

        public struct Review: Codable, Equatable, Sendable {
            public var id: UUID
            public var date: Date
            public var rating: Int16
            public init(id: UUID, date: Date, rating: Int16) {
                (self.id, self.date, self.rating) = (id, date, rating)
            }
        }

        public struct Card: Codable, Equatable, Sendable {
            public var id: UUID
            public var front: String
            public var back: String
            public var streak: Int
            public var interval: Int
            public var ease: Int
            public var dueAt: Date?
            public var createdAt: Date?
            public var subject: UUID?
            public var reviews: [Review]
            public init(id: UUID, front: String, back: String, streak: Int, interval: Int, ease: Int, dueAt: Date?, createdAt: Date?,
                        subject: UUID?, reviews: [Review]) {
                (self.id, self.front, self.back, self.streak, self.interval, self.ease) = (id, front, back, streak, interval, ease)
                (self.dueAt, self.createdAt, self.subject, self.reviews) = (dueAt, createdAt, subject, reviews)
            }
        }

        public struct Question: Codable, Equatable, Sendable {
            public var id: UUID
            public var prompt: String
            public var answer: String
            public var wrongAnswers: [String]
            public init(id: UUID, prompt: String, answer: String, wrongAnswers: [String]) {
                (self.id, self.prompt, self.answer, self.wrongAnswers) = (id, prompt, answer, wrongAnswers)
            }
        }

        public struct Attempt: Codable, Equatable, Sendable {
            public var id: UUID
            public var date: Date
            public var correct: Int
            public var total: Int
            public init(id: UUID, date: Date, correct: Int, total: Int) {
                (self.id, self.date, self.correct, self.total) = (id, date, correct, total)
            }
        }

        public struct Quiz: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var createdAt: Date?
            public var subject: UUID?
            /// In order.
            public var questions: [Question]
            public var attempts: [Attempt]
            public init(id: UUID, title: String, createdAt: Date?, subject: UUID?, questions: [Question], attempts: [Attempt]) {
                (self.id, self.title, self.createdAt, self.subject) = (id, title, createdAt, subject)
                (self.questions, self.attempts) = (questions, attempts)
            }
        }

        public var subjects: [Subject] = []
        public var notes: [Note] = []
        public var cards: [Card] = []
        public var quizzes: [Quiz] = []
        /// Results of daily trivia, which belongs to no saved quiz. Missing in older files.
        public var triviaAttempts: [Attempt]?

        public init() {}

        var isConsistent: Bool {
            func unique(_ ids: [UUID]) -> Bool { Set(ids).count == ids.count }
            let subjectIDs = Set(subjects.map(\.id)), noteIDs = Set(notes.map(\.id))
            let used = notes.compactMap(\.subject) + cards.compactMap(\.subject) + quizzes.compactMap(\.subject)
            return unique(subjects.map(\.id)) && unique(notes.map(\.id)) && unique(cards.map(\.id)) && unique(quizzes.map(\.id))
                && used.allSatisfy(subjectIDs.contains) && notes.flatMap(\.related).allSatisfy(noteIDs.contains)
                && cards.flatMap(\.reviews).allSatisfy { CardSchedule.Rating(rawValue: $0.rating) != nil }
        }
    }
}
