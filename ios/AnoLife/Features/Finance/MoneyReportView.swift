import AnoCore
import Charts
import SwiftUI

struct MoneyReportView: View {
    private struct Bar: Identifiable {
        let month: Date
        let kind: String
        let amount: Double
        var id: String { "\(month)-\(kind)" }
    }

    let currency: String

    @FetchRequest(sortDescriptors: [SortDescriptor(\.date)]) private var transactions: FetchedResults<TransactionRecord>
    @State private var month = Date()
    @State private var file: URL?

    var body: some View {
        let entries = transactions.map(\.entry)
        let report = MoneyReport(entries: entries, currency: currency, period: Calendar.current.dateInterval(of: .month, for: month))
        BrandList {
            Section {
                MonthPicker(month: $month)
                LabeledContent("Income", value: report.income.money(currency))
                LabeledContent("Expenses", value: report.expenses.money(currency))
                LabeledContent("Difference") { Text(report.balance.money(currency)).bold() }
            }
            Section("Expenses by category") {
                ForEach(report.expensesByCategory) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        LabeledContent(item.category.isEmpty ? "No category" : item.category, value: item.amount.money(currency))
                        ProgressView(value: NSDecimalNumber(decimal: item.amount / report.expenses).doubleValue).tint(Theme.highlight)
                            .accessibilityHidden(true)
                    }
                }
                if report.expensesByCategory.isEmpty { Text("No expenses this month").foregroundStyle(Color.secondary) }
            }
            Section("Last six months") {
                Chart(bars(entries)) { bar in
                    BarMark(x: .value("Month", bar.month, unit: .month), y: .value("Amount", bar.amount))
                        .foregroundStyle(by: .value("Kind", bar.kind))
                        .position(by: .value("Kind", bar.kind))
                }
                .chartForegroundStyleScale(["Income": Color.teal, "Expenses": Theme.highlight])
                .frame(height: 200)
                .padding(.vertical, Theme.Spacing.small)
            }
            Section {
                if let file { ShareLink("Export all transactions", item: file) }
            } footer: {
                Text("A CSV file for Numbers or Excel, with every currency. It is not locked with a password.")
            }
        }
        .navigationTitle("Reports")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: transactions.count) { file = try? export() }
    }

    private func bars(_ entries: [MoneyEntry]) -> [Bar] {
        let calendar = Calendar.current
        guard let start = calendar.dateInterval(of: .month, for: month)?.start else { return [] }
        return (-5...0).flatMap { offset -> [Bar] in
            guard let date = calendar.date(byAdding: .month, value: offset, to: start) else { return [] }
            let report = MoneyReport(entries: entries, currency: currency, period: calendar.dateInterval(of: .month, for: date))
            return [Bar(month: date, kind: "Income", amount: NSDecimalNumber(decimal: report.income).doubleValue),
                    Bar(month: date, kind: "Expenses", amount: NSDecimalNumber(decimal: report.expenses).doubleValue)]
        }
    }

    private func export() throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "AnoLife-Transactions.csv")
        try Data(Self.csv(Array(transactions)).utf8).write(to: url, options: .atomic)
        return url
    }

    static func csv(_ transactions: [TransactionRecord]) -> String {
        let rows = transactions.map { item in
            [item.date.map { $0.formatted(.iso8601.year().month().day()) } ?? "", item.kind.title,
             (item.kind == .expense ? -item.amount : item.amount).storedText, item.currency, item.category, item.notes]
        }
        return CSV.text([["Date", "Kind", "Amount", "Currency", "Category", "Description"]] + rows)
    }
}
