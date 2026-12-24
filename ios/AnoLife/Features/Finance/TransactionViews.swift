import AnoCore
import SwiftUI

enum TransactionEditorTarget: Identifiable {
    case new(currency: String)
    case existing(TransactionRecord)

    var id: String {
        switch self {
        case .new: "new"
        case .existing(let item): item.objectID.uriRepresentation().absoluteString
        }
    }
}

extension View {
    func transactionEditor(_ target: Binding<TransactionEditorTarget?>) -> some View {
        sheet(item: target) { target in
            switch target {
            case .new(let currency): TransactionEditorView(item: nil, currency: currency)
            case .existing(let item): TransactionEditorView(item: item, currency: item.currency)
            }
        }
    }
}

struct TransactionEditorView: View {
    let item: TransactionRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: []) private var all: FetchedResults<TransactionRecord>
    @State private var kind: TransactionKind
    @State private var amount: String
    @State private var currency: String
    @State private var category: String
    @State private var notes: String
    @State private var date: Date
    @State private var errorMessage: String?

    init(item: TransactionRecord?, currency: String) {
        self.item = item
        _kind = State(initialValue: item?.kind ?? .expense)
        _amount = State(initialValue: item?.amount.fieldText ?? "")
        _currency = State(initialValue: currency)
        _category = State(initialValue: item?.category ?? "")
        _notes = State(initialValue: item?.notes ?? "")
        _date = State(initialValue: item?.date ?? Date())
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    Picker("Kind", selection: $kind) {
                        ForEach(TransactionKind.allCases) { Text($0.title).tag($0) }
                    }
                    AmountField(title: "Amount", text: $amount, currency: currency)
                    CurrencyPicker(code: $currency)
                } footer: {
                    if kind == .opening { Text("What you already had when you started. It isn't counted as income.") }
                }
                Section {
                    if kind != .opening {
                        SuggestionField(title: "Category", text: $category, suggestions:
                            (kind == .income ? MoneyCategories.income : MoneyCategories.expense)
                                + all.filter { $0.kind == kind }.map(\.category))
                    }
                    TextField("Description", text: $notes)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
                if let item {
                    Section {
                        Button("Delete transaction", role: .destructive) {
                            perform { try $0.delete(item) }
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? "New transaction" : "Edit transaction")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        perform {
                            _ = try $0.save(item, kind: kind, amount: MoneyInput.amount(amount), currency: currency,
                                            category: category, notes: notes, date: date)
                        }
                    }
                    .disabled(amount.isEmpty)
                }
            }
            .errorAlert($errorMessage)
        }
    }

    private func perform(_ action: (MoneyStore) throws -> Void) {
        do {
            try action(MoneyStore(context: context))
            dismiss()
        } catch {
            errorMessage = error.moneyMessage
        }
    }
}

struct TransactionListView: View {
    private enum Period: String, CaseIterable, Identifiable {
        case all = "All time", month = "One month", year = "This year"
        var id: String { rawValue }
    }

    let currency: String

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)], animation: .snappy)
    private var all: FetchedResults<TransactionRecord>
    @State private var search = ""
    @State private var kind: TransactionKind?
    @State private var category: String?
    @State private var period = Period.all
    @State private var month = Date()
    @State private var editor: TransactionEditorTarget?
    @State private var errorMessage: String?

    var body: some View {
        let shown = all.filter(matches)
        BrandList {
            if period == .month { MonthPicker(month: $month) }
            ForEach(shown) { item in
                Button { editor = .existing(item) } label: { TransactionRow(item: item) }
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            do { try MoneyStore(context: context).delete(item) } catch { errorMessage = error.moneyMessage }
                        }
                    }
            }
            if shown.isEmpty { Text("No transactions").foregroundStyle(Color.secondary) }
        }
        .searchable(text: $search, prompt: "Search transactions")
        .navigationTitle("Transactions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu {
                Picker("Period", selection: $period) { ForEach(Period.allCases) { Text($0.rawValue).tag($0) } }
                Picker("Kind", selection: $kind) {
                    Text("Any kind").tag(TransactionKind?.none)
                    ForEach(TransactionKind.allCases) { Text($0.title).tag(Optional($0)) }
                }
                Picker("Category", selection: $category) {
                    Text("Any category").tag(String?.none)
                    ForEach(Set(all.map(\.category)).filter { !$0.isEmpty }.sorted(), id: \.self) { Text($0).tag(Optional($0)) }
                }
            } label: {
                let isNarrowed = kind != nil || category != nil || period != .all
                Label("Filter", systemImage: isNarrowed ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
        }
        .transactionEditor($editor)
        .errorAlert($errorMessage)
    }

    private func matches(_ item: TransactionRecord) -> Bool {
        guard item.currency == currency, kind == nil || kind == item.kind, category == nil || category == item.category else { return false }
        let calendar = Calendar.current, date = item.date ?? .distantPast
        switch period {
        case .all: break
        case .month: guard calendar.isDate(date, equalTo: month, toGranularity: .month) else { return false }
        case .year: guard calendar.isDate(date, equalTo: Date(), toGranularity: .year) else { return false }
        }
        return TaskFilter(text: search).matches(title: item.notes, notes: item.amount.storedText, category: item.category,
                                                priority: .normal, isCompleted: false)
    }
}

