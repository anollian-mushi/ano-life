import AnoCore
import CoreData
import UIKit

/// UI tests point the app at a throwaway store so they never touch real data.
/// Release builds ignore these arguments entirely.
enum LaunchOptions {
    static func storeLocation() -> PersistenceController.Location {
        #if DEBUG
        let defaults = UserDefaults.standard
        if let name = defaults.string(forKey: "uiTestStore") {
            // Lists saved by the test before would hide this one's answers.
            CinemaCache.clear()
            let url = URL.temporaryDirectory.appending(path: "\(name).sqlite")
            return .file(url)
        }
        #endif
        return .standard
    }

    #if DEBUG
    /// Answers given by a UI test, so tests need neither a key nor the internet.
    static let testCinema = testWeb.map { ($0, TMDBCredential(String(repeating: "0", count: 32))) }

    static let testAssistant = testWeb.flatMap { web in AIConnection(server: "example.com", code: "test").map { (web, $0) } }

    /// A UI test cannot choose a file, so it asks for a small PDF.
    @MainActor
    static func addTestBook(to context: NSManagedObjectContext) {
        guard let title = ProcessInfo.processInfo.environment["uiTestBook"], (try? context.count(for: BookRecord.fetchRequest())) == 0 else { return }
        let page = CGRect(x: 0, y: 0, width: 420, height: 595), source = URL.temporaryDirectory.appending(path: "\(title).pdf")
        let text = "Every living cell needs energy. Cells do not keep large amounts of it; they make it again and again, many times a day.\n\nBreathing brings the oxygen that takes the electrons at the end. This is why a runner breathes faster."
        try? UIGraphicsPDFRenderer(bounds: page).writePDF(to: source) { pdf in
            for number in 1...12 {
                pdf.beginPage()
                "\(number). How cells store energy".draw(in: CGRect(x: 40, y: 50, width: 340, height: 30), withAttributes: [.font: UIFont(name: "Georgia-Bold", size: 20) as Any])
                text.draw(in: CGRect(x: 40, y: 95, width: 340, height: 440), withAttributes: [.font: UIFont(name: "Georgia", size: 17) as Any])
            }
        }
        if let copy = try? BookStore.copy(source, to: .books) { _ = try? BookStore(context: context).add(copy.id, title: title, pages: copy.pages) }
    }

    static let testWeb: WebService? = {
        guard let text = ProcessInfo.processInfo.environment["uiTestAnswers"],
              let answers = try? JSONDecoder().decode([String: String].self, from: Data(text.utf8)) else { return nil }
        return WebService(load: { request in
            guard let url = request.url else { throw URLError(.badURL) }
            let answer = answers[url.path]
            let response = HTTPURLResponse(url: url, statusCode: answer == nil ? 404 : 200, httpVersion: nil, headerFields: nil)
            return (Data((answer ?? "").utf8), response ?? URLResponse())
        })
    }()
    #endif
}
