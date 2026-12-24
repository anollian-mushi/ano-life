import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// What the user wants help with. The names match the gateway's `Task` (backend/app/AI/Task.php).
public enum AITask: String, CaseIterable, Codable, Identifiable, Sendable {
    case general, planning, learning, summary, flashcards, finance, movies

    public var id: String { rawValue }

    /// What the user can choose to attach. The gateway refuses anything else.
    public enum Attachment: Sendable {
        case none, plans, note, money
    }

    public var attachment: Attachment {
        switch self {
        case .general, .movies: .none
        case .planning: .plans
        case .learning, .summary, .flashcards: .note
        case .finance: .money
        }
    }
}

public struct AIMessage: Codable, Equatable, Sendable {
    public enum Role: String, Codable, Sendable { case user, assistant }

    public var role: Role
    public var content: String

    public init(_ role: Role, _ content: String) { (self.role, self.content) = (role, content) }

    /// The most recent part that the gateway accepts, starting with something the user said.
    public static func recent(_ messages: [AIMessage], maximumCount: Int = 20, maximumLength: Int = 50_000) -> [AIMessage] {
        var kept: [AIMessage] = [], length = 0
        for message in messages.reversed() {
            length += message.content.unicodeScalars.count
            guard kept.isEmpty || (kept.count < maximumCount && length <= maximumLength) else { break }
            kept.insert(message, at: 0)
        }
        return Array(kept.drop { $0.role == .assistant })
    }
}

/// Where the user's own gateway is, and the code that opens it.
public struct AIConnection: Codable, Equatable, Sendable {
    public let server: URL
    public let code: String

    /// Nil unless the address is an https one, because the code and questions travel to it.
    public init?(server text: String, code: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines), code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        let full = text.contains("://") ? text : "https://\(text)"
        guard var parts = URLComponents(string: full), parts.scheme?.lowercased() == "https", let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.query == nil, parts.fragment == nil,
              !code.isEmpty, code.unicodeScalars.allSatisfy({ $0.isASCII && $0.value > 32 }) else { return nil }
        parts.scheme = "https"
        while parts.path.hasSuffix("/") { parts.path.removeLast() }
        guard let url = parts.url else { return nil }
        (server, self.code) = (url, code)
    }

    public func request(_ path: String, query: [String: String] = [:], body: Data? = nil) -> URLRequest {
        var url = server.appendingPathComponent("api/v1/ai/\(path)")
        if !query.isEmpty, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            parts.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
            url = parts.url ?? url
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(code)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            // The gateway may try two providers, 45 seconds each.
            request.timeoutInterval = 100
        }
        return request
    }
}

public enum AIGateway {
    /// Longer attachments are shortened; the gateway takes no more.
    public static let maximumAttachment = 20_000

    public struct Question: Encodable, Equatable, Sendable {
        public var task: AITask
        public var messages: [AIMessage]
        public var context: [String: String]?
        public var provider: String?
        public var model: String?
        public var allowFallback: Bool

        enum CodingKeys: String, CodingKey {
            case task, messages, context, provider, model
            case allowFallback = "allow_fallback"
        }

        public init(task: AITask, messages: [AIMessage], context: [String: String] = [:], provider: String?, model: String?, allowFallback: Bool) {
            self.task = task
            self.messages = messages
            // Swift would write an empty dictionary as {}, which the gateway also reads as nothing.
            self.context = context.isEmpty ? nil : context.mapValues { String($0.prefix(AIGateway.maximumAttachment)) }
            (self.provider, self.model, self.allowFallback) = (provider, provider == nil ? nil : model, allowFallback)
        }
    }

    public struct Answer: Decodable, Equatable, Sendable {
        public var text: String
        public var isCut: Bool
        public var provider: String
        public var model: String
        public var fallbackFrom: String?

        enum CodingKeys: String, CodingKey {
            case text, provider, model
            case isCut = "is_cut", fallbackFrom = "fallback_from"
        }
    }

    public struct Provider: Codable, Equatable, Identifiable, Sendable {
        public var id: String
        public var name: String
        public var isConfigured: Bool
        /// Whether the gateway passes on attached personal information.
        public var acceptsPersonal: Bool
        public var defaultModel: String

        enum CodingKeys: String, CodingKey {
            case id, name
            case isConfigured = "is_configured", acceptsPersonal = "accepts_personal", defaultModel = "default_model"
        }
    }

    public struct Providers: Codable, Equatable, Sendable {
        public var `default`: String?
        public var providers: [Provider]

        /// The one that will answer.
        public func chosen(_ id: String?) -> Provider? {
            providers.first { $0.id == id && $0.isConfigured } ?? providers.first { $0.id == `default` }
        }
    }

    public struct Model: Decodable, Equatable, Identifiable, Sendable {
        public var id: String
        public var name: String
        public var isFree: Bool?

        enum CodingKeys: String, CodingKey {
            case id, name
            case isFree = "is_free"
        }
    }

    public struct Models: Decodable, Equatable, Sendable { public var models: [Model] }

    public struct Usage: Decodable, Equatable, Sendable {
        public struct Today: Decodable, Equatable, Sendable {
            public var requests: Int
            public var inputTokens: Int
            public var outputTokens: Int
            public var tokens: Int { inputTokens + outputTokens }

            enum CodingKeys: String, CodingKey {
                case requests
                case inputTokens = "input_tokens", outputTokens = "output_tokens"
            }
        }

        public struct Limits: Decodable, Equatable, Sendable {
            public var requests: Int
            public var tokens: Int
        }

        public var today: Today
        public var limits: Limits
    }

    /// The gateway's own words for the user, when it sent any.
    public static func explanation(_ data: Data) -> String? {
        struct Refusal: Decodable {
            struct Details: Decodable { var message: String }
            var error: Details
        }
        return (try? JSONDecoder().decode(Refusal.self, from: data))?.error.message
    }
}
