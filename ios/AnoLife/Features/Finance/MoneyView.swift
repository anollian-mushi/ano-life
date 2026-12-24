import AnoCore
import SwiftUI

/// The overview of AnoFunds for one currency and one month.
struct MoneyView: View {
    @Environment(\.managedObjectContext) private var context
    @AppStorage(SettingsKey.currency) private var mainCurrency = SettingsKey.defaultCurrency
    @FetchRequest(sortDescriptors: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)], animation: .snappy)
    private var transactions: FetchedResults<TransactionRecord>
    @FetchRequest(sortDescriptors: [SortDescriptor(\.nextDate)], animation: .snappy) private var repeating: FetchedResults<RepeatingRecord>
    @FetchRequest(sortDescriptors: []) private var savings: FetchedResults<SavingRecord>
    @FetchRequest(sortDescriptors: []) private var investments: FetchedResults<InvestmentRecord>
    @FetchRequest(sortDescriptors: [SortDescriptor(\.dueAt)]) private var loans: FetchedResults<LoanRecord>
    @FetchRequest(sortDescriptors: []) private var budgets: FetchedResults<BudgetRecord>
    /// Nil follows the main currency from Settings.
    @State private var chosenCurrency: String?
    @State private var month = Date()
    @State private var editor: TransactionEditorTarget?
    @State private var errorMessage: String?

    private var currency: String { chosenCurrency ?? mainCurrency }

    var body: some View {
        let entries = transactions.map(\.entry)
        let period = Calendar.current.dateInterval(of: .month, for: month)
        let report = MoneyReport(entries: entries, currency: currency, period: period)
        let position = MoneyPosition(
            entries: entries, currency: currency,
            setAside: savings.filter { $0.currency == currency }.reduce(0) { $0 + $1.saved },
            holdings: investments.filter { $0.currency == currency }.map(\.holding),
            loans: loans.filter { $0.currency == currency }.map { $0.status() })
        let overdue = loans.filter(\.isOverdue)
        let due = repeating.filter { ($0.nextDate ?? .distantFuture) <= endOfToday }

        List {
            Section {
                MonthPicker(month: $month)
                LabeledContent("Income", value: report.income.money(currency))
                LabeledContent("Expenses", value: report.expenses.money(currency))
                LabeledContent("Difference") { Text(report.balance.money(currency)).bold() }
            }

            if !overdue.isEmpty {
                Section("Overdue loans") {
                    ForEach(overdue) { loan in NavigationLink { LoanDetailView(loan: loan) } label: { LoanSummary(loan: loan) } }
                }
            }

            if !due.isEmpty {
                Section("Due") {
                    ForEach(due) { item in
                        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                            LabeledContent(item.name, value: item.amount.money(item.currency))
                            HStack {
                                Text(item.nextDate ?? month, format: .dateTime.day().month().year())
                                    .font(.footnote).foregroundStyle(Color.secondary)
                                Spacer()
                                Button("Skip") { perform { try $0.settle(item, recording: false) } }
                                Button("Record") { perform { try $0.settle(item, recording: true) } }.bold()
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }

            Section {
                LabeledContent("Recorded balance", value: position.balance.money(currency))
                if position.setAside != 0 {
                    LabeledContent("Set aside in savings", value: position.setAside.money(currency))
                    LabeledContent("Available", value: position.available.money(currency))
                }
                if position.investments != 0 {
                    LabeledContent("Investments (your valuations)", value: position.investments.money(currency))
                }
                if position.owedToMe != 0 { LabeledContent("Owed to you", value: position.owedToMe.money(currency)) }
                if position.owedByMe != 0 { LabeledContent("You owe", value: position.owedByMe.money(currency)) }
                LabeledContent("Net worth (estimate)", value: position.netWorth.money(currency))
            } header: {
                Text("Overall in \(currency)")
            } footer: {
                Text("From what you recorded here, not from your bank. The estimate is only as good as your records and valuations.")
            }

            Section {
                NavigationLink("All transactions") { TransactionListView(currency: currency) }
                NavigationLink("Budgets") { BudgetListView(currency: currency) }
                NavigationLink("Repeating") { RepeatingListView(currency: currency) }
                NavigationLink("Savings goals") { SavingListView(currency: currency) }
                NavigationLink("Loans") { LoanListView(currency: currency) }
                NavigationLink("Investments") { InvestmentListView(currency: currency) }
                NavigationLink("Reports") { MoneyReportView(currency: currency) }
                NavigationLink("Investment simulator") { SimulatorView(currency: currency) }
            }

            let recent = transactions.filter { $0.currency == currency }.prefix(5)
            if !recent.isEmpty {
                Section("Recent") {
                    ForEach(recent) { item in
                        Button { editor = .existing(item) } label: { TransactionRow(item: item) }
                    }
                }
            }
        }
        .navigationTitle("AnoFunds")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Add transaction", systemImage: "plus") { editor = .new(currency: currency) }
            }
            if currencies.count > 1 {
                ToolbarItem(placement: .topBarLeading) {
                    Menu(currency) {
                        ForEach(currencies, id: \.self) { code in Button(code) { chosenCurrency = code } }
                    }
                }
            }
        }
        .transactionEditor($editor)
        .errorAlert($errorMessage)
    }

    private var currencies: [String] {
        Set([mainCurrency, currency] + transactions.map(\.currency) + savings.map(\.currency)
            + investments.map(\.currency) + loans.map(\.currency) + repeating.map(\.currency) + budgets.map(\.currency)).sorted()
    }

    private var endOfToday: Date {
        Calendar.current.dateInterval(of: .day, for: Date())?.end.addingTimeInterval(-1) ?? Date()
    }

    private func perform(_ action: (MoneyStore) throws -> Void) {
        do { try action(MoneyStore(context: context)) } catch { errorMessage = error.moneyMessage }
    }
}

struct MonthPicker: View {
    @Binding var month: Date

    var body: some View {
        HStack {
            arrow("Previous month", "chevron.left", by: -1)
            Spacer()
            Text(month, format: .dateTime.month(.wide).year()).font(.headline)
            Spacer()
            arrow("Next month", "chevron.right", by: 1)
        }
        .buttonStyle(.borderless)
        .listRowSeparator(.hidden)
    }

    private func arrow(_ title: String, _ icon: String, by value: Int) -> some View {
        Button {
            // From the first of the month, so the 31st never skips a short month.
            let start = Calendar.current.dateInterval(of: .month, for: month)?.start ?? month
            month = Calendar.current.date(byAdding: .month, value: value, to: start) ?? month
        } label: {
            Label(title, systemImage: icon).labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 36).contentShape(Rectangle())
        }
    }
}

struct TransactionRow: View {
    @ObservedObject var item: TransactionRecord

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title).foregroundStyle(Color.primary)
                Text(detail).font(.footnote).foregroundStyle(Color.secondary)
            }
            Spacer()
            // The sign carries the meaning; the colour only repeats it.
            Text((item.kind == .expense ? "−" : "+") + item.amount.money(item.currency))
                .monospacedDigit()
                .foregroundStyle(item.kind == .expense ? Color.primary : Color.green)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        if !item.notes.isEmpty { return item.notes }
        return item.category.isEmpty ? item.kind.title : item.category
    }

    private var detail: String {
        [item.date?.formatted(date: .abbreviated, time: .omitted), item.notes.isEmpty || item.category.isEmpty ? nil : item.category]
            .compactMap { $0 }.joined(separator: " · ")
    }
}
