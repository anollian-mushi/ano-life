import Foundation

/// Questions from the Open Trivia Database (CC BY-SA 4.0).
public struct TriviaResponse: Decodable, Sendable {
    public struct Question: Codable, Equatable, Sendable {
        public var category: String
        public var question: String
        public var correct: String
        public var incorrect: [String]

        enum CodingKeys: String, CodingKey {
            case category, question
            case correct = "correct_answer"
            case incorrect = "incorrect_answers"
        }

        /// The service sends every text percent-encoded.
        var decoded: Question {
            func plain(_ text: String) -> String { text.removingPercentEncoding ?? text }
            return Question(category: plain(category), question: plain(question), correct: plain(correct), incorrect: incorrect.map(plain))
        }

        public init(category: String, question: String, correct: String, incorrect: [String]) {
            self.category = category
            self.question = question
            self.correct = correct
            self.incorrect = incorrect
        }
    }

    public enum ServiceError: Error, Equatable {
        case tooManyRequests
        case notEnoughQuestions
        case unexpectedAnswer
    }

    private let code: Int
    private let results: [Question]

    enum CodingKeys: String, CodingKey {
        case code = "response_code"
        case results
    }

    public static func questions(from data: Data) throws -> [Question] {
        guard let response = try? JSONDecoder().decode(TriviaResponse.self, from: data) else { throw ServiceError.unexpectedAnswer }
        switch response.code {
        case 0: return response.results.map(\.decoded).filter { !$0.question.isEmpty && !$0.incorrect.isEmpty }
        case 1, 4: throw ServiceError.notEnoughQuestions
        case 5: throw ServiceError.tooManyRequests
        default: throw ServiceError.unexpectedAnswer
        }
    }

    public static func url(amount: Int, category: Int?) -> URL {
        var parts = URLComponents(string: "https://opentdb.com/api.php")!
        parts.queryItems = [URLQueryItem(name: "amount", value: "\(min(max(amount, 1), 50))"), URLQueryItem(name: "type", value: "multiple"),
                            URLQueryItem(name: "encode", value: "url3986")]
            + (category.map { [URLQueryItem(name: "category", value: "\($0)")] } ?? [])
        return parts.url!
    }
}

/// Wikipedia's daily page: the featured article and what happened on this day (CC BY-SA 4.0).
public struct WikipediaDay: Codable, Equatable, Sendable {
    public struct Article: Codable, Equatable, Sendable {
        public var title: String
        public var description: String
        public var extract: String
        public var url: URL
    }

    public struct Event: Codable, Equatable, Identifiable, Sendable {
        public var year: Int
        public var text: String
        public var url: URL?
        public var id: String { "\(year) \(text)" }
    }

    public var article: Article?
    public var events: [Event]

    /// Takes only what is needed, and only links that lead to Wikipedia.
    public init?(data: Data) {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        func link(_ page: [String: Any]) -> URL? {
            let urls = page["content_urls"] as? [String: Any]
            let mobile = urls?["mobile"] as? [String: Any], desktop = urls?["desktop"] as? [String: Any]
            guard let text = (mobile?["page"] ?? desktop?["page"]) as? String, let url = URL(string: text), url.scheme == "https",
                  url.host?.hasSuffix(".wikipedia.org") == true else { return nil }
            return url
        }
        func title(_ page: [String: Any]) -> String {
            ((page["titles"] as? [String: Any])?["normalized"] as? String) ?? (page["title"] as? String ?? "").replacingOccurrences(of: "_", with: " ")
        }
        if let page = root["tfa"] as? [String: Any], let extract = page["extract"] as? String, let url = link(page) {
            article = Article(title: title(page), description: page["description"] as? String ?? "", extract: extract, url: url)
        }
        events = (root["onthisday"] as? [[String: Any]] ?? []).compactMap { item in
            guard let year = item["year"] as? Int, let text = item["text"] as? String else { return nil }
            return Event(year: year, text: text, url: (item["pages"] as? [[String: Any]])?.first.flatMap(link))
        }
        if article == nil && events.isEmpty { return nil }
    }

    public static func url(for date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> URL {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        func pad(_ value: Int?) -> String { (value ?? 1) < 10 ? "0\(value ?? 1)" : "\(value ?? 1)" }
        return URL(string: "https://en.wikipedia.org/api/rest_v1/feed/featured/\(parts.year ?? 2026)/\(pad(parts.month))/\(pad(parts.day))")!
    }
}
