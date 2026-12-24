import Foundation

/// Fetches public information without sending anything about the user. Only AnoAI sends what the
/// user asks, to the user's own server.
struct WebService: Sendable {
    enum WebError: Error {
        case offline
        case status(Int)
        case tooLarge
    }

    static let maximumSize = 10 * 1024 * 1024

    var load: @Sendable (URLRequest) async throws -> (Data, URLResponse) = { try await session.data(for: $0) }

    /// No cookies and no shared cache, so requests cannot be linked to each other.
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.timeoutIntervalForRequest = 20
        configuration.httpAdditionalHeaders = ["User-Agent": "AnoLife", "Accept": "application/json"]
        return URLSession(configuration: configuration)
    }()

    func get(_ url: URL, headers: [String: String] = [:]) async throws -> Data {
        var request = URLRequest(url: url)
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        let (data, status) = try await send(request)
        guard status == 200 else { throw WebError.status(status) }
        return data
    }

    /// Any answer from the server counts, including refusals.
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        let data: Data, response: URLResponse
        do {
            (data, response) = try await load(request)
        } catch let error as URLError where error.code != .cancelled {
            throw WebError.offline
        }
        guard data.count <= Self.maximumSize else { throw WebError.tooLarge }
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 200)
    }
}

/// A small file kept for use without internet.
struct OfflineCopy<Value: Codable> {
    let name: String
    var directory = URL.cachesDirectory

    private var url: URL { directory.appending(path: "\(name).json") }

    func save(_ value: Value) {
        if let data = try? JSONEncoder().encode(value) { try? data.write(to: url, options: .atomic) }
    }

    func remove() { try? FileManager.default.removeItem(at: url) }

    func load() -> Value? { (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Value.self, from: $0) } }
}
