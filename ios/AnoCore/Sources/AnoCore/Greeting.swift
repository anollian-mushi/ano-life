import Foundation

public enum Greeting {
    public static func text(for date: Date, name: String, calendar: Calendar = .current) -> String {
        let salutation: String
        switch calendar.component(.hour, from: date) {
        case 5..<12: salutation = "Good morning"
        case 12..<18: salutation = "Good afternoon"
        default: salutation = "Good evening"
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? salutation : "\(salutation), \(trimmed)"
    }
}
