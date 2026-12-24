import AnoCore
import CoreData

/// All writes to AnoMind.
struct MindStore {
    let context: NSManagedObjectContext

    /// Attachments are part of every backup, so together they must stay small enough to back up.
    static let maximumAttachment = 10 * 1024 * 1024
    static let maximumAttachments = 50 * 1024 * 1024

    enum MindError: Error {
        case attachmentTooLarge
        case attachmentsFull
        case emptyCard
    }

    // MARK: Subjects

    @discardableResult
    func save(_ record: SubjectRecord?, title: String, notes: String) throws -> SubjectRecord {
        let valid = try GoalDraft(title: title, notes: notes).validated()
        let item = record ?? make { (new: SubjectRecord) in
            new.id = UUID()
            new.createdAt = Date()
        }
        item.title = valid.title
        item.notes = valid.notes
        try context.saveOrRollback()
        return item
    }

    func addObjective(_ title: String, to subject: SubjectRecord) throws {
        let title = try GoalDraft(title: title).validated().title
        _ = make { (new: ObjectiveRecord) in
            new.id = UUID()
            new.title = title
            new.position = (subject.orderedObjectives.last?.position ?? -1) + 1
            new.subject = subject
        }
        try context.saveOrRollback()
    }

    func toggle(_ objective: ObjectiveRecord) throws {
        objective.completedAt = objective.completedAt == nil ? Date() : nil
        // The subject shows the progress, so it must redraw.
        objective.subject?.willChangeValue(forKey: "objectives")
        objective.subject?.didChangeValue(forKey: "objectives")
        try context.saveOrRollback()
    }

    /// Anything under a minute still counts as one.
    func addSession(to subject: SubjectRecord, startedAt: Date, minutes: Int, notes: String = "") throws {
        _ = make { (new: SessionRecord) in
            new.id = UUID()
            new.startedAt = startedAt
            new.minutes = Int16(min(max(minutes, 1), 24 * 60))
            new.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            new.subject = subject
        }
        try context.saveOrRollback()
    }

    // MARK: Notes

    @discardableResult
    func save(_ record: NoteRecord?, title: String, body: String, category: String, tags: String, subject: SubjectRecord?,
              related: Set<NoteRecord>) throws -> NoteRecord {
        let title = try GoalDraft(title: title).validated().title
        let item = record ?? make { (new: NoteRecord) in
            new.id = UUID()
            new.createdAt = Date()
        }
        item.title = title
        item.body = body
        item.category = category.trimmingCharacters(in: .whitespacesAndNewlines)
        item.tags = Tags.text(Tags.parse(tags))
        item.subject = subject
        // Links are kept in one direction only, so removing one never leaves the other half behind.
        item.relatedFrom = []
        item.relatedTo = related.subtracting([item])
        item.updatedAt = Date()
        try context.saveOrRollback()
        return item
    }

    func toggleFavourite(_ note: NoteRecord) throws {
        note.isFavourite.toggle()
        try context.saveOrRollback()
    }

    func attach(_ data: Data, name: String, to note: NoteRecord) throws {
        guard data.count <= Self.maximumAttachment else { throw MindError.attachmentTooLarge }
        let used = try context.fetch(AttachmentRecord.fetchRequest()).reduce(0) { $0 + ($1.data?.count ?? 0) }
        guard used + data.count <= Self.maximumAttachments else { throw MindError.attachmentsFull }
        _ = make { (new: AttachmentRecord) in
            new.id = UUID()
            new.name = name
            new.data = data
            new.note = note
        }
        note.updatedAt = Date()
        try context.saveOrRollback()
    }

    // MARK: Cards

    @discardableResult
    func save(_ record: CardRecord?, front: String, back: String, subject: SubjectRecord?) throws -> CardRecord {
        let front = front.trimmingCharacters(in: .whitespacesAndNewlines), back = back.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !front.isEmpty, !back.isEmpty else { throw MindError.emptyCard }
        let item = record ?? make { (new: CardRecord) in
            new.id = UUID()
            new.createdAt = Date()
            new.schedule = CardSchedule()
            new.dueAt = Calendar.current.startOfDay(for: Date())
        }
        item.front = front
        item.back = back
        item.subject = subject
        try context.saveOrRollback()
        return item
    }

