import AnoCore
import CoreData

@objc(SubjectRecord)
final class SubjectRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var notes: String
    @NSManaged var createdAt: Date?
    @NSManaged var objectives: Set<ObjectiveRecord>?
    @NSManaged var sessions: Set<SessionRecord>?
    @NSManaged var notesList: Set<NoteRecord>?
    @NSManaged var cards: Set<CardRecord>?
    @NSManaged var quizzes: Set<QuizRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<SubjectRecord> { NSFetchRequest(entityName: "SubjectRecord") }

    var orderedObjectives: [ObjectiveRecord] {
        (objectives ?? []).sorted { ($0.position, $0.title) < ($1.position, $1.title) }
    }
    var history: [SessionRecord] { (sessions ?? []).sorted { ($0.startedAt ?? .distantPast) > ($1.startedAt ?? .distantPast) } }
    var minutes: Int { (sessions ?? []).reduce(0) { $0 + Int($1.minutes) } }
    var progress: Double {
        let all = objectives ?? []
        return Planner.progress(completed: all.filter { $0.completedAt != nil }.count, total: all.count, isFinished: false)
    }
}

@objc(ObjectiveRecord)
final class ObjectiveRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var position: Int16
    @NSManaged var completedAt: Date?
    @NSManaged var subject: SubjectRecord?
}

@objc(SessionRecord)
final class SessionRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var startedAt: Date?
    @NSManaged var minutes: Int16
    @NSManaged var notes: String
    @NSManaged var subject: SubjectRecord?

    @nonobjc class func fetchRequest() -> NSFetchRequest<SessionRecord> { NSFetchRequest(entityName: "SessionRecord") }
}

@objc(NoteRecord)
final class NoteRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var body: String
    @NSManaged var category: String
    /// Separated by commas; see `Tags`.
    @NSManaged var tags: String
    @NSManaged var isFavourite: Bool
    @NSManaged var createdAt: Date?
    @NSManaged var updatedAt: Date?
    @NSManaged var subject: SubjectRecord?
    @NSManaged var attachments: Set<AttachmentRecord>?
    @NSManaged var relatedTo: Set<NoteRecord>?
    @NSManaged var relatedFrom: Set<NoteRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<NoteRecord> { NSFetchRequest(entityName: "NoteRecord") }

    /// A link counts in both directions.
    var related: [NoteRecord] { (relatedTo ?? []).union(relatedFrom ?? []).sorted { $0.title < $1.title } }
    var files: [AttachmentRecord] { (attachments ?? []).sorted { $0.name < $1.name } }
}

@objc(AttachmentRecord)
final class AttachmentRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var name: String
    @NSManaged var data: Data?
    @NSManaged var note: NoteRecord?

    @nonobjc class func fetchRequest() -> NSFetchRequest<AttachmentRecord> { NSFetchRequest(entityName: "AttachmentRecord") }
}

@objc(CardRecord)
final class CardRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var front: String
    @NSManaged var back: String
    @NSManaged var streak: Int16
    @NSManaged var interval: Int16
    @NSManaged var ease: Int16
    @NSManaged var dueAt: Date?
    @NSManaged var createdAt: Date?
    @NSManaged var subject: SubjectRecord?
    @NSManaged var reviews: Set<ReviewRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<CardRecord> { NSFetchRequest(entityName: "CardRecord") }

    var schedule: CardSchedule {
        get { CardSchedule(streak: Int(streak), interval: Int(interval), ease: Int(ease)) }
        set {
            streak = Int16(clamping: newValue.streak)
            interval = Int16(clamping: newValue.interval)
            ease = Int16(clamping: newValue.ease)
        }
    }

    func isDue(on date: Date) -> Bool { (dueAt ?? .distantPast) <= date }
}

@objc(ReviewRecord)
final class ReviewRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var date: Date?
    @NSManaged var ratingRaw: Int16
    @NSManaged var card: CardRecord?

    @nonobjc class func fetchRequest() -> NSFetchRequest<ReviewRecord> { NSFetchRequest(entityName: "ReviewRecord") }

    var rating: CardSchedule.Rating { CardSchedule.Rating(rawValue: ratingRaw) ?? .again }
}

@objc(QuizRecord)
final class QuizRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var createdAt: Date?
    @NSManaged var subject: SubjectRecord?
    @NSManaged var questions: Set<QuestionRecord>?
    @NSManaged var attempts: Set<AttemptRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<QuizRecord> { NSFetchRequest(entityName: "QuizRecord") }

    var orderedQuestions: [QuestionRecord] { (questions ?? []).sorted { $0.position < $1.position } }
    var history: [AttemptRecord] { (attempts ?? []).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) } }
}

@objc(QuestionRecord)
final class QuestionRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var prompt: String
    @NSManaged var answer: String
    /// One per line.
    @NSManaged var wrongAnswers: String
    @NSManaged var position: Int16
    @NSManaged var quiz: QuizRecord?

    var wrongOptions: [String] { wrongAnswers.split(separator: "\n").map(String.init) }
}

@objc(AttemptRecord)
final class AttemptRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var date: Date?
    @NSManaged var correct: Int16
    @NSManaged var total: Int16
    @NSManaged var quiz: QuizRecord?

    @nonobjc class func fetchRequest() -> NSFetchRequest<AttemptRecord> { NSFetchRequest(entityName: "AttemptRecord") }
}