struct RepeatingListView: View {
    let currency: String

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.nextDate)], animation: .snappy) private var all: FetchedResults<RepeatingRecord>
    @State private var editing: RepeatingRecord?
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        BrandList {
            Section {
                ForEach(all) { item in
                    Button { editing = item } label: {
                        VStack(alignment: .leading) {
                            LabeledContent(item.name, value: item.amount.money(item.currency))
                            Text("\(item.recurrence.title) · next \(item.nextDate?.formatted(date: .abbreviated, time: .omitted) ?? "–")")
                                .font(.footnote).foregroundStyle(Color.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .foregroundStyle(Color.primary)
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            do { try MoneyStore(context: context).delete(item) } catch { errorMessage = error.moneyMessage }
                        }
                    }
                }
                if all.isEmpty { Text("Nothing repeats yet").foregroundStyle(Color.secondary) }
            } footer: {
                Text("On its date, each one appears under Due in AnoFunds. It is recorded only when you tap Record.")
            }
        }
        .navigationTitle("Repeating")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add", systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { RepeatingEditorView(item: nil, currency: currency) }
        .sheet(item: $editing) { RepeatingEditorView(item: $0, currency: $0.currency) }
        .errorAlert($errorMessage)
    }
}

private struct RepeatingEditorView: View {
    let item: RepeatingRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind: TransactionKind
    @State private var amount: String
    @State private var currency: String
    @State private var category: String
    @State private var notes: String
    @State private var frequency: RecurrenceRule.Frequency
    @State private var interval: Int
    @State private var nextDate: Date
    @State private var reminds: Bool
    @State private var prompt: ReminderPrompt?
    @State private var errorMessage: String?

    init(item: RepeatingRecord?, currency: String) {
        self.item = item
        _kind = State(initialValue: item?.kind ?? .expense)
        _amount = State(initialValue: item?.amount.fieldText ?? "")
        _currency = State(initialValue: currency)
        _category = State(initialValue: item?.category ?? "")
        _notes = State(initialValue: item?.notes ?? "")
        _frequency = State(initialValue: item?.recurrence.frequency ?? .monthly)
        _interval = State(initialValue: item?.recurrence.interval ?? 1)
        _nextDate = State(initialValue: item?.nextDate ?? Date())
        _reminds = State(initialValue: item?.reminds ?? false)
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    Picker("Kind", selection: $kind) {
                        Text(TransactionKind.expense.title).tag(TransactionKind.expense)
                        Text(TransactionKind.income.title).tag(TransactionKind.income)
                    }
                    .pickerStyle(.segmented)
                    AmountField(title: "Amount", text: $amount, currency: currency)
                    CurrencyPicker(code: $currency)
                }
                Section {
                    TextField("Description", text: $notes)
                    SuggestionField(title: "Category", text: $category,
                                    suggestions: kind == .income ? MoneyCategories.income : MoneyCategories.expense)
                }
                Section {
                    Picker("Repeats", selection: $frequency) {
                        ForEach(RecurrenceRule.Frequency.allCases) { Text($0.title(interval: 1)).tag($0) }
                    }
                    Stepper(frequency.title(interval: interval), value: $interval, in: RecurrenceRule.intervals)
                    DatePicker("Next date", selection: $nextDate, displayedComponents: .date)
                    Toggle("Remind me that morning", isOn: $reminds)
                }
            }
            .navigationTitle(item == nil ? "New repeating" : "Edit repeating")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(amount.isEmpty) }
            }
            .reminderPrompt($prompt) { dismiss() }
            .errorAlert($errorMessage)
        }
    }

    private func save() {
        do {
            try MoneyStore(context: context).save(
                item, kind: kind, amount: MoneyInput.amount(amount), currency: currency, category: category, notes: notes,
                frequency: frequency, interval: interval, nextDate: nextDate, reminds: reminds)
        } catch {
            errorMessage = error.moneyMessage
            return
        }
        guard reminds else { return dismiss() }
        Task {
            prompt = await ReminderPrompt.needed()
            if prompt == nil { dismiss() }
        }
    }
}