    func review(_ card: CardRecord, rating: CardSchedule.Rating, maximumInterval: Int, now: Date = Date()) throws {
        let next = card.schedule.rated(rating, maximumInterval: maximumInterval)
        card.schedule = next
        card.dueAt = next.dueDate(from: now)
        _ = make { (new: ReviewRecord) in
            new.id = UUID()
            new.date = now
            new.ratingRaw = rating.rawValue
            new.card = card
        }
        try context.saveOrRollback()
    }

    // MARK: Quizzes

    @discardableResult
    func save(_ record: QuizRecord?, title: String, subject: SubjectRecord?, questions: [QuizQuestionDraft]) throws -> QuizRecord {
        let title = try GoalDraft(title: title).validated().title
        let valid = try questions.map { try $0.validated() }
        guard !valid.isEmpty else { throw QuizQuestionDraft.ValidationError.incomplete }
        let item = record ?? make { (new: QuizRecord) in
            new.id = UUID()
            new.createdAt = Date()
        }
        item.title = title
        item.subject = subject
        for old in item.questions ?? [] { context.delete(old) }
        for (index, question) in valid.enumerated() {
            _ = make { (new: QuestionRecord) in
                new.id = UUID()
                new.position = Int16(index)
                new.prompt = question.prompt
                new.answer = question.answer
                new.wrongAnswers = question.wrongAnswers.joined(separator: "\n")
                new.quiz = item
            }
        }
        try context.saveOrRollback()
        return item
    }

    /// Without a quiz it is a round of trivia.
    func addAttempt(to quiz: QuizRecord?, correct: Int, total: Int) throws {
        _ = make { (new: AttemptRecord) in
            new.id = UUID()
            new.date = Date()
            new.correct = Int16(clamping: correct)
            new.total = Int16(clamping: total)
            new.quiz = quiz
        }
        try context.saveOrRollback()
    }

    func delete(_ object: NSManagedObject) throws {
        context.delete(object)
        try context.saveOrRollback()
    }

    private func make<Record: NSManagedObject>(_ setUp: (Record) -> Void) -> Record {
        let record = Record(context: context)
        setUp(record)
        return record
    }
}

/// What the learning overview, Home and widgets show.
struct LearningOverview {
    let dueCount: Int
    let nextDue: Date?
    let streak: Int
    let minutesThisWeek: Int
    let challenge: DailyChallenge?

    init(cards: [CardRecord], sessions: [SessionRecord], reviews: [ReviewRecord], attempts: [AttemptRecord],
         notes: [NoteRecord], quizzes: [QuizRecord], now: Date) {
        let due = cards.filter { $0.isDue(on: now) }
        dueCount = due.count
        nextDue = cards.compactMap(\.dueAt).filter { $0 > now }.min()
        streak = LearningStats.streak(Self.learningDates(sessions: sessions, reviews: reviews, attempts: attempts), now: now)
        let week = Calendar.current.dateInterval(of: .weekOfYear, for: now)
        minutesThisWeek = sessions.filter { week?.contains($0.startedAt ?? .distantPast) ?? false }.reduce(0) { $0 + Int($1.minutes) }
        challenge = DailyChallenge.pick(from: Self.candidates(cards: cards, notes: notes, quizzes: quizzes), on: now)
    }

    static func learningDates(sessions: [SessionRecord], reviews: [ReviewRecord], attempts: [AttemptRecord]) -> [Date] {
        sessions.compactMap(\.startedAt) + reviews.compactMap(\.date) + attempts.compactMap(\.date)
    }

    static func candidates(cards: [CardRecord], notes: [NoteRecord], quizzes: [QuizRecord]) -> [DailyChallenge.Candidate] {
        var result: [DailyChallenge.Candidate] = []
        for card in cards { if let id = card.id { result.append(.init(kind: .card, id: id, title: card.front)) } }
        for note in notes { if let id = note.id { result.append(.init(kind: .note, id: id, title: note.title)) } }
        for quiz in quizzes where !(quiz.questions ?? []).isEmpty {
            if let id = quiz.id { result.append(.init(kind: .quiz, id: id, title: quiz.title)) }
        }
        return result
    }
}
