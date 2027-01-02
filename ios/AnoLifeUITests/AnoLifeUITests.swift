import XCTest

final class AnoLifeUITests: XCTestCase {
    private let storeName = "uitest-\(UUID().uuidString)"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestStore", storeName]
        app.launch()
        return app
    }

    private func openTasks(_ app: XCUIApplication) {
        app.buttons["tab-AnoDay"].tap()
        app.segmentedControls.buttons["Tasks"].tap()
    }

    /// Types and checks the result, because a busy simulator can drop letters.
    private func type(_ text: String, into field: XCUIElement) {
        for _ in 0..<3 {
            // The right edge, so that the cursor lands after any text that is already there.
            // On a busy machine the cursor can take a while, or a tap gets lost. Without a cursor typing still fails.
            for _ in 0..<3 {
                field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
                let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == true"), object: field)
                if XCTWaiter.wait(for: [focused], timeout: 5) == .completed { break }
            }
            field.typeText(text)
            // The new value can take a moment to arrive.
            let arrived = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", text), object: field)
            if XCTWaiter.wait(for: [arrived], timeout: 5) == .completed { return }
            let typed = field.value as? String ?? ""
            // On a very slow machine the answer comes after the waiting has ended.
            if typed == text { return }
            let entered = typed == field.placeholderValue ? 0 : typed.count
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: entered))
        }
        XCTFail("Could not type \(text)")
    }

    private func attachScreenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testEveryTabOpens() {
        let app = launch()
        for (tab, title) in [("AnoDay", "AnoDay"), ("AnoFunds", "AnoFunds"), ("AnoMind", "AnoMind"),
                             ("AnoCinema", "AnoCinema"), ("Home", "AnoLife")] {
            app.buttons["tab-\(tab)"].tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "\(tab) did not open")
        }
    }

    func testTaskSurvivesRestart() {
        var app = launch()
        openTasks(app)
        app.buttons["Add task"].tap()
        let field = app.textFields["taskTitle"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        type("Water the plants", into: field)
        app.buttons["Save"].tap()
        // The row is a button, so its title is the button's label, not a separate text element.
        XCTAssertTrue(app.buttons["Water the plants"].waitForExistence(timeout: 5))
        attachScreenshot(app, "my-day")

        app.terminate()
        app = launch()
        XCTAssertTrue(app.staticTexts["Water the plants"].waitForExistence(timeout: 5), "Missing on Home")
        attachScreenshot(app, "home")
        openTasks(app)
        XCTAssertTrue(app.buttons["Water the plants"].waitForExistence(timeout: 5), "Missing on AnoDay")
    }

    /// How much blue there is in one point of the screen, from 0 to 255.
    private func blue(_ app: XCUIApplication, _ x: Double, _ y: Double) -> Int {
        guard let image = app.screenshot().image.cgImage else { return -1 }
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        let width = CGFloat(image.width), height = CGFloat(image.height)
        context?.draw(image, in: CGRect(x: -width * x, y: -height * (1 - y), width: width, height: height))
        return Int(pixel[2])
    }

    func testReadingAndMarkingABook() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestStore", storeName]
        app.launchEnvironment = ["uiTestBook": "Biology, chapter 3"]
        app.launch()
        app.buttons["tab-AnoMind"].tap()
        let books = app.buttons["Books"]
        for _ in 0..<3 where !books.isHittable { app.swipeUp() }
        books.tap()
        let cover = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Biology, chapter 3'")).firstMatch
        XCTAssertTrue(cover.waitForExistence(timeout: 10))
        cover.tap()
        XCTAssertTrue(app.staticTexts["1 of 12"].waitForExistence(timeout: 10))

        // Holding a word selects it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.32)).press(forDuration: 1.2)
        let yellow = app.buttons["Highlight in yellow"]
        XCTAssertTrue(yellow.waitForExistence(timeout: 5), "The menu for selected words")
        attachScreenshot(app, "book-select")
        yellow.tap()
        XCTAssertTrue(yellow.waitForNonExistence(timeout: 5))
        app.buttons["Bookmark this page"].tap()
        XCTAssertTrue(app.buttons["Remove the bookmark"].waitForExistence(timeout: 5))

        app.buttons["Pen"].tap()
        XCTAssertFalse(app.buttons["Undo"].isEnabled)
        func draw(_ from: CGVector, _ to: CGVector) { app.coordinate(withNormalizedOffset: from).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: to)) }
        draw(CGVector(dx: 0.2, dy: 0.45), CGVector(dx: 0.8, dy: 0.5))
        XCTAssertTrue(app.buttons["Undo"].isEnabled, "The stroke is kept")
        app.buttons["Marker"].tap()
        draw(CGVector(dx: 0.15, dy: 0.4), CGVector(dx: 0.8, dy: 0.4))
        attachScreenshot(app, "book-draw")
        XCTAssertLessThan(blue(app, 0.5, 0.4), 225, "The marker is yellow on the page")
        XCTAssertGreaterThan(blue(app, 0.5, 0.6), 245, "The page is white elsewhere")
        app.buttons["Eraser"].tap()
        for y in [0.4, 0.475] { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)).tap() }
        attachScreenshot(app, "book-eraser")
        app.buttons["Pen"].tap()
        XCTAssertFalse(app.buttons["Undo"].isEnabled, "Both strokes are gone")
        XCTAssertGreaterThan(blue(app, 0.5, 0.4), 245, "Nothing is left of it on the page")
        attachScreenshot(app, "book-erased")

        app.buttons["My marks"].tap()
        XCTAssertTrue(app.buttons["Make a note of all marks"].waitForExistence(timeout: 5))
        attachScreenshot(app, "book-marks")
        app.buttons["Make a note of all marks"].tap()
        XCTAssertTrue(app.buttons["The note is in AnoMind"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()

        app.buttons["Read"].tap()
        app.swipeUp()
        app.swipeUp()
        let moved = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH 'of 12' AND NOT label BEGINSWITH '1 of'")).firstMatch
        XCTAssertTrue(moved.waitForExistence(timeout: 5))
        app.buttons["Close the book"].tap()
        XCTAssertTrue(app.staticTexts["Continue reading"].waitForExistence(timeout: 5) || app.buttons.matching(NSPredicate(format: "label CONTAINS 'Continue reading'")).firstMatch.exists)
        attachScreenshot(app, "books")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Continue reading'")).firstMatch.tap()
        XCTAssertTrue(moved.waitForExistence(timeout: 10), "It opens where you stopped")
    }

    func testHidingAQuoteAndJoiningCategories() {
        let app = launch()
        let quote = app.descendants(matching: .any)["quote"].firstMatch
        XCTAssertTrue(quote.waitForExistence(timeout: 10))
        let first = quote.label
        let hide = app.buttons["Never show it again"]
        // Just after the simulator has started, a press can get lost.
        for _ in 0..<3 where !hide.exists {
            quote.press(forDuration: 1.3)
            _ = hide.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(hide.exists, "Holding the quote opens its menu")
        attachScreenshot(app, "quote-menu")
        // On a slow machine a tap can count as dragging, and the menu stays.
        for _ in 0..<3 where hide.exists {
            hide.tap()
            _ = hide.waitForNonExistence(timeout: 4)
        }
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", first), object: quote)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed, "Another quote takes its place")

        openTasks(app)
        for (title, category) in [("Paint the door", "Home"), ("Call the bank", "Work")] {
            app.buttons["Add task"].tap()
            let field = app.textFields["taskTitle"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            type(title, into: field)
            // The field is behind the keyboard. A swipe over the whole screen would start on the keys.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.15)))
            type(category, into: app.textFields["Category"])
            app.buttons["Save"].tap()
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch.waitForExistence(timeout: 5))
        }

        app.buttons["tab-Home"].tap()
        app.buttons["Settings"].tap()
        let categories = app.buttons["Categories"]
        for _ in 0..<4 where !categories.isHittable { app.swipeUp() }
        categories.tap()
        let work = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Work'")).firstMatch
        XCTAssertTrue(work.waitForExistence(timeout: 5))
        attachScreenshot(app, "categories")
        work.tap()
        let name = app.alerts.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "home")
        app.alerts.buttons["Save"].tap()
        let join = app.alerts.buttons["Join them"]
        XCTAssertTrue(join.waitForExistence(timeout: 5), "It asks before two become one")
        attachScreenshot(app, "categories-join")
        join.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Home' AND label CONTAINS '2 things'")).firstMatch.waitForExistence(timeout: 5))

        app.navigationBars.buttons.firstMatch.tap()
        let hiddenQuotes = app.buttons["Hidden quotes"]
        XCTAssertTrue(hiddenQuotes.waitForExistence(timeout: 5))
        hiddenQuotes.tap()
        XCTAssertTrue(app.buttons["Show it again"].waitForExistence(timeout: 5))
        attachScreenshot(app, "hidden-quotes")
        app.buttons["Show it again"].tap()
        XCTAssertTrue(app.staticTexts["No hidden quotes. To hide one, hold your finger on it on Home."].waitForExistence(timeout: 5))
    }

    func testBrowsingQuotes() {
        let app = launch()
        app.buttons["Settings"].tap()
        let reminders = app.buttons["Reminders"]
        for _ in 0..<4 where !reminders.isHittable { app.swipeUp() }
        reminders.tap()
        let browse = app.buttons["Browse quotes"]
        for _ in 0..<4 where !browse.isHittable { app.swipeUp() }
        browse.tap()
        let category = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saints'")).firstMatch
        XCTAssertTrue(category.waitForExistence(timeout: 5))
        attachScreenshot(app, "quote-categories")
        category.tap()
        let quote = app.cells.firstMatch
        XCTAssertTrue(quote.waitForExistence(timeout: 5))
        quote.tap()
        let share = app.buttons["Share this quote"]
        XCTAssertTrue(share.waitForExistence(timeout: 5), "It waits for the picture to be ready")
        attachScreenshot(app, "quote-detail")
        XCTAssertTrue(app.buttons["Never show it again"].exists)
    }

    func testReminderAsksForPermissionAfterExplaining() {
        let app = launch()
        openTasks(app)
        app.buttons["Add task"].tap()
        let field = app.textFields["taskTitle"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        type("Call home", into: field)
        field.typeText("\n")
        // Tap the switch itself; the middle of the row does not toggle it.
        let toggle = app.switches["Remind me"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Time"].waitForExistence(timeout: 5))
        attachScreenshot(app, "reminder")
        app.buttons["Save"].tap()

        let explanation = app.alerts["Allow reminders?"]
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        explanation.buttons["Continue"].tap()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = system.alerts.buttons["Allow"]
        XCTAssertTrue(allow.waitForExistence(timeout: 10))
        allow.tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Call home' AND label CONTAINS 'Reminder'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
    }

    func testTickingAndUntickingATask() {
        let app = launch()
        openTasks(app)
        app.buttons["Add task"].tap()
        let field = app.textFields["taskTitle"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        type("Read", into: field)
        app.buttons["Save"].tap()
        let done = app.buttons["Mark Read as done"], notDone = app.buttons["Mark Read as not done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        // Near the corners as well as in the middle, like a real finger.
        for (x, y) in [(0.5, 0.5), (0.9, 0.85), (0.1, 0.15)] {
            done.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
            XCTAssertTrue(notDone.waitForExistence(timeout: 5), "Could not tick at \(x), \(y)")
            notDone.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
            XCTAssertTrue(done.waitForExistence(timeout: 5), "Could not untick at \(x), \(y)")
        }
        done.tap()
        XCTAssertTrue(notDone.waitForExistence(timeout: 5))
        attachScreenshot(app, "completed-task")
        app.buttons["Read"].tap()
        app.buttons["Mark as not done"].tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5))
    }

    func testPlanningAnActivityAndAGoal() {
        let app = launch()
        app.buttons["tab-AnoDay"].tap()
        app.buttons["Add activity"].tap()
        let title = app.textFields["activityTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        type("Team meeting", into: title)
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Mark Team meeting as done"].waitForExistence(timeout: 5))
        attachScreenshot(app, "plan")
        // The number under the weekday follows every tick.
        let count = { (words: String) in app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }
        XCTAssertTrue(count("One thing left today").waitForExistence(timeout: 5))
        app.buttons["Mark Team meeting as done"].tap()
        XCTAssertTrue(count("Nothing left today").waitForExistence(timeout: 5))
        app.buttons["Mark Team meeting as not done"].tap()
        XCTAssertTrue(count("One thing left today").waitForExistence(timeout: 5))
        app.buttons["Show week"].tap()
        XCTAssertTrue(app.buttons["Show day"].waitForExistence(timeout: 5))
        attachScreenshot(app, "plan-week")

        app.segmentedControls.buttons["Goals"].tap()
        app.buttons["Add goal"].tap()
        let goal = app.textFields["goalTitle"]
        XCTAssertTrue(goal.waitForExistence(timeout: 5))
        type("Read 12 books", into: goal)
        app.buttons["Save"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Read 12 books'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        let milestone = app.textFields["New milestone"]
        XCTAssertTrue(milestone.waitForExistence(timeout: 5))
        type("First book", into: milestone)
        milestone.typeText("\n")
        XCTAssertTrue(app.buttons["Mark First book as done"].waitForExistence(timeout: 5))
        attachScreenshot(app, "goal")

        app.buttons["tab-Home"].tap()
        XCTAssertTrue(app.staticTexts["Goals"].waitForExistence(timeout: 5))
        attachScreenshot(app, "home-full")
    }

    func testRecordingAnExpense() {
        let app = launch()
        app.buttons["tab-AnoFunds"].tap()
        let add = app.buttons["Add transaction"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(add.frame.maxY, app.buttons["tab-AnoFunds"].frame.minY, "Above the bar")
        add.tap()
        let amount = app.textFields["Amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        type("12500", into: amount)
        type("Groceries", into: app.textFields["Description"])
        app.textFields["Description"].typeText("\n")
        app.buttons["Save"].tap()
        // Two rows say it: the month's expenses and the transaction further down.
        let total = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '12,500'")).firstMatch
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        attachScreenshot(app, "money")
        app.swipeUp()
        attachScreenshot(app, "money-lower")
        app.buttons["Reports"].tap()
        XCTAssertTrue(app.navigationBars["Reports"].waitForExistence(timeout: 5))
        attachScreenshot(app, "money-report")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Investment simulator"].tap()
        let start = app.textFields["Start with"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        type("1000000", into: start)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["Paid in"].waitForExistence(timeout: 5))
        attachScreenshot(app, "simulator")
    }

    func testAddingALearningPack() {
        let app = launch()
        app.buttons["tab-AnoMind"].tap()
        app.buttons["Discover"].tap()
        let pack = app.buttons.matching(NSPredicate(format: "label CONTAINS 'lessons' AND label CONTAINS[c] 'history'")).firstMatch
        XCTAssertTrue(pack.waitForExistence(timeout: 5))
        attachScreenshot(app, "discover")
        pack.tap()
        app.buttons["Add to AnoMind"].tap()
        XCTAssertTrue(app.buttons["Open in Subjects"].waitForExistence(timeout: 5))
        attachScreenshot(app, "pack")
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        let due = app.buttons.matching(NSPredicate(format: "label CONTAINS '10 due'")).firstMatch
        XCTAssertTrue(due.waitForExistence(timeout: 5), "Ten cards arrive on the first day")
    }

    /// Made-up movies, so the test needs no key, no internet and none of TMDB's data.
    private static let movies: String = {
        func movie(_ id: Int, _ title: String, _ genre: Int) -> String {
            #"{"id":\#(id),"title":"\#(title)","overview":"A story made up for this test.","release_date":"200\#(id)-05-01","genre_ids":[\#(genre)],"vote_average":7.4,"vote_count":900}"#
        }
        let titles = ["The Lighthouse Keeper", "Two Rivers", "Midnight Market", "Paper Boats", "The Long Road Home"]
        let page = #"{"total_pages":1,"results":["# + titles.enumerated().map { movie($0.offset + 1, $0.element, 18) }.joined(separator: ",") + "]}"
        var answers = ["/3/genre/movie/list": #"{"genres":[{"id":18,"name":"Drama"},{"id":35,"name":"Comedy"}]}"#]
        answers["/3/genre/tv/list"] = #"{"genres":[{"id":35,"name":"Comedy"}]}"#
        for path in ["trending/movie/week", "movie/popular", "discover/movie", "search/multi"] { answers["/3/\(path)"] = page }
        for path in ["trending/tv/week", "discover/tv"] { answers["/3/\(path)"] = #"{"results":[]}"# }
        for (index, title) in titles.enumerated() {
            answers["/3/movie/\(index + 1)"] = movie(index + 1, title, 18).dropLast()
                + #","runtime":104,"tagline":"Some journeys take a lifetime.","credits":{"cast":[{"id":50,"name":"Neema Example","character":"Rehema"}],"crew":[{"id":60,"name":"Juma Example","job":"Director"}]}}"#
        }
        return (try? JSONEncoder().encode(answers)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }()

    func testFollowingASeries() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestStore", storeName]
        func episodes(_ season: Int, _ count: Int) -> String {
            #"{"episodes":["# + (1...count).map { #"{"season_number":\#(season),"episode_number":\#($0),"name":"Chapter \#($0)","overview":"Made up for this test.","air_date":"2020-01-0\#($0)","runtime":24}"# }.joined(separator: ",") + "]}"
        }
        let show = #""id":7,"name":"River Street","first_air_date":"2018-01-03","vote_average":7.9,"vote_count":800,"overview":"Friends grow up. Made up for this test.""#
        let answers: [String: String] = [
            "/3/search/multi": #"{"total_pages":1,"results":[{\#(show),"media_type":"tv","genre_ids":[35]},{"id":9,"media_type":"person","name":"Neema Example"}]}"#,
            "/3/genre/movie/list": #"{"genres":[{"id":18,"name":"Drama"}]}"#, "/3/genre/tv/list": #"{"genres":[{"id":35,"name":"Comedy"}]}"#,
            "/3/trending/movie/week": #"{"results":[]}"#, "/3/trending/tv/week": #"{"results":[{\#(show)}]}"#,
            "/3/movie/popular": #"{"results":[]}"#, "/3/discover/movie": #"{"results":[]}"#,
            "/3/tv/7": #"{\#(show),"genres":[{"id":35,"name":"Comedy"}],"status":"Returning Series","created_by":[{"id":9,"name":"Neema Example"}],"seasons":[{"season_number":1,"name":"Season 1","episode_count":3,"air_date":"2018-01-03"},{"season_number":2,"name":"Season 2","episode_count":4,"air_date":"2020-01-01"}],"last_episode_to_air":{"season_number":2,"episode_number":4}}"#,
            "/3/tv/7/season/1": episodes(1, 3), "/3/tv/7/season/2": episodes(2, 4),
        ]
        app.launchEnvironment = ["uiTestAnswers": String(decoding: try JSONEncoder().encode(answers), as: UTF8.self)]
        app.launch()
        app.buttons["tab-AnoCinema"].tap()
        app.buttons["AnoCinema settings"].tap()
        XCTAssertTrue(app.staticTexts["Privacy"].waitForExistence(timeout: 5))
        app.swipeUp()
        attachScreenshot(app, "cinema-settings")
        app.navigationBars.buttons["Back"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("River")
        let found = app.buttons.matching(NSPredicate(format: "label CONTAINS 'River Street' AND label CONTAINS 'Series'")).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Neema Example"].exists, "People are found too")
        attachScreenshot(app, "cinema-search")
        found.tap()

        let first = app.buttons["Mark Season 1, episode 1 as watched"]
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        first.tap()
        XCTAssertTrue(app.buttons["Mark Season 1, episode 2 as watched"].waitForExistence(timeout: 5), "It remembers where you stopped")
        attachScreenshot(app, "series")

        app.swipeUp()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Season 2'")).firstMatch.tap()
        let second = app.buttons["Mark Season 2, episode 2 as done"]
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        second.tap()
        let all = app.buttons["Yes, all of them"]
        XCTAssertTrue(all.waitForExistence(timeout: 5), "It asks about the ones before")
        all.tap()
        XCTAssertTrue(app.buttons["Mark Season 2, episode 1 as not done"].waitForExistence(timeout: 5))
        attachScreenshot(app, "season")

        func rate(_ stars: String, _ note: String?) {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH '2. Chapter 2'")).firstMatch.tap()
            XCTAssertTrue(app.buttons[stars].waitForExistence(timeout: 5))
            app.buttons[stars].tap()
            if let note {
                type(note, into: app.descendants(matching: .any)["episodeNote"].firstMatch)
                attachScreenshot(app, "episode")
            }
            app.buttons["Done"].firstMatch.tap()
            let rated = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '2. Chapter 2' AND label CONTAINS %@", "\(stars.prefix(1)) of 5 stars")).firstMatch
            XCTAssertTrue(rated.waitForExistence(timeout: 5), "The stars are under the episode")
        }
        rate("4 stars", nil)
        app.buttons["Mark Season 2, episode 2 as not done"].tap()
        let lose = app.buttons["Untick and delete my rating"]
        XCTAssertTrue(lose.waitForExistence(timeout: 5), "It asks before a rating is lost")
        lose.tap()
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        rate("5 stars", "The best one yet")
        XCTAssertTrue(app.buttons["Mark Season 2, episode 2 as not done"].exists, "Rating it ticks it")
        attachScreenshot(app, "season-rated")

        app.navigationBars.buttons["Back"].tap()
        app.buttons["More"].firstMatch.tap()
        app.buttons["Share a ticket"].tap()
        XCTAssertTrue(app.buttons["Share the picture"].waitForExistence(timeout: 15))
        attachScreenshot(app, "ticket")
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Share the picture"].waitForNonExistence(timeout: 5))

        // Back past the series and out of the search.
        app.navigationBars.buttons["Back"].tap()
        app.buttons["tab-Home"].tap()
        app.terminate()
        app.launch()
        app.buttons["tab-AnoCinema"].tap()
        let next = app.buttons["Mark Season 2, episode 3 of River Street as watched"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "Continue watching, also after a restart")
        attachScreenshot(app, "continue-watching")
    }

    func testChoosingATownForWeather() throws {
        let start = Int(Date().timeIntervalSince1970) / 86_400 * 86_400
        let hours = (0..<96).map { start + $0 * 3600 }, days = (0..<4).map { start + $0 * 86_400 }
        func list(_ count: Int, _ value: String) -> String { "[" + Array(repeating: value, count: count).joined(separator: ",") + "]" }
        let forecast = #"{"timezone":"Africa/Dar_es_Salaam","hourly":{"time":\#(hours),"temperature_2m":\#(list(96, "26.6")),"weather_code":\#(list(96, "2")),"precipitation_probability":\#(list(96, "40"))},"#
            + #""daily":{"time":\#(days),"weather_code":\#(list(4, "80")),"temperature_2m_max":\#(list(4, "31")),"temperature_2m_min":\#(list(4, "19"))}}"#
        let answers = ["/v1/search": #"{"results":[{"name":"Dodoma","latitude":-6.17,"longitude":35.74,"country":"Tanzania"}]}"#, "/v1/forecast": forecast]
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestStore", storeName]
        app.launchEnvironment = ["uiTestAnswers": String(decoding: try JSONEncoder().encode(answers), as: UTF8.self)]
        app.launch()
        app.buttons["Weather"].tap()
        app.buttons["Choose your town"].tap()
        let search = app.searchFields["Town or city"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        type("Dodoma", into: search)
        let town = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Tanzania'")).firstMatch
        XCTAssertTrue(town.waitForExistence(timeout: 10))
        town.tap()
        XCTAssertTrue(app.navigationBars["Dodoma"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '27°'")).firstMatch.waitForExistence(timeout: 10))
        attachScreenshot(app, "weather")

        // Three days later, without internet.
        app.launchEnvironment = ["uiTestAnswers": "{}", "uiTestForecastAge": "3"]
        app.terminate()
        app.launch()
        let saved = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Weather in Dodoma: 27°' AND label CONTAINS 'Forecast Saved'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 10), "The saved forecast goes on")
        attachScreenshot(app, "weather-offline-home")
        saved.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'shown without internet'")).firstMatch.waitForExistence(timeout: 5))
        attachScreenshot(app, "weather-offline")
    }

    func testRatingAMovieAndVotingOnANight() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestStore", storeName]
        app.launchEnvironment = ["uiTestAnswers": Self.movies]
        app.launch()
        app.buttons["tab-AnoCinema"].tap()
        let first = app.buttons.matching(NSPredicate(format: "label CONTAINS 'The Lighthouse Keeper'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        attachScreenshot(app, "cinema")

        first.tap()
        let star = app.buttons["5 stars"]
        XCTAssertTrue(star.waitForExistence(timeout: 5))
        star.tap()
        app.buttons["Watchlist"].tap()
        XCTAssertTrue(app.buttons["On watchlist"].waitForExistence(timeout: 5))
        XCTAssertTrue(star.isSelected)
        attachScreenshot(app, "movie")
        app.navigationBars.buttons["Back"].tap()

        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Movie nights'")).firstMatch.tap()
        app.buttons["Add movie night"].tap()
        let reminder = app.switches["Remind me one hour before"]
        XCTAssertTrue(reminder.waitForExistence(timeout: 5))
        reminder.switches.firstMatch.tap()
        attachScreenshot(app, "movie-night-editor")
        app.buttons["Save"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Movie night,'")).firstMatch.tap()
        app.buttons["Add movies"].tap()
        let candidate = app.buttons.matching(NSPredicate(format: "label CONTAINS 'The Lighthouse Keeper'")).firstMatch
        XCTAssertTrue(candidate.waitForExistence(timeout: 5))
        candidate.tap()
        app.buttons["Done"].tap()
        let vote = app.buttons["Vote for The Lighthouse Keeper"]
        XCTAssertTrue(vote.waitForExistence(timeout: 5))
        vote.tap()
        app.buttons["Choose the winner"].tap()
        XCTAssertTrue(app.alerts["We have a winner"].waitForExistence(timeout: 5))
        app.alerts.buttons["OK"].tap()
        attachScreenshot(app, "movie-night")
    }

    func testPrayerPracticeAndIntention() {
        let app = launch()
        // Prayer is the first thing on Home, without scrolling.
        let open = app.buttons["Open AnoFaith"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        XCTAssertTrue(open.isHittable)
        open.tap()
        app.buttons["Add practice"].tap()
        let title = app.textFields["practiceTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        type("Morning prayer", into: title)
        app.buttons["Save"].tap()
        let tick = app.buttons["Mark Morning prayer as done"]
        XCTAssertTrue(tick.waitForExistence(timeout: 5))
        tick.tap()
        XCTAssertTrue(app.buttons["Mark Morning prayer as not done"].waitForExistence(timeout: 5))
        attachScreenshot(app, "faith")

        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Prayer intentions'")).firstMatch.tap()
        app.buttons["New intention"].tap()
        let intention = app.textFields["faithTitle"]
        XCTAssertTrue(intention.waitForExistence(timeout: 5))
        type("For my family", into: intention)
        app.buttons["Save"].tap()
        let answered = app.buttons["Mark For my family as done"]
        XCTAssertTrue(answered.waitForExistence(timeout: 5))
        answered.tap()
        XCTAssertTrue(app.buttons["Mark For my family as not done"].waitForExistence(timeout: 5))
        attachScreenshot(app, "intentions")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Add practice"].waitForExistence(timeout: 5))
        // Swiping from the edge must still go back.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.001, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(app.buttons["Mark Morning prayer as not done"].waitForExistence(timeout: 5), "Ticked on Home too")
        attachScreenshot(app, "home-prayer")
    }

    func testWritingInTheDiary() {
        let app = XCUIApplication()
        // Nobody can show a face or type a passcode here, so the lock is off. It is checked on a real iPhone.
        app.launchArguments = ["-uiTestStore", storeName, "-diaryLocked", "NO"]
        app.launch()
        let write = app.buttons["Write: Diary"]
        XCTAssertTrue(write.waitForExistence(timeout: 10))
        write.tap()
        let text = app.descendants(matching: .any)["diaryText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        type("We laughed a lot at dinner", into: text)
        app.buttons["Great"].tap()
        attachScreenshot(app, "diary-editor")
        app.buttons["Save"].tap()
        app.buttons["tab-AnoMind"].tap()
        app.buttons["Diary"].tap()
        XCTAssertTrue(app.buttons["diaryComposer"].waitForExistence(timeout: 10))
        XCTAssertLessThan(app.buttons["Back"].firstMatch.frame.minX, 40, "The way back stands first")
        let yes = app.buttons["Yes, at 9 in the evening"]
        XCTAssertTrue(yes.waitForExistence(timeout: 5), "Offers the evening question after the first entry")
        attachScreenshot(app, "diary")
        app.buttons["No"].tap()
        app.swipeUp()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'We laughed a lot'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["We laughed a lot at dinner"].waitForExistence(timeout: 5))
        attachScreenshot(app, "diary-entry")
    }

    func testAskingAnoAI() throws {
        let answers = [
            "/api/v1/ai/providers": #"{"default":"gemini","providers":[{"id":"gemini","name":"Google Gemini","is_configured":true,"accepts_personal":true,"default_model":"m"}]}"#,
            "/api/v1/ai/chat": #"{"text":"Capital of Tanzania?\tDodoma\nLargest lake in Africa?\tLake Victoria","is_cut":false,"provider":"gemini","model":"m","fallback_from":null}"#,
        ]
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestStore", storeName]
        app.launchEnvironment = ["uiTestAnswers": String(decoding: try JSONEncoder().encode(answers), as: UTF8.self)]
        app.launch()
        app.buttons["AnoAI"].firstMatch.tap()
        let cards = app.buttons["Make flashcards"]
        XCTAssertTrue(cards.waitForExistence(timeout: 10))
        attachScreenshot(app, "assistant")
        cards.tap()
        let question = app.descendants(matching: .any)["question"].firstMatch
        type("Geography of Africa", into: question)
        app.buttons["Send"].tap()
        let add = app.buttons["Add 2 flashcards"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        attachScreenshot(app, "assistant-cards")
        add.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '2 cards added'")).firstMatch.waitForExistence(timeout: 5))
    }

    func testLendingMoney() {
        let app = launch()
        app.buttons["tab-AnoFunds"].tap()
        app.swipeUp()
        app.buttons["Loans"].tap()
        app.buttons["Add loan"].tap()
        let person = app.textFields["loanPerson"]
        XCTAssertTrue(person.waitForExistence(timeout: 5))
        type("Asha", into: person)
        type("50000", into: app.textFields["Amount"])
        attachScreenshot(app, "loan-editor")
        app.buttons["Save"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Asha'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        type("20000", into: app.textFields["Repaid now"])
        app.buttons["Record repayment"].tap()
        let left = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '30,000'")).firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 5))
        attachScreenshot(app, "loan")
    }

    func testWritingANoteAndReviewingACard() {
        let app = launch()
        app.buttons["tab-AnoMind"].tap()
        app.buttons["Notes"].tap()
        app.buttons["Add note"].tap()
        let title = app.textFields["noteTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        type("Photosynthesis", into: title)
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Photosynthesis"].waitForExistence(timeout: 5))
        attachScreenshot(app, "notes")
        app.navigationBars.buttons["AnoMind"].tap()

        app.buttons["Flashcards"].tap()
        app.buttons["Add card"].tap()
        // A field that can grow is a text view for XCTest.
        let front = app.descendants(matching: .any)["cardFront"].firstMatch
        XCTAssertTrue(front.waitForExistence(timeout: 5))
        type("Capital of Tanzania?", into: front)
        let back = app.descendants(matching: .any)["cardBack"].firstMatch
        type("Dodoma", into: back)
        app.buttons["Save"].tap()
        let review = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Review now'")).firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        review.tap()
        app.buttons["Show answer"].tap()
        XCTAssertTrue(app.staticTexts["Dodoma"].waitForExistence(timeout: 5))
        attachScreenshot(app, "review")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Good'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["All done"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Daily challenge"].waitForExistence(timeout: 5))
        attachScreenshot(app, "mind")
    }

    /// AnoDay froze twice on test machines shortly after opening. This looks for that.
    func testOpeningAnoDayAgainAndAgain() {
        let app = launch()
        for round in 1...12 {
            app.buttons["tab-AnoDay"].tap()
            for page in ["Tasks", "Goals", "Plan"] {
                app.segmentedControls.buttons[page].tap()
                XCTAssertTrue(app.segmentedControls.buttons[page].isSelected, "Round \(round): \(page)")
            }
            app.buttons["tab-Home"].tap()
            XCTAssertTrue(app.navigationBars["AnoLife"].waitForExistence(timeout: 10), "Round \(round)")
        }
    }

    func testBackupScreenOpens() {
        let app = launch()
        app.buttons["Settings"].tap()
        let backup = app.buttons["Backup and restore"]
        for _ in 0..<4 where !backup.isHittable { app.swipeUp() }
        backup.tap()
        XCTAssertTrue(app.buttons["Back up now"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Restore from a backup"].exists)
        attachScreenshot(app, "backup")
        app.buttons["Your Mac"].tap()
        XCTAssertTrue(app.switches["Write from my Mac"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["Write from my Mac"].isEnabled, "It needs a folder first")
        attachScreenshot(app, "your-mac")
    }

    private func lookAtEverySection(_ palette: String, _ theme: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestStore", storeName, "-palette", palette, "-appearance", theme]
        app.launchEnvironment = ["uiTestAnswers": Self.movies]
        app.launch()
        for tab in ["Home", "AnoDay", "AnoFunds", "AnoMind", "AnoCinema"] {
            app.buttons["tab-\(tab)"].tap()
            XCTAssertTrue(app.navigationBars[tab == "Home" ? "AnoLife" : tab].waitForExistence(timeout: 10))
            attachScreenshot(app, "look-\(palette)-\(theme)-\(tab)")
        }
        app.terminate()
    }

    func testDarkModeInEveryPalette() {
        for palette in ["domino", "cathedral", "zanzibar", "kilimanjaro", "midnight"] { lookAtEverySection(palette, "dark") }
    }

    func testLightModeInEveryPalette() {
        for palette in ["domino", "cathedral", "zanzibar", "kilimanjaro"] { lookAtEverySection(palette, "light") }
    }

    func testSwitchingThemes() {
        let app = launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        for theme in ["Dark", "Light", "System"] {
            app.segmentedControls.buttons[theme].tap()
            XCTAssertTrue(app.segmentedControls.buttons[theme].isSelected)
            attachScreenshot(app, "theme-\(theme)")
        }
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Colours'")).firstMatch.tap()
        for name in ["Cathedral", "Zanzibar", "Kilimanjaro", "Midnight", "Domino"] {
            let palette = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            XCTAssertTrue(palette.waitForExistence(timeout: 5))
            for _ in 0..<3 where !palette.isHittable { app.swipeUp() }
            palette.tap()
            XCTAssertTrue(palette.isSelected, name)
            attachScreenshot(app, "palette-\(name)")
        }
        app.navigationBars.buttons.firstMatch.tap()
        let logo = app.images["AnoDomino, beyond the limits"]
        for _ in 0..<4 where !logo.isHittable { app.swipeUp() }
        XCTAssertTrue(logo.isHittable)
        attachScreenshot(app, "about")
    }
}
