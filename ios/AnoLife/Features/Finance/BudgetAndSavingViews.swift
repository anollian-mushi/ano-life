import AnoCore
import SwiftUI

struct BudgetListView: View {
    let currency: String

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.category)], animation: .snappy) private var budgets: FetchedResults<BudgetRecord>
    @FetchRequest(sortDescriptors: []) private var transactions: FetchedResults<TransactionRecord>
    @State private var category = ""
    @State private var amount = ""
    @State private var errorMessage: String?

    var body: some View {
        let period = Calendar.current.dateInterval(of: .month, for: Date())
        let spent = Dictionary(uniqueKeysWithValues: MoneyReport(entries: transactions.map(\.entry), currency: currency, period: period)
            .expensesByCategory.map { ($0.category, $0.amount) })
        BrandList {
            Section("This month") {
                let shown = budgets.filter { $0.currency == currency }
                ForEach(shown) { budget in
                    let used = spent[budget.category] ?? 0
                    VStack(alignment: .leading, spacing: 6) {
                        LabeledContent(budget.category, value: "\(used.money(currency)) of \(budget.amount.money(currency))")
                        ProgressView(value: share(used, of: budget.amount)).tint(used > budget.amount ? .red : Theme.highlight)
                        Text(used > budget.amount ? "\((used - budget.amount).money(currency)) over" : "\((budget.amount - used).money(currency)) left")
                            .font(.footnote)
                            .foregroundStyle(used > budget.amount ? Color.red : Color.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(budget) } }
                    }
                }
                if shown.isEmpty { Text("No budgets yet").foregroundStyle(Color.secondary) }
            }
            Section {
                SuggestionField(title: "Category", text: $category,
                                suggestions: MoneyCategories.expense + transactions.filter { $0.kind == .expense }.map(\.category))
                AmountField(title: "Monthly limit", text: $amount, currency: currency)
                Button("Save budget") {
                    perform {
                        try $0.saveBudget(category: category, amount: MoneyInput.amount(amount), currency: currency)
                        category = ""
                        amount = ""
                    }
                }
                .disabled(category.isEmpty || amount.isEmpty)
            } header: {
                Text("Add or change")
            } footer: {
                Text("Saving a category again replaces its limit.")
            }
        }
        .navigationTitle("Budgets")
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert($errorMessage)
    }

    private func share(_ used: Decimal, of limit: Decimal) -> Double {
        limit > 0 ? min(1, NSDecimalNumber(decimal: used / limit).doubleValue) : 0
    }

    private func perform(_ action: (MoneyStore) throws -> Void) {
        do { try action(MoneyStore(context: context)) } catch { errorMessage = error.moneyMessage }
    }
}

struct SavingListView: View {
    let currency: String

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)], animation: .snappy) private var savings: FetchedResults<SavingRecord>
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        BrandList {
            Section {
                ForEach(savings) { saving in
                    NavigationLink { SavingDetailView(saving: saving) } label: { SavingSummary(saving: saving) }
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                do { try MoneyStore(context: context).delete(saving) } catch { errorMessage = error.moneyMessage }
                            }
                        }
                }
                if savings.isEmpty { Text("No savings goals yet").foregroundStyle(Color.secondary) }
            } footer: {
                Text("Money you set aside stays part of your recorded balance.")
            }
        }
        .navigationTitle("Savings goals")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add", systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { SavingEditorView(saving: nil, currency: currency) }
        .errorAlert($errorMessage)
    }
}

private struct SavingSummary: View {
    @ObservedObject var saving: SavingRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(saving.title)
            ProgressView(value: saving.progress).tint(Theme.highlight)
            Text("\(saving.saved.money(saving.currency)) of \(saving.target.money(saving.currency))")
                .font(.footnote).foregroundStyle(Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SavingDetailView: View {
    @ObservedObject var saving: SavingRecord

    @Environment(\.managedObjectContext) private var context
    @State private var amount = ""
    @State private var isEditing = false
    @State private var errorMessage: String?

    var body: some View {
        if saving.isDeleted || saving.managedObjectContext == nil {
            ContentUnavailableView("This goal was deleted", systemImage: "banknote")
        } else {
            BrandList {
                Section {
                    SavingSummary(saving: saving)
                    if let date = saving.targetDate {
                        LabeledContent("Target date") { Text(date, format: .dateTime.day().month().year()) }
                    }
                }
                Section {
                    AmountField(title: "Amount", text: $amount, currency: saving.currency)
                    HStack {
                        Button("Take out") { contribute(takingOut: true) }
                        Spacer()
                        Button("Add to savings") { contribute(takingOut: false) }.bold()
                    }
                    .buttonStyle(.borderless)
                    .disabled(amount.isEmpty)
                }
                Section("History") {
                    ForEach(saving.history) { item in
                        LabeledContent(item.date?.formatted(date: .abbreviated, time: .omitted) ?? "",
                                       value: (item.amount < 0 ? "" : "+") + item.amount.money(saving.currency))
                    }
                    if saving.history.isEmpty { Text("Nothing yet").foregroundStyle(Color.secondary) }
                }
            }
            .navigationTitle(saving.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Edit") { isEditing = true } }
            .sheet(isPresented: $isEditing) { SavingEditorView(saving: saving, currency: saving.currency) }
            .errorAlert($errorMessage)
        }
    }

    private func contribute(takingOut: Bool) {
        do {
            try MoneyStore(context: context).contribute(MoneyInput.amount(amount), to: saving, takingOut: takingOut)
            amount = ""
        } catch {
            errorMessage = error.moneyMessage
        }
    }
}

private struct SavingEditorView: View {
    let saving: SavingRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var target: String
    @State private var currency: String
    @State private var hasDate: Bool
    @State private var date: Date
    @State private var errorMessage: String?

    init(saving: SavingRecord?, currency: String) {
        self.saving = saving
        _title = State(initialValue: saving?.title ?? "")
        _target = State(initialValue: saving?.target.fieldText ?? "")
        _currency = State(initialValue: currency)
        _hasDate = State(initialValue: saving?.targetDate != nil)
        _date = State(initialValue: saving?.targetDate ?? Planner.move(Date(), byDays: 180))
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                TextField("What are you saving for?", text: $title)
                AmountField(title: "Target", text: $target, currency: currency)
                if saving?.contributions?.isEmpty ?? true { CurrencyPicker(code: $currency) }
                Toggle("Target date", isOn: $hasDate)
                if hasDate { DatePicker("Date", selection: $date, displayedComponents: .date) }
            }
            .navigationTitle(saving == nil ? "New savings goal" : "Edit savings goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try MoneyStore(context: context).save(saving, title: title, target: MoneyInput.amount(target),
                                                                  currency: currency, targetDate: hasDate ? date : nil)
                            dismiss()
                        } catch {
                            errorMessage = error.moneyMessage
                        }
                    }
                    .disabled(title.isEmpty || target.isEmpty)
                }
            }
            .errorAlert($errorMessage)
        }
    }
}
