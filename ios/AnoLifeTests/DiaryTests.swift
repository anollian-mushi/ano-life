import AnoCore
import CoreData
import UIKit
import XCTest
@testable import AnoLife

final class DiaryTests: XCTestCase {
    private var directory: URL!
    private var files: DiaryFiles!
    private var controller: PersistenceController!
    private var store: DiaryStore!

    override func setUpWithError() throws {
        directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        files = DiaryFiles(directory: directory.appending(path: "diary", directoryHint: .isDirectory))
        controller = try PersistenceController(location: .inMemory)
        store = DiaryStore(context: controller.container.viewContext, files: files)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: directory) }

    private func addFile(_ kind: DiaryMediaKind, _ fileExtension: String, _ data: Data) throws -> DiaryAttachment {
        let new = DiaryAttachment(id: UUID(), kind: kind, fileExtension: fileExtension, duration: 3)
        try files.write(data, as: new.fileName)
        return new
    }

    func testAnEntryNeedsOnlyOneThing() throws {
        XCTAssertThrowsError(try store.save(nil, .init(text: "  ", prompt: "A question?")))
        XCTAssertEqual(try store.save(nil, .init(prompt: "A question?", mood: .good)).prompt, "", "No question without an answer")
        XCTAssertEqual(try store.save(nil, .init(text: " Yes \n", prompt: "A question?")).text, "Yes")
    }

    func testFilesFollowTheEntry() throws {
        let one = try addFile(.photo, "jpg", Data([1])), two = try addFile(.audio, "m4a", Data([2]))
        var draft = DiaryStore.Draft(media: [one, two])
        let entry = try store.save(nil, draft)
        XCTAssertEqual(DiaryStore.draft(of: entry).media, [one, two])
        draft.media = [two]
        try store.save(entry, draft)
        XCTAssertFalse(files.has(one.fileName))
        XCTAssertTrue(files.has(two.fileName))
        try store.delete(entry)
        XCTAssertFalse(files.has(two.fileName))
        XCTAssertEqual(try controller.container.viewContext.count(for: DiaryMediaRecord.fetchRequest()), 0)
    }

    func testPhotosAreMadeSmaller() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let big = UIGraphicsImageRenderer(size: CGSize(width: 4000, height: 3000), format: format).pngData { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4000, height: 3000))
        }
        try files.savePhoto(big, as: "p.jpg")
        let saved = try XCTUnwrap(UIImage(contentsOfFile: files.url("p.jpg").path))
        XCTAssertEqual(max(saved.size.width, saved.size.height), CGFloat(DiaryFiles.maximumPhotoSide))
        XCTAssertThrowsError(try files.savePhoto(Data([1, 2, 3]), as: "bad.jpg"))
    }

    func testQuestionsAboutTheUsersOwnDay() throws {
        let context = controller.container.viewContext
        let tasks = TaskStore(context: context)
        try tasks.toggleCompletion(tasks.create(TaskDraft(title: "One")))
        try CinemaStore(context: context).addViewing(Movie(id: 1, title: "Two Rivers"), on: Date())
        let day = try store.today()
        XCTAssertEqual(day.tasksDone, 1)
        XCTAssertEqual(day.movie, "Two Rivers")
        XCTAssertFalse(day.prayed)
    }

    /// Few rounds, because only the format is tested here.
    private func backup() -> MediaBackup { MediaBackup(files: files, rounds: 1000) }

    func testMediaBackupCopiesOnlyWhatIsNew() throws {
        let folder = directory.appending(path: "cloud", directoryHint: .isDirectory)
        let one = try addFile(.photo, "jpg", Data("one".utf8)).fileName
        XCTAssertEqual(try backup().save([one], to: folder, password: nil), .init(copied: 1))
        let two = try addFile(.audio, "m4a", Data("two".utf8)).fileName
        XCTAssertEqual(try backup().save([one, two, "gone.jpg"], to: folder, password: nil), .init(copied: 1, alreadyThere: 1, missing: 1))

        files.remove([one, two])
        XCTAssertEqual(try backup().restore([one, two, "gone.jpg"], from: folder, password: nil), .init(copied: 2, missing: 1))
        XCTAssertEqual(try Data(contentsOf: files.url(one)), Data("one".utf8))
        XCTAssertEqual(try backup().restore([one], from: folder, password: nil), .init(alreadyThere: 1))
        // The media folder itself works as well.
        files.remove([one])
        XCTAssertEqual(try backup().restore([one], from: folder.appending(path: MediaBackup.folderName), password: nil).copied, 1)
    }

    func testLockedMediaBackup() throws {
        let folder = directory.appending(path: "cloud", directoryHint: .isDirectory), media = folder.appending(path: MediaBackup.folderName)
        // More than two pieces, and one that ends exactly at a piece.
        let long = Data((0..<(9 * 1024 * 1024)).map { UInt8(truncatingIfNeeded: $0 &* 31) }), exact = Data(count: 4 * 1024 * 1024)
        let names = try [addFile(.video, "mov", long), addFile(.photo, "jpg", exact), addFile(.audio, "m4a", Data("Secret words".utf8))].map(\.fileName)
        XCTAssertEqual(try backup().save(names, to: folder, password: nil).copied, 3)
        XCTAssertEqual(try backup().save(names, to: folder, password: "correct horse").copied, 3)
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: media.path)), Set(names.map { "\($0).anolocked" }), "No readable copy is left")
        XCTAssertNil(try Data(contentsOf: media.appending(path: "\(names[2]).anolocked")).range(of: Data("Secret".utf8)))

        files.remove(names)
        for wrong in [nil, "wrong"] {
            XCTAssertThrowsError(try backup().restore(names, from: folder, password: wrong)) {
                guard case MediaBackup.MediaError.wrongPassword = $0 else { return XCTFail("\($0)") }
            }
        }
        XCTAssertEqual(try backup().restore(names, from: folder, password: "correct horse").copied, 3)
        XCTAssertEqual(try Data(contentsOf: files.url(names[0])), long)
        XCTAssertEqual(try Data(contentsOf: files.url(names[1])), exact)

        // A file that was cut short, or put in the place of another, is refused.
        files.remove(names)
        let first = media.appending(path: "\(names[0]).anolocked"), data = try Data(contentsOf: first)
        let piece = 4 * 1024 * 1024 + 28 + 4
        try data.prefix(29 + 2 * piece).write(to: first)
        XCTAssertThrowsError(try backup().restore([names[0]], from: folder, password: "correct horse"))
        XCTAssertFalse(files.has(names[0]))
        try data.write(to: media.appending(path: "\(names[2]).anolocked"))
        XCTAssertThrowsError(try backup().restore([names[2]], from: folder, password: "correct horse"))
    }
}
