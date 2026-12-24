import AnoCore
import SwiftUI

struct LoanListView: View {
    let currency: String

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.dueAt)], animation: .snappy) private var loans: FetchedResults<LoanRecord>
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        let open = loans.filter(\.isOpen)
        BrandList {
            section("Owed to you", open.filter { $0.direction == .lent })
            section("You owe", open.filter { $0.direction == .borrowed })
            section("Closed", loans.filter { !$0.isOpen })
        }
        .overlay {
            if loans.isEmpty {
                ContentUnavailableView("No loans", systemImage: "arrow.left.arrow.right",
                                       description: Text("Tap + to record money you lent or borrowed."))
            }
        }
        .navigationTitle("Loans")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add loan", systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { LoanEditorView(loan: nil, currency: currency) }
        .errorAlert($errorMessage)
    }

    @ViewBuilder
    private func section(_ title: String, _ items: [LoanRecord]) -> some View {
        if !items.isEmpty {
            Section(title) {
                ForEach(items) { loan in
                    NavigationLink { LoanDetailView(loan: loan) } label: { LoanSummary(loan: loan) }
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                do { try MoneyStore(context: context).delete(loan) } catch { errorMessage = error.moneyMessage }
                            }
                        }
                }
            }
        }
    }
}

struct LoanSummary: View {
    @ObservedObject var loan: LoanRecord

    var body: some View {
        let status = loan.status()
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent(loan.person, value: (loan.isOpen ? status.outstanding : status.total).money(loan.currency))
            if loan.isOpen, status.repaid > 0 { ProgressView(value: status.progress).tint(Theme.highlight) }
            Text(detail).font(.footnote).foregroundStyle(loan.isOverdue ? Color.red : Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let direction = loan.direction.title
        guard loan.isOpen else { return "\(direction) · closed \(loan.settledAt?.formatted(date: .abbreviated, time: .omitted) ?? "")" }
        guard let due = loan.dueAt else { return direction }
        return "\(direction) · \(loan.isOverdue ? "was due" : "due") \(due.formatted(date: .abbreviated, time: .omitted))"
    }
}

struct LoanDetailView: View {
    @ObservedObject var loan: LoanRecord

    @Environment(\.managedObjectContext) private var context
    @State private var amount = ""
    @State private var date = Date()
    @State private var isEditing = false
    @State private var isConfirming = false
    @State private var errorMessage: String?

    var body: some View {
        if loan.isDeleted || loan.managedObjectContext == nil {
            ContentUnavailableView("This loan was deleted", systemImage: "arrow.left.arrow.right")
        } else {
            content
        }
    }

    private var content: some View {
        let status = loan.status()
        return BrandList {
            Section {
                LabeledContent(loan.direction.title, value: status.principal.money(loan.currency))
                if status.interest != 0 { LabeledContent("Interest", value: status.interest.money(loan.currency)) }
                LabeledContent("Repaid", value: status.repaid.money(loan.currency))
                LabeledContent("Still owed") { Text(status.outstanding.money(loan.currency)).bold() }
                ProgressView(value: status.progress).tint(Theme.highlight).accessibilityLabel("Repaid")
                if let start = loan.startedAt { LabeledContent("Since") { Text(start, format: .dateTime.day().month().year()) } }
                if let due = loan.dueAt {
                    LabeledContent("Due") {
                        Text(due, format: .dateTime.day().month().year()).foregroundStyle(loan.isOverdue ? Color.red : Color.secondary)
                    }
                }
                if !loan.notes.isEmpty { Text(loan.notes) }
            }
            if loan.isOpen {
                Section("Repayment") {
                    AmountField(title: "Repaid now", text: $amount, currency: loan.currency)
                    DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                    Button("Record repayment") {
                        perform {
                            try $0.repay(loan, amount: MoneyInput.amount(amount), date: date)
                            amount = ""
                        }
                    }
                    .disabled(amount.isEmpty)
                }
            }
            if !loan.history.isEmpty {
                Section("Repayments") {
                    ForEach(loan.history) { item in
                        LabeledContent(item.date?.formatted(date: .abbreviated, time: .omitted) ?? "", value: item.amount.money(loan.currency))
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(item, from: loan) } }
                            }
                    }
                }
            }
            Section {
                if loan.settledAt != nil {
                    Button("Open again", systemImage: "arrow.uturn.backward") { perform { try $0.setSettled(loan, false) } }
                } else if loan.isOpen {
                    Button("Close without full payment", systemImage: "checkmark.seal") { isConfirming = true }
                }
            } footer: {
                if loan.isOpen { Text("For a loan that was forgiven, or that you no longer expect to be paid.") }
            }
        }
        .navigationTitle(loan.person)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Edit") { isEditing = true } }
        .sheet(isPresented: $isEditing) { LoanEditorView(loan: loan, currency: loan.currency) }
        .confirmationDialog("Close this loan?", isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Close it") { perform { try $0.setSettled(loan, true) } }
        } message: {
            Text("\(status.outstanding.money(loan.currency)) will no longer be counted. You can open the loan again.")
        }
        .errorAlert($errorMessage)
    }

    private func perform(_ action: (MoneyStore) throws -> Void) {
        do { try action(MoneyStore(context: context)) } catch { errorMessage = error.moneyMessage }
    }
}

