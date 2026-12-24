import AnoCore
import SwiftUI

struct AssistantSettingsView: View {
    @AppStorage(SettingsKey.assistantEnabled) private var isEnabled = true
    @AppStorage(SettingsKey.assistantProvider) private var provider = ""
    @AppStorage(SettingsKey.assistantModel) private var model = ""
    @AppStorage(SettingsKey.assistantFallback) private var allowsFallback = false
    @State private var connection = AssistantConnection.current
    @State private var server = ""
    @State private var code = ""
    @State private var isChecking = false
    @State private var isRemoving = false
    @State private var message: String?
    @State private var providers: AIGateway.Providers?
    @State private var usage: AIGateway.Usage?

    var body: some View {
        BrandForm {
            Section {
                Toggle("AnoAI", isOn: $isEnabled)
            } footer: {
                Text("Optional. Switched off, its button disappears and nothing is ever sent.")
            }
            if isEnabled {
                if let connection { connected(connection) } else { connect }
                Section("Privacy") {
                    Text("A question goes to your own server, which passes it on to the AI provider without storing it. Your tasks, notes or monthly totals go along only when you attach them, and you can see them first. AnoFaith, movies from TMDB and names of people in loans are never attached.")
                        .font(.footnote)
                }
            }
        }
        .navigationTitle("AnoAI settings")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Disconnect AnoAI?", isPresented: $isRemoving, titleVisibility: .visible) {
            Button("Disconnect", role: .destructive, action: remove)
        }
        .task(id: connection) { await load() }
    }

    private var connect: some View {
        Section {
            TextField("Server, such as ai.example.com", text: $server)
                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
            SecureField("Access code", text: $code)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button { Task { await save() } } label: {
                HStack {
                    Text("Connect")
                    if isChecking { Spacer(); ProgressView() }
                }
            }
            .disabled(server.isEmpty || code.isEmpty || isChecking)
            if let message { Text(message).foregroundStyle(Color.red) }
        } header: {
            Text("Your server")
        } footer: {
            Text("The code is kept in this iPhone's keychain and never put in backups.")
        }
    }

    @ViewBuilder
    private func connected(_ connection: AIConnection) -> some View {
        Section("Your server") {
            LabeledContent("Address", value: connection.server.host() ?? "")
            if let message { Text(message).foregroundStyle(Color.red) }
            Button("Disconnect", role: .destructive) { isRemoving = true }
        }
        if let providers {
            Section {
                Picker("Provider", selection: $provider) {
                    Text("Automatic").tag("")
                    ForEach(providers.providers.filter { $0.isConfigured || $0.id == provider }) { Text($0.name).tag($0.id) }
                }
                if !provider.isEmpty {
                    NavigationLink {
                        AssistantModelPicker(provider: provider, model: $model)
                    } label: {
                        LabeledContent("Model", value: model.isEmpty ? "Automatic" : model)
                    }
                }
                Toggle("Try another provider if one fails", isOn: $allowsFallback)
            } footer: {
                Text(status(providers))
            }
            .onChange(of: provider) { model = "" }
        }
        if let usage {
            Section("Today") {
                LabeledContent("Questions", value: "\(usage.today.requests) of \(usage.limits.requests)")
                LabeledContent("Tokens", value: "\(usage.today.tokens.formatted()) of \(usage.limits.tokens.formatted())")
            }
        }
    }

    private func status(_ providers: AIGateway.Providers) -> String {
        providers.providers.map { "\($0.name): " + (!$0.isConfigured ? "not set up." : $0.acceptsPersonal ? "ready, private." : "ready, not private, so your data can't be attached.") }
            .joined(separator: "\n")
    }

    private func save() async {
        guard let new = AIConnection(server: server, code: code) else {
            message = "Enter an address that begins with https, and the whole access code."
            return
        }
        isChecking = true
        defer { isChecking = false }
        do {
            _ = try await AssistantService(connection: new).providers()
            try AssistantConnection.set(new)
            (server, code, message) = ("", "", nil)
            connection = new
        } catch where error.isCancelled {
        } catch {
            message = error.assistantMessage
        }
    }

    private func load() async {
        guard connection != nil, isEnabled else { return }
        do {
            providers = try await AssistantService().providers()
            usage = try await AssistantService().usage()
            message = nil
        } catch where error.isCancelled {
        } catch {
            message = error.assistantMessage
        }
    }

    private func remove() {
        try? AssistantConnection.set(nil)
        (connection, providers, usage, message) = (nil, nil, nil, nil)
        (provider, model) = ("", "")
    }
}

private struct AssistantModelPicker: View {
    let provider: String
    @Binding var model: String

    @State private var models: [AIGateway.Model] = []
    @State private var query = ""
    @State private var message: String?

    var body: some View {
        BrandList {
            row("", "Automatic", nil)
            ForEach(models.filter { query.isEmpty || TextSearch.matches(query, in: [$0.name, $0.id]) }) { row($0.id, $0.name, $0.isFree) }
        }
        .overlay {
            if let message {
                ContentUnavailableView("Models can't be listed", systemImage: "exclamationmark.triangle", description: Text(message))
            } else if models.isEmpty {
                ProgressView()
            }
        }
        .searchable(text: $query)
        .navigationTitle("Model")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do { models = try await AssistantService().models(provider) } catch where error.isCancelled {} catch { message = error.assistantMessage }
        }
    }

    private func row(_ id: String, _ name: String, _ isFree: Bool?) -> some View {
        Button { model = id } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(name).foregroundStyle(Color.primary)
                    if isFree == true { Text("Free").font(.footnote).foregroundStyle(Color.secondary) }
                }
                Spacer()
                if model == id { Image(systemName: "checkmark") }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(model == id ? .isSelected : [])
    }
}
