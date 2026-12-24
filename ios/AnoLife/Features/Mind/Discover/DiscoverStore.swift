import AnoCore
import Compression
import CoreData
import SQLite3

/// Brings ready-made material into AnoMind.
struct DiscoverStore {
    let context: NSManagedObjectContext

    enum DeckError: Error {
        case needsOlderFormat
        case unreadable
        case empty
        case tooLarge
    }

    static let maximumFile = 200 * 1024 * 1024
    static let maximumDatabase = 300 * 1024 * 1024

    // MARK: Packs

    static let packs: [LearningPack] = {
        let files = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        return files.compactMap { try? JSONDecoder().decode(LearningPack.self, from: Data(contentsOf: $0)) }.sorted { $0.title < $1.title }
    }()

    func isAdded(_ pack: LearningPack) -> Bool {
        let subject = try? find(SubjectRecord.fetchRequest(), pack.identifier("subject"))
        return subject != nil
    }

    /// Adds a pack as a subject with notes, cards and a quiz. Adding it again only fills in what is
    /// missing and never changes what the user edited or learned.
    @discardableResult
    func add(_ pack: LearningPack, perDay: Int, now: Date = Date()) throws -> SubjectRecord {
        let subject = try find(SubjectRecord.fetchRequest(), pack.identifier("subject")) ?? {
            let new = SubjectRecord(context: context)
            new.id = pack.identifier("subject")
            new.title = pack.title
            new.notes = pack.summary
            new.createdAt = now
            return new
        }()
        for (index, lesson) in pack.lessons.enumerated() where try find(NoteRecord.fetchRequest(), pack.identifier("lesson", index)) == nil {
            let note = NoteRecord(context: context)
            note.id = pack.identifier("lesson", index)
            note.title = lesson.title
            note.body = lesson.text + "\n\nSources\n" + pack.sources.map { "\($0.title): \($0.url)" }.joined(separator: "\n")
            note.tags = "lesson"
            note.createdAt = now
            note.updatedAt = now
            note.subject = subject
        }
        var added = 0
        for (index, item) in pack.cards.enumerated() where try find(CardRecord.fetchRequest(), pack.identifier("card", index)) == nil {
            makeCard(id: pack.identifier("card", index), item.front, item.back, subject: subject, index: added, perDay: perDay, now: now)
            added += 1
        }
        if try find(QuizRecord.fetchRequest(), pack.identifier("quiz")) == nil {
            let quiz = QuizRecord(context: context)
            quiz.id = pack.identifier("quiz")
            quiz.title = pack.title
            quiz.createdAt = now
            quiz.subject = subject
            for (index, item) in pack.quiz.enumerated() {
                let question = QuestionRecord(context: context)
                question.id = pack.identifier("question", index)
                question.position = Int16(index)
                question.prompt = item.prompt
                question.answer = item.answer
                question.wrongAnswers = item.wrong.joined(separator: "\n")
                question.quiz = quiz
            }
        }
        try context.saveOrRollback()
        return subject
    }

    // MARK: Decks

    /// Cards the user already has are skipped.
    func add(_ cards: [DeckImport.Card], named title: String, perDay: Int, now: Date = Date()) throws -> Int {
        guard !cards.isEmpty else { throw DeckError.empty }
        let subject = try MindStore(context: context).findOrMakeSubject(title)
        var existing = Set(try context.fetch(CardRecord.fetchRequest()).map(\.front)), added = 0
        for item in cards where existing.insert(item.front).inserted {
            makeCard(id: UUID(), item.front, item.back, subject: subject, index: added, perDay: perDay, now: now)
            added += 1
        }
        try context.saveOrRollback()
        return added
    }

    private func makeCard(id: UUID, _ front: String, _ back: String, subject: SubjectRecord, index: Int, perDay: Int, now: Date) {
        let card = CardRecord(context: context)
        card.id = id
        card.front = front
        card.back = back
        card.schedule = CardSchedule()
        card.createdAt = now
        card.dueAt = NewCards.dueDate(index: index, perDay: perDay, from: now)
        card.subject = subject
    }

    private func find<Record: NSManagedObject>(_ request: NSFetchRequest<Record>, _ id: UUID) throws -> Record? {
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    /// Reads an Anki package or a text file. Call it off the main thread.
    static func cards(in url: URL) throws -> [DeckImport.Card] {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 <= maximumFile else { throw DeckError.tooLarge }
        let data = try Data(contentsOf: url)
        let cards: [DeckImport.Card]
        if ["apkg", "colpkg"].contains(url.pathExtension.lowercased()) {
            cards = try ankiCards(data)
        } else {
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) else { throw DeckError.unreadable }
            cards = DeckImport.cards(fromText: text)
        }
        if cards.isEmpty { throw DeckError.empty }
        return cards
    }

