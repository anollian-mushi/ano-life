import AnoCore
import SwiftUI

extension Error {
    /// Words for the user.
    var userMessage: String {
        guard let error = self as? DraftError else { return localizedDescription }
        switch error {
        case .emptyTitle: return "Enter a title."
        case .titleTooLong: return "Titles can be up to \(TaskDraft.maximumTitleLength) characters."
        case .endsBeforeStart: return "The end must not be before the start."
        }
    }
}

extension Binding {
    /// True while there is a value; setting false clears it.
    func isPresent<Wrapped>() -> Binding<Bool> where Value == Wrapped? {
        Binding<Bool>(get: { wrappedValue != nil }, set: { if !$0 { wrappedValue = nil } })
    }
}

extension View {
    func errorAlert(_ message: Binding<String?>) -> some View {
        alert("Could not save", isPresented: message.isPresent()) {
            Button("OK") {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}

/// The round button that ticks something off. The whole area reacts, not only the circle.
struct TickButton: View {
    let title: String
    let isCompleted: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .contentTransition(.symbolEffect(.replace))
                .frame(minWidth: 56, minHeight: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .sensoryFeedback(.impact(weight: .light), trigger: isCompleted)
        .accessibilityLabel(isCompleted ? "Mark \(title) as not done" : "Mark \(title) as done")
    }
}

/// Free text with suggestions from what is already in use.
struct CategoryField: View {
    static let defaults = ["Personal", "Work", "Home", "Health", "Study"]

    @Binding var category: String
    let used: [String]

    var body: some View {
        HStack {
            TextField("Category", text: $category)
            Menu {
                if !category.isEmpty { Button("None") { category = "" } }
                ForEach(Self.suggestions(used), id: \.self) { name in
                    Button(name) { category = name }
                }
            } label: {
                Label("Choose a category", systemImage: "tag").labelStyle(.iconOnly)
            }
        }
    }

    static func suggestions(_ used: [String]) -> [String] {
        Set(used.filter { !$0.isEmpty } + defaults).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}
