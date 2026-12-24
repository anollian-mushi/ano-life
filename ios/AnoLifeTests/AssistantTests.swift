import AnoCore
import CoreData
import XCTest
@testable import AnoLife

@MainActor
final class AssistantTests: XCTestCase {
    private var controller: PersistenceController!
    private var context: NSManagedObjectContext { controller.container.viewContext }

    override func setUp() async throws { controller = try PersistenceController(location: .inMemory) }

    private func service(_ status: Int, _ body: String) -> AssistantService {
        AssistantService(web: WebService(load: { request in
            let url = request.url!
            return (Data(body.utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }), connection: AIConnection(server: "example.com", code: "x"))
    }

    func testProblemsAreExplained() async {
        for (status, body, expected) in [
            (401, "{}", "did not accept the access code"),
            (502, #"{"error":{"message":"Google Gemini has reached its limit for now."}}"#, "Gemini has reached its limit"),
            (200, "<html>", "does not answer like an AnoAI server"),
            (429, "{}", "Wait a minute"),
        ] {
            do {
                _ = try await service(status, body).providers()
                XCTFail("No error")
            } catch { XCTAssertTrue(error.assistantMessage.contains(expected), error.assistantMessage) }
        }
    }

    /// Only totals may leave the phone: no descriptions of single payments and no names.
    func testMoneyIsSentAsTotalsOnly() throws {
        let money = MoneyStore(context: context)
        try money.save(nil, kind: .expense, amount: 5000, currency: "TZS", category: "Food", notes: "Secret dinner", date: Date())
        try money.save(nil, direction: .lent, person: "Asha", amount: 61234, currency: "TZS", startedAt: Date(), dueAt: nil,
                       interest: .none, remindDaysBefore: nil, affectsBalance: false, notes: "")
        let sent = try AssistantContext(context: context).money(currency: "TZS")
        XCTAssertEqual(Array(sent.keys), ["money"])
        let text = try XCTUnwrap(sent["money"])
        XCTAssertTrue(text.contains("Food") && text.contains("5,000"), text)
        for secret in ["Secret", "Asha", "61"] { XCTAssertFalse(text.contains(secret), text) }
    }

    func testPlansLeaveOutWhatIsDone() throws {
        let tasks = TaskStore(context: context)
        try tasks.create(TaskDraft(title: "Open one", notes: "private detail"))
        try tasks.toggleCompletion(tasks.create(TaskDraft(title: "Done one")))
        let sent = try AssistantContext(context: context).plans()
        XCTAssertEqual(Set(sent.keys), ["tasks"])
        XCTAssertTrue(sent["tasks"]?.contains("Open one") ?? false)
        XCTAssertFalse(sent["tasks"]?.contains("Done one") ?? true)
        XCTAssertFalse(sent["tasks"]?.contains("private detail") ?? true)
    }
}
