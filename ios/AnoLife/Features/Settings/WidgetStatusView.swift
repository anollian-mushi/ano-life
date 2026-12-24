import SwiftUI

struct WidgetStatusView: View {
    @EnvironmentObject private var services: AppServices
    @AppStorage(SettingsKey.showsMoneyInWidgets) private var showsMoney = false
    @State private var lastSeen: Date?
    @State private var details = ""

    var body: some View {
        BrandForm {
            Section {
                Text(summary)
                LabeledContent("Last read by a widget") {
                    if let lastSeen { Text(lastSeen, format: .dateTime) } else { Text("Never") }
                }
            } footer: {
                Text("Your tasks are safe in AnoLife whether or not widgets work.")
            }
            Section {
                Toggle("Show money in widgets", isOn: $showsMoney)
            } footer: {
                Text("Off unless you turn it on. Anyone who sees your Home Screen can read the Money widget.")
            }
            Section("Technical details") {
                Text(details).font(.footnote.monospaced()).textSelection(.enabled)
            }
        }
        .navigationTitle("Widgets")
        .onChange(of: showsMoney) { services.refresh() }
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