    private static func ankiCards(_ data: Data) throws -> [DeckImport.Card] {
        let zip: ZipArchive
        do { zip = try ZipArchive(data: data) } catch { throw DeckError.unreadable }
        // The newest format is compressed in a way iOS cannot read. It also contains an old-style
        // file, which holds only a message, so that one must not be used.
        guard !zip.names.contains("collection.anki21b") else { throw DeckError.needsOlderFormat }
        for name in ["collection.anki21", "collection.anki2"] where zip.names.contains(name) {
            do {
                guard let database = try zip.file(name, maximumSize: maximumDatabase, inflate: inflate) else { continue }
                return try notes(in: database)
            } catch ZipArchive.ZipError.tooLarge {
                throw DeckError.tooLarge
            } catch is ZipArchive.ZipError {
                throw DeckError.unreadable
            }
        }
        throw DeckError.unreadable
    }

    private static func inflate(_ data: Data, size: Int) -> Data? {
        guard size > 0, !data.isEmpty else { return size == 0 ? Data() : nil }
        // One byte more than expected shows whether the content is longer than promised.
        var result = Data(count: size + 1)
        let written = result.withUnsafeMutableBytes { target in
            data.withUnsafeBytes { source in
                compression_decode_buffer(target.bindMemory(to: UInt8.self).baseAddress!, size + 1,
                                          source.bindMemory(to: UInt8.self).baseAddress!, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        return written == size ? result.prefix(size) : nil
    }

    private static func notes(in database: Data) throws -> [DeckImport.Card] {
        let file = URL.temporaryDirectory.appending(path: "deck-\(UUID().uuidString).sqlite")
        try database.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        var connection: OpaquePointer?
        defer { sqlite3_close(connection) }
        guard sqlite3_open_v2(file.path, &connection, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { throw DeckError.unreadable }
        // The file comes from someone else: ignore anything it defines besides plain tables.
        sqlite3_exec(connection, "PRAGMA trusted_schema = OFF", nil, nil, nil)

        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(connection, "SELECT flds FROM notes ORDER BY id", -1, &statement, nil) == SQLITE_OK else { throw DeckError.unreadable }
        var cards: [DeckImport.Card] = []
        while cards.count < DeckImport.maximumCards {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { break }
            guard step == SQLITE_ROW else { throw DeckError.unreadable }
            if let text = sqlite3_column_text(statement, 0) { cards += DeckImport.cards(fromAnkiFields: String(cString: text)) }
        }
        return Array(cards.prefix(DeckImport.maximumCards))
    }
}

extension MindStore {
    func findOrMakeSubject(_ title: String) throws -> SubjectRecord {
        let name = try GoalDraft(title: String(title.prefix(TaskDraft.maximumTitleLength))).validated().title
        let request = SubjectRecord.fetchRequest()
        request.predicate = NSPredicate(format: "title ==[c] %@", name)
        if let existing = try context.fetch(request).first { return existing }
        return try save(nil, title: name, notes: "")
    }
}

extension Error {
    var discoverMessage: String {
        switch self {
        case let error as DiscoverStore.DeckError:
            switch error {
            case .needsOlderFormat: "This deck uses Anki's newest format, which AnoLife can't read. In Anki, export it again with “Support older Anki versions” turned on."
            case .unreadable: "This file could not be read as a deck. Nothing was added."
            case .empty: "No text cards were found in this file. Decks made only of pictures or sound can't be used."
            case .tooLarge: "This deck is too large."
            }
        case let error as WebService.WebError:
            switch error {
            case .offline: "No internet connection. Try again when you're online."
            case .status(429): "Too many requests. Wait a few seconds and try again."
            case .status, .tooLarge: "The service didn't answer as expected. Try again later."
            }
        case let error as TriviaResponse.ServiceError:
            switch error {
            case .tooManyRequests: "Too many requests. Wait a few seconds and try again."
            case .notEnoughQuestions: "There aren't enough questions in this category. Choose another."
            case .unexpectedAnswer: "The service didn't answer as expected. Try again later."
            }
        default: mindMessage
        }
    }
}
