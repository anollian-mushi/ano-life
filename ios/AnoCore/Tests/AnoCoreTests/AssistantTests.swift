#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import AnoCore

final class AssistantTests: XCTestCase {
    func testOnlySafeAddressesAreAccepted() throws {
        let plain = try XCTUnwrap(AIConnection(server: " ai.example.com/ ", code: " 1|abc\n"))
        XCTAssertEqual(plain.server.absoluteString, "https://ai.example.com")
        XCTAssertEqual(plain.code, "1|abc")
        for (server, code) in [("http://ai.example.com", "a"), ("", "a"), ("https://", "a"), ("ai.example.com", " "), ("ai.example.com", "a b"),
                               ("ftp://ai.example.com", "a"), ("https://me:pw@ai.example.com", "a"), ("ai.example.com?x=1", "a")] {
            XCTAssertNil(AIConnection(server: server, code: code), server)
        }
    }

    func testRequests() throws {
        let connection = try XCTUnwrap(AIConnection(server: "https://example.com/ano/", code: "1|abc"))
        let models = connection.request("models", query: ["provider": "gemini"])
        XCTAssertEqual(models.url?.absoluteString, "https://example.com/ano/api/v1/ai/models?provider=gemini")
        XCTAssertEqual(models.httpMethod, "GET")
        XCTAssertEqual(models.value(forHTTPHeaderField: "Authorization"), "Bearer 1|abc")

        let question = AIGateway.Question(task: .planning, messages: [.init(.user, "Hi")], context: ["tasks": String(repeating: "x", count: 30_000)],
                                          provider: nil, model: "left over", allowFallback: true)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(question)) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["task", "messages", "context", "allow_fallback"], "A model needs its provider")
        XCTAssertEqual((json["context"] as? [String: String])?["tasks"]?.count, AIGateway.maximumAttachment)
        XCTAssertEqual(connection.request("chat", body: Data()).httpMethod, "POST")
    }

    func testLongConversationsAreShortened() {
        let long = (0..<50).map { AIMessage($0.isMultiple(of: 2) ? .user : .assistant, "\($0)") } + [.init(.user, "last")]
        let kept = AIMessage.recent(long)
        XCTAssertLessThanOrEqual(kept.count, 20)
        XCTAssertEqual(kept.first?.role, .user)
        XCTAssertEqual(kept.last?.content, "last")
        let big = AIMessage(.user, String(repeating: "x", count: 30_000))
        XCTAssertEqual(AIMessage.recent([big, .init(.assistant, "ok"), big]).count, 1)
        XCTAssertEqual(AIMessage.recent([.init(.user, "one")]).count, 1)
    }

    /// Answers copied from the running gateway.
    func testReadingTheGateway() throws {
        func read<Value: Decodable>(_ text: String) throws -> Value { try JSONDecoder().decode(Value.self, from: Data(text.utf8)) }
        let providers: AIGateway.Providers = try read(#"{"default":"openrouter","providers":[{"id":"gemini","name":"Google Gemini","is_configured":false,"accepts_personal":false,"default_model":"gemini-4-hydrogen"},{"id":"openrouter","name":"OpenRouter","is_configured":true,"accepts_personal":false,"default_model":"openrouter\/free"}]}"#)
        XCTAssertEqual(providers.chosen("gemini")?.id, "openrouter", "Not set up, so the default answers")
        XCTAssertEqual(providers.chosen(nil)?.defaultModel, "openrouter/free")
        let none: AIGateway.Providers = try read(#"{"default":null,"providers":[]}"#)
        XCTAssertNil(none.chosen(nil))
        let answer: AIGateway.Answer = try read(#"{"text":"Hi","is_cut":false,"provider":"gemini","model":"m","fallback_from":null,"usage":{"input_tokens":1,"output_tokens":2}}"#)
        XCTAssertEqual(answer.text, "Hi")
        let usage: AIGateway.Usage = try read(#"{"today":{"requests":2,"input_tokens":20,"output_tokens":14},"limits":{"requests":100,"tokens":200000}}"#)
        XCTAssertEqual(usage.today.tokens, 34)
        let refusal = #"{"error":{"code":"not_configured","message":"No AI provider is set up on the server yet.","providers":{}}}"#
        XCTAssertEqual(AIGateway.explanation(Data(refusal.utf8)), "No AI provider is set up on the server yet.")
        XCTAssertNil(AIGateway.explanation(Data("<html>".utf8)))
    }

    func testFlashcardsFromAnAnswer() {
        XCTAssertEqual(DeckImport.cards(fromText: "Capital of Tanzania?\tDodoma\nLargest lake?\tVictoria").count, 2)
    }
}
