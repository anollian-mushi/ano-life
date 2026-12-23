import SwiftUI

struct WidgetStatusView: View {
    @State private var lastSeen: Date?
    @State private var details = ""

    var body: some View {
        Form {
            Section {
                Text(summary)
                LabeledContent("Last read by a widget") {
                    if let lastSeen { Text(lastSeen, format: .dateTime) } else { Text("Never") }
                }
            } footer: {
                Text("Your tasks are safe in AnoLife whether or not widgets work.")
            }
            Section("Technical details") {
                Text(details).font(.footnote.monospaced()).textSelection(.enabled)
            }
        }
        .navigationTitle("Widgets")
        .onAppear {
            lastSeen = SharedContainer.exchange?.lastSeen()
            details = SharedContainer.diagnostics()
        }
    }

    private var summary: String {
        switch SharedContainer.current.method {
        case .none: "Widgets can't show your tasks, because the tool that installed AnoLife did not allow shared storage."
        case .appGroup, .keychain: "AnoLife is sharing your tasks with its widgets."
        }
    }
}