struct LoanEditorView: View {
    let loan: LoanRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var direction: LoanDirection
    @State private var person: String
    @State private var amount: String
    @State private var currency: String
    @State private var startedAt: Date
    @State private var hasDueDate: Bool
    @State private var dueAt: Date
    @State private var remindDays: Int?
    @State private var interestKind: String
    @State private var interest: String
    @State private var affectsBalance: Bool
    @State private var notes: String
    @State private var prompt: ReminderPrompt?
    @State private var errorMessage: String?

    init(loan: LoanRecord?, currency: String) {
        self.loan = loan
        _direction = State(initialValue: loan?.direction ?? .lent)
        _person = State(initialValue: loan?.person ?? "")
        _amount = State(initialValue: loan?.amount.fieldText ?? "")
        _currency = State(initialValue: currency)
        _startedAt = State(initialValue: loan?.startedAt ?? Date())
        _hasDueDate = State(initialValue: loan?.dueAt != nil)
        _dueAt = State(initialValue: loan?.dueAt ?? Planner.move(Date(), byDays: 30))
        _remindDays = State(initialValue: loan.map { $0.remindDaysBefore < 0 ? nil : Int($0.remindDaysBefore) } ?? 2)
        // Interest is off unless the user turns it on.
        _interestKind = State(initialValue: loan?.interestKind ?? "none")
        _interest = State(initialValue: loan?.interest.percent.fieldText ?? "")
        _affectsBalance = State(initialValue: loan?.affectsBalance ?? true)
        _notes = State(initialValue: loan?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    Picker("Direction", selection: $direction) {
                        ForEach(LoanDirection.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField(direction == .lent ? "Who did you lend to?" : "Who did you borrow from?", text: $person)
                        .textContentType(.name)
                        .accessibilityIdentifier("loanPerson")
                    AmountField(title: "Amount", text: $amount, currency: currency)
                    if loan?.repayments?.isEmpty ?? true { CurrencyPicker(code: $currency) }
                }
                Section {
                    DatePicker("Date", selection: $startedAt, displayedComponents: .date)
                    Toggle("Due date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("Due", selection: $dueAt, displayedComponents: .date)
                        Picker("Reminders", selection: $remindDays) {
                            Text("None").tag(Int?.none)
                            Text("On the day").tag(Optional(0))
                            Text("1 day before").tag(Optional(1))
                            Text("2 days before").tag(Optional(2))
                            Text("1 week before").tag(Optional(7))
                        }
                    }
                } footer: {
                    if hasDueDate, remindDays != nil { Text("You are also reminded on the due date, and once more if it is overdue.") }
                }
                Section {
                    Picker("Interest", selection: $interestKind) {
                        Text("None").tag("none")
                        Text("Once, for the whole loan").tag("flat")
                        Text("Per year").tag("yearly")
                    }
                    if interestKind != "none" { AmountField(title: "Percent", text: $interest, currency: "%") }
                }
                Section {
                    Toggle("Counts in my recorded balance", isOn: $affectsBalance)
                } footer: {
                    Text(direction == .lent
                        ? "Your balance goes down by what you lent and up again with each repayment. It is never counted as an expense or income."
                        : "Your balance goes up by what you borrowed and down again with each repayment. It is never counted as income or an expense.")
                }
                Section { TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...6) }
            }
            .navigationTitle(loan == nil ? "New loan" : "Edit loan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(person.isEmpty || amount.isEmpty) }
            }
            .reminderPrompt($prompt) { dismiss() }
            .errorAlert($errorMessage)
        }
    }

    private func save() {
        do {
            let percent = interestKind == "none" ? 0 : try MoneyInput.amount(interest)
            guard let interest = LoanInterest(kind: interestKind, percent: percent) else { throw MoneyStore.LoanError.invalidInterest }
            try MoneyStore(context: context).save(
                loan, direction: direction, person: person, amount: MoneyInput.amount(amount), currency: currency, startedAt: startedAt,
                dueAt: hasDueDate ? dueAt : nil, interest: interest, remindDaysBefore: remindDays, affectsBalance: affectsBalance, notes: notes)
        } catch {
            errorMessage = error.moneyMessage
            return
        }
        guard hasDueDate, remindDays != nil else { return dismiss() }
        Task {
            prompt = await ReminderPrompt.needed()
            if prompt == nil { dismiss() }
        }
    }
}
