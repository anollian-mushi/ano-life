import AnoCore
import CoreData

extension BackupService {
    func makeMind(now: Date) throws -> BackupDocument.Mind {
        var mind = BackupDocument.Mind()
        mind.subjects = try context.fetch(SubjectRecord.fetchRequest()).compactMap { subject in
            guard let id = subject.id else { return nil }
            return .init(
                id: id, title: subject.title, notes: subject.notes, createdAt: subject.createdAt,
                objectives: subject.orderedObjectives.map {
                    .init(id: $0.id ?? UUID(), title: $0.title, position: Int($0.position), completedAt: $0.completedAt)
                },
                sessions: subject.history.map {
                    .init(id: $0.id ?? UUID(), startedAt: $0.startedAt ?? now, minutes: Int($0.minutes), notes: $0.notes)
                })
        }
        mind.notes = try context.fetch(NoteRecord.fetchRequest()).compactMap { note in
            guard let id = note.id else { return nil }
            return .init(
                id: id, title: note.title, body: note.body, category: note.category, tags: note.tags, isFavourite: note.isFavourite,
                createdAt: note.createdAt, updatedAt: note.updatedAt, subject: note.subject?.id,
                // One direction is enough to rebuild the link.
                related: (note.relatedTo ?? []).compactMap(\.id).sorted { $0.uuidString < $1.uuidString },
                attachments: note.files.map { .init(id: $0.id ?? UUID(), name: $0.name, data: $0.data ?? Data()) })
        }
        mind.cards = try context.fetch(CardRecord.fetchRequest()).map { card in
            .init(id: card.id ?? UUID(), front: card.front, back: card.back, streak: Int(card.streak), interval: Int(card.interval),
                  ease: Int(card.ease), dueAt: card.dueAt, createdAt: card.createdAt, subject: card.subject?.id,
                  reviews: (card.reviews ?? []).sorted { ($0.date ?? now) < ($1.date ?? now) }.map {
                      .init(id: $0.id ?? UUID(), date: $0.date ?? now, rating: $0.rating.rawValue)
                  })
        }
        mind.quizzes = try context.fetch(QuizRecord.fetchRequest()).map { quiz in
            .init(id: quiz.id ?? UUID(), title: quiz.title, createdAt: quiz.createdAt, subject: quiz.subject?.id,
                  questions: quiz.orderedQuestions.map {
                      .init(id: $0.id ?? UUID(), prompt: $0.prompt, answer: $0.answer, wrongAnswers: $0.wrongOptions)
                  },
                  attempts: quiz.history.map {
                      .init(id: $0.id ?? UUID(), date: $0.date ?? now, correct: Int($0.correct), total: Int($0.total))
                  })
        }
        mind.triviaAttempts = try context.fetch(AttemptRecord.fetchRequest()).filter { $0.quiz == nil }.map {
            .init(id: $0.id ?? UUID(), date: $0.date ?? now, correct: Int($0.correct), total: Int($0.total))
        }
        return mind
    }

    /// Deletes and inserts without saving; the caller saves everything at once.
    func replaceMind(with mind: BackupDocument.Mind) throws {
        for item in try context.fetch(SubjectRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(NoteRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(CardRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(QuizRecord.fetchRequest()) { context.delete(item) }

        for item in try context.fetch(AttemptRecord.fetchRequest()) { context.delete(item) }
        for part in mind.triviaAttempts ?? [] {
            let attempt = AttemptRecord(context: context)
            attempt.id = part.id
            attempt.date = part.date
            attempt.correct = Int16(clamping: part.correct)
            attempt.total = Int16(clamping: part.total)
        }

        var subjects: [UUID: SubjectRecord] = [:]
        for saved in mind.subjects {
            let subject = SubjectRecord(context: context)
            subject.id = saved.id
            subject.title = saved.title
            subject.notes = saved.notes
            subject.createdAt = saved.createdAt
            subjects[saved.id] = subject
            for part in saved.objectives {
                let objective = ObjectiveRecord(context: context)
                objective.id = part.id
                objective.title = part.title
                objective.position = Int16(clamping: part.position)
                objective.completedAt = part.completedAt
                objective.subject = subject
            }
            for part in saved.sessions {
                let session = SessionRecord(context: context)
                session.id = part.id
                session.startedAt = part.startedAt
                session.minutes = Int16(clamping: part.minutes)
                session.notes = part.notes
                session.subject = subject
            }
        }

        var notes: [UUID: NoteRecord] = [:]
        for saved in mind.notes {
            let note = NoteRecord(context: context)
            note.id = saved.id
            note.title = saved.title
            note.body = saved.body
            note.category = saved.category
            note.tags = saved.tags
            note.isFavourite = saved.isFavourite
            note.createdAt = saved.createdAt
            note.updatedAt = saved.updatedAt
            note.subject = saved.subject.flatMap { subjects[$0] }
            notes[saved.id] = note
            for part in saved.attachments {
                let attachment = AttachmentRecord(context: context)
                attachment.id = part.id
                attachment.name = part.name
                attachment.data = part.data
                attachment.note = note
            }
        }
        for saved in mind.notes { notes[saved.id]?.relatedTo = Set(saved.related.compactMap { notes[$0] }) }

        for saved in mind.cards {
            let card = CardRecord(context: context)
            card.id = saved.id
            card.front = saved.front
            card.back = saved.back
            card.schedule = CardSchedule(streak: saved.streak, interval: saved.interval, ease: saved.ease)
            card.dueAt = saved.dueAt
            card.createdAt = saved.createdAt
            card.subject = saved.subject.flatMap { subjects[$0] }
            for part in saved.reviews {
                let review = ReviewRecord(context: context)
                review.id = part.id
                review.date = part.date
                review.ratingRaw = part.rating
                review.card = card
            }
        }
        for saved in mind.quizzes {
            let quiz = QuizRecord(context: context)
            quiz.id = saved.id
            quiz.title = saved.title
            quiz.createdAt = saved.createdAt
            quiz.subject = saved.subject.flatMap { subjects[$0] }
            for (index, part) in saved.questions.enumerated() {
                let question = QuestionRecord(context: context)
                question.id = part.id
                question.position = Int16(clamping: index)
                question.prompt = part.prompt
                question.answer = part.answer
                question.wrongAnswers = part.wrongAnswers.joined(separator: "\n")
                question.quiz = quiz
            }
            for part in saved.attempts {
                let attempt = AttemptRecord(context: context)
                attempt.id = part.id
                attempt.date = part.date
                attempt.correct = Int16(clamping: part.correct)
                attempt.total = Int16(clamping: part.total)
                attempt.quiz = quiz
            }
        }
    }
}
