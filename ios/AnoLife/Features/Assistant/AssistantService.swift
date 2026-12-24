import AnoCore
import CoreData
import Foundation

/// The gateway's address and access code, kept in the keychain and never in backups.
enum AssistantConnection {
    private static let storage = KeychainStorage(group: nil, service: "com.anodomino.anolife.assistant")
    private static let name = "connection"

    static var current: AIConnection? {
        #if DEBUG
        if let test = LaunchOptions.testAssistant { return test.1 }
        #endif
        return storage.read(name).flatMap { try? JSONDecoder().decode(AIConnection.self, from: $0) }
    }

    static func set(_ connection: AIConnection?) throws {
        if let connection {
            try storage.write(JSONEncoder().encode(connection), for: name)
        } else {
            storage.remove(name)
        }
    }
}

struct AssistantService {
    enum ServiceError: Error {
        case notConnected
        /// The code was refused.
        case badCode
        /// The gateway's own explanation.
        case refused(String)
        case unreadable
    }

    var web: WebService
    var connection: AIConnection?

    init(web: WebService? = nil, connection: AIConnection? = AssistantConnection.current) {
        #if DEBUG
        self.web = web ?? LaunchOptions.testAssistant?.0 ?? WebService()
        #else
        self.web = web ?? WebService()
        #endif
        self.connection = connection
    }

    func ask(_ question: AIGateway.Question) async throws -> AIGateway.Answer { try await call("chat", body: JSONEncoder().encode(question)) }
    func providers() async throws -> AIGateway.Providers { try await call("providers") }
    func models(_ provider: String) async throws -> [AIGateway.Model] { (try await call("models", query: ["provider": provider]) as AIGateway.Models).models }
    func usage() async throws -> AIGateway.Usage { try await call("usage") }

    private func call<Value: Decodable>(_ path: String, query: [String: String] = [:], body: Data? = nil) async throws -> Value {
        guard let connection else { throw ServiceError.notConnected }
        let (data, status) = try await web.send(connection.request(path, query: query, body: body))
        switch status {
        case 200: break
        case 401, 403: throw ServiceError.badCode
        case 404: throw ServiceError.unreadable
        default:
            if let explanation = AIGateway.explanation(data) { throw ServiceError.refused(explanation) }
            throw status == 429 ? ServiceError.refused("Too many questions at once. Wait a minute and try again.") : WebService.WebError.status(status)
        }
        guard let value = try? JSONDecoder().decode(Value.self, from: data) else { throw ServiceError.unreadable }
        return value
    }
}

extension Error {
    var assistantMessage: String {
        switch self {
        case let error as AssistantService.ServiceError:
            switch error {
            case .notConnected: "AnoAI is not connected yet."
            case .badCode: "Your server did not accept the access code. It may have expired."
            case .refused(let explanation): explanation
            case .unreadable: "This address does not answer like an AnoAI server."
            }
        case let error as WebService.WebError:
            switch error {
            case .offline: "Your server can't be reached. Check your internet connection. The rest of AnoLife works without it."
            case .status(let status): "Your server has a problem (\(status))."
            case .tooLarge: "Your server's answer was too long."
            }
        default: localizedDescription
        }
    }
}

/// Turns the user's own data into the short text that a question may carry. Nothing is attached
/// unless the user switched it on, and the screen shows exactly this text.
struct AssistantContext {
    let context: NSManagedObjectContext

    func plans(now: Date = Date()) throws -> [String: String] {
        let horizon = now.addingTimeInterval(7 * 86_400)
        let tasks = TaskOrdering.sorted(try context.fetch(TaskRecord.fetchRequest()).filter { !$0.isCompleted }).prefix(40).map { task in
            "- \(task.title)" + (task.dueDate.map { ", due \(day($0))" } ?? "")
        }
        let activities = try context.fetch(ActivityRecord.fetchRequest())
            .filter { !$0.isCompleted && ($0.endAt ?? .distantPast) > now && ($0.startAt ?? .distantFuture) < horizon }
            .sorted { ($0.startAt ?? now) < ($1.startAt ?? now) }.prefix(40).map { item in
                "- \(item.title), \(moment(item.startAt)) to \(moment(item.endAt))"
            }
        let goals = try context.fetch(GoalRecord.fetchRequest()).filter { !$0.isCompleted }.prefix(20).map { goal in
            "- \(goal.title)" + (goal.targetDate.map { ", by \(day($0))" } ?? "")
        }
        return ["tasks": "Today is \(moment(now)).\n" + tasks.joined(separator: "\n"), "activities": activities.joined(separator: "\n"),
                "goals": goals.joined(separator: "\n")].filter { !$0.value.isEmpty }
    }

    func note(_ note: NoteRecord) -> [String: String] { ["note": "\(note.title)\n\n\(note.body)"] }

    /// Totals only: no single payments, no names of people.
    func money(currency: String, now: Date = Date()) throws -> [String: String] {
        let entries = try context.fetch(TransactionRecord.fetchRequest()).map(\.entry)
        let months = (0..<3).compactMap { Calendar.current.date(byAdding: .month, value: -$0, to: now) }
        let text = months.map { month -> String in
            let report = MoneyReport(entries: entries, currency: currency, period: Calendar.current.dateInterval(of: .month, for: month))
            let categories = report.expensesByCategory.prefix(12).map { "  - \($0.category.isEmpty ? "No category" : $0.category): \(amount($0.amount, currency))" }
            return (["\(month.formatted(.dateTime.month(.wide).year())): income \(amount(report.income, currency)), expenses \(amount(report.expenses, currency))"] + categories)
                .joined(separator: "\n")
        }
        return ["money": text.joined(separator: "\n")]
    }

    private func amount(_ value: Decimal, _ currency: String) -> String { value.money(currency) }
    private func day(_ date: Date) -> String { date.formatted(.dateTime.weekday().day().month()) }
    private func moment(_ date: Date?) -> String { (date ?? .now).formatted(.dateTime.weekday().day().month().hour().minute()) }
}
