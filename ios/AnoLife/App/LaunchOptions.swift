import AnoCore
import Foundation

/// UI tests point the app at a throwaway store so they never touch real data.
/// Release builds ignore these arguments entirely.
enum LaunchOptions {
    static func storeLocation() -> PersistenceController.Location {
        #if DEBUG
        let defaults = UserDefaults.standard
        if let name = defaults.string(forKey: "uiTestStore") {
            let url = URL.temporaryDirectory.appending(path: "\(name).sqlite")
            return .file(url)
        }
        #endif
        return .standard
    }

    #if DEBUG
    /// Answers given by a UI test, so tests need neither a key nor the internet.
    static let testCinema: (WebService, TMDBCredential?)? = {
        guard let text = ProcessInfo.processInfo.environment["uiTestCinema"],
              let answers = try? JSONDecoder().decode([String: String].self, from: Data(text.utf8)) else { return nil }
        let service = WebService(load: { request in
            guard let url = request.url else { throw URLError(.badURL) }
            let answer = answers[url.path]
            let response = HTTPURLResponse(url: url, statusCode: answer == nil ? 404 : 200, httpVersion: nil, headerFields: nil)
            return (Data((answer ?? "").utf8), response ?? URLResponse())
        })
        return (service, TMDBCredential(String(repeating: "0", count: 32)))
    }()
    #endif
}
