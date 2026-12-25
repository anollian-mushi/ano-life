import AnoCore
import SwiftUI

/// The overview of AnoFunds for one currency and one month.
struct MoneyView: View {
    @Environment(\.palette) private var palette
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
        let due = repeating.filter { ($0.nextDate ?? .distantFuture) <= endOfToday }

        SectionPage(section: .funds, title: "AnoFunds") {
            header(position, report)
        } content: {
            let spending = report.expensesByCategory.prefix(5)
            VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        SectionTitle("Where it went")
                        Spacer(minLength: 0)
                        MonthPicker(month: $month, isCompact: true).fixedSize()
                    }
                    if spending.isEmpty { Text("No expenses this month.").foregroundStyle(Color.secondary).padding(.horizontal, 4) }
                    ForEach(spending, id: \.category) { item in
                        SpendingBar(category: item.category, amount: item.amount, month: report.expenses, currency: currency,
                                    limit: budgets.first { $0.currency == currency && $0.category == item.category }?.amount)
                    }
            }

            ForEach(loans.filter { $0.isOpen && $0.currency == currency }.prefix(3)) { loan in
                NavigationLink { LoanDetailView(loan: loan) } label: { LoanCard(loan: loan) }.buttonStyle(.press)
            }

            if !due.isEmpty {
                Panel("Due") {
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
                        }
                    }
                }
            }

            TileGrid {
                LinkTile(title: "Transactions", symbol: "list.bullet") { TransactionListView(currency: currency) }
                LinkTile(title: "Budgets", symbol: "chart.bar") { BudgetListView(currency: currency) }
                LinkTile(title: "Loans", symbol: "person.2") { LoanListView(currency: currency) }
                LinkTile(title: "Savings goals", symbol: "target") { SavingListView(currency: currency) }
                LinkTile(title: "Repeating", symbol: "repeat") { RepeatingListView(currency: currency) }
                LinkTile(title: "Investments", symbol: "chart.line.uptrend.xyaxis") { InvestmentListView(currency: currency) }
                LinkTile(title: "Reports", symbol: "chart.pie") { MoneyReportView(currency: currency) }
                LinkTile(title: "Investment simulator", symbol: "slider.horizontal.3") { SimulatorView(currency: currency) }
            }

            Panel("Overall in \(currency)", footer: "From what you recorded here, not from your bank. The estimate is only as good as your records and valuations.") {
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
                LabeledContent("Net worth (estimate)") { Text(position.netWorth.money(currency)).font(.brand(15)).foregroundStyle(Color.primary) }
            }

            let recent = transactions.filter { $0.currency == currency }.prefix(5)
            if !recent.isEmpty {
                Panel("Recent") {
                    ForEach(recent) { item in
                        Button { editor = .existing(item) } label: { TransactionRow(item: item) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .followingToday($month)
        .overlay(alignment: .bottomTrailing) {
            Button { editor = .new(currency: currency) } label: {
                Image(systemName: "plus").font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(palette.hasDarkFunds ? Color(rgb: Palette.navy) : Color(rgb: palette.funds[0]))
                    .frame(width: 60, height: 60)
                    .background(palette.hasDarkFunds ? Color(rgb: palette.gold) : Color(rgb: palette.ink), in: RoundedRectangle(cornerRadius: 22))
                    .shadow(color: Color(rgb: Palette.navy).opacity(0.35), radius: 10, y: 6)
            }
            .buttonStyle(.press)
            .accessibilityLabel("Add transaction")
            .padding(.trailing, 20)
            .padding(.bottom, 14)
        }
        .toolbar {
            if currencies.count > 1 {
                BarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(currencies, id: \.self) { code in Button(code) { chosenCurrency = code } }
                    } label: {
                        Text(currency).font(.brand(13)).foregroundStyle(Color(rgb: palette.ink)).fixedSize()
                            .padding(.horizontal, 12).frame(height: 38).background(Color(rgb: palette.ink).opacity(0.15), in: Capsule())
                    }
                }
            }
        }
        .transactionEditor($editor)
        .errorAlert($errorMessage)
    }

    private func header(_ position: MoneyPosition, _ report: MoneyReport) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("You have").font(.subheadline.weight(.semibold)).padding(.top, 12)
            // As wide as the screen allows, whatever the amount.
            Text(position.balance.figure(currency)).font(.brand(58, relativeTo: .largeTitle)).tracking(-2.5).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.snappy(duration: 0.6), value: position.balance)
                .accessibilityLabel(position.balance.money(currency))
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(currency).font(.brand(16))
                if position.setAside != 0 { Text("\(position.setAside.figure(currency)) of it saved for goals").font(.subheadline).lineLimit(1).minimumScaleFactor(0.7) }
            }
            let share = report.income > 0 ? min(1, NSDecimalNumber(decimal: report.expenses / report.income).doubleValue) : report.expenses > 0 ? 1 : 0
            Capsule().fill(.tint.opacity(0.18)).frame(height: 16).padding(.top, 26)
                .overlay(alignment: .bottomLeading) { GeometryReader { Capsule().fill(.tint).frame(width: $0.size.width * share) }.frame(height: 16) }
                .accessibilityHidden(true)
            HStack(alignment: .top) {
                monthFigure(report.expenses, "spent in \(month.formatted(.dateTime.month(.wide)))", .leading)
                Spacer()
                monthFigure(report.income, "came in", .trailing)
            }
            .padding(.top, 10)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func monthFigure(_ amount: Decimal, _ label: String, _ alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(amount.figure(currency)).font(.brand(19, relativeTo: .title3)).lineLimit(1).minimumScaleFactor(0.5)
            Text(label).font(.footnote.weight(.semibold)).opacity(0.8)
        }
        .accessibilityElement(children: .combine)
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

