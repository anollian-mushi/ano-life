import AnoCore
import SwiftUI

/// Renames a category everywhere at once, or joins two.
struct CategoriesView: View {
    @Environment(\.managedObjectContext) private var context
    @State private var all: [(name: String, count: Int)] = []
    @State private var renaming: String?
    @State private var newName = ""
    @State private var joining: Join?
    @State private var errorMessage: String?

    private struct Join {
        let old: String
        let target: String
        let count: Int
    }

    var body: some View {
        BrandForm {
            if all.isEmpty {
                Text("No categories yet. You can give one to a task, a plan or a goal.").foregroundStyle(Color.secondary)
            } else {
                Section {
                    ForEach(all, id: \.name) { item in
                        Button {
                            newName = item.name
                            renaming = item.name
                        } label: {
                            LabeledContent { Text(things(item.count)) } label: { Text(item.name).foregroundStyle(Color.primary) }
                        }
                        .accessibilityHint("Changes the name")
                    }
                } footer: {
                    Text("Used in AnoDay for tasks, plans and goals. Tap one to change its name everywhere.")
                }
            }
        }
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .alert("New name", isPresented: $renaming.isPresent(), presenting: renaming) { old in
            TextField("Name", text: $newName)
            Button("Save") { save(old) }
            Button("Cancel", role: .cancel) {}
        } message: { old in
            Text("“\(old)” gets this name everywhere.")
        }
        .alert(joining.map { "Join with \($0.target)?" } ?? "", isPresented: $joining.isPresent(), presenting: joining) { join in
            Button("Join them") { rename(join.old, to: join.target) }
            Button("Cancel", role: .cancel) {}
        } message: { join in
            Text("You already have a category called \(join.target). The \(things(join.count)) in \(join.old) \(join.count == 1 ? "moves" : "move") there, and \(join.old) goes away.")
        }
        .errorAlert($errorMessage)
    }

    private func things(_ count: Int) -> String { count == 1 ? "1 thing" : "\(count) things" }

    private func load() {
        do { all = try CategoryStore(context: context).all() } catch { errorMessage = error.userMessage }
    }

    private func save(_ old: String) {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return errorMessage = "Enter a name." }
        if let target = CategoryNames.existing(name, among: all.map(\.name), renaming: old) {
            joining = Join(old: old, target: target, count: all.first { $0.name == old }?.count ?? 0)
        } else {
            rename(old, to: name)
        }
    }

    private func rename(_ old: String, to new: String) {
        do { try CategoryStore(context: context).rename(old, to: new) } catch { errorMessage = error.userMessage }
        load()
    }
}