private struct LoanCard: View {
    @ObservedObject var loan: LoanRecord
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            Text(loan.person.prefix(1).uppercased()).font(.brand(15)).foregroundStyle(Color(rgb: 0xFFC55C))
                .frame(width: 40, height: 40).background(Color(rgb: Palette.mix(Palette.navy, 0xFFFFFF, 0.06)), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(loan.direction == .lent ? "\(loan.person) owes you" : "You owe \(loan.person)").fontWeight(.semibold).lineLimit(1)
                if let due = loan.dueAt {
                    Text("\(loan.isOverdue ? "was due" : "due") \(due.formatted(.dateTime.weekday(.wide).day().month()))")
                        .font(.footnote).foregroundStyle(loan.isOverdue ? Color.red : Color.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            Text(loan.status().outstanding.figure(loan.currency)).font(.brand(15)).lineLimit(1)
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

/// A category's part of the month, or of its budget when it has one.
private struct SpendingBar: View {
    let category: String
    let amount: Decimal
    let month: Decimal
    let currency: String
    let limit: Decimal?

    var body: some View {
        let isOver = limit.map { amount > $0 } ?? false, whole = limit ?? month
        let share = whole > 0 ? min(1, NSDecimalNumber(decimal: amount / whole).doubleValue) : 0
        VStack(spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(category.isEmpty ? "Other" : category).fontWeight(.semibold).lineLimit(1)
                if let limit {
                    Text(amount == limit ? "of \(limit.figure(currency))" : isOver ? "\((amount - limit).figure(currency)) over" : "\((limit - amount).figure(currency)) left")
                        .font(.footnote).foregroundStyle(isOver ? Color.red : Color.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(amount.figure(currency)).font(.brand(15)).lineLimit(1)
            }
            Capsule().fill(Color.secondary.opacity(0.18)).frame(height: 9)
                .overlay(alignment: .leading) {
                    GeometryReader { Capsule().fill(isOver ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint)).frame(width: $0.size.width * share) }
                }
                .clipShape(Capsule())
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }
}

struct MonthPicker: View {
    @Binding var month: Date
    var isCompact = false

    var body: some View {
        HStack(spacing: isCompact ? 0 : 8) {
            arrow("Previous month", "chevron.left", by: -1)
            if !isCompact { Spacer() }
            Text(month, format: isCompact ? .dateTime.month(.abbreviated).year() : .dateTime.month(.wide).year())
                .font(isCompact ? .subheadline.weight(.semibold) : .headline)
            if !isCompact { Spacer() }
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
                .font(.brand(14))
                .lineLimit(1).minimumScaleFactor(0.6)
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
