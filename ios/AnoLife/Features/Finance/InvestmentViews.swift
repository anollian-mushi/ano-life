import AnoCore
import Charts
import SwiftUI

struct InvestmentListView: View {
    let currency: String

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.name)], animation: .snappy) private var investments: FetchedResults<InvestmentRecord>
    @State private var editing: InvestmentRecord?
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        BrandList {
            Section {
                ForEach(investments) { item in
                    Button { editing = item } label: {
                        VStack(alignment: .leading) {
                            LabeledContent(item.name, value: item.value.money(item.currency))
                            Text("Gain or loss \(item.gain.money(item.currency)) · valued \(item.valuedAt?.formatted(date: .abbreviated, time: .omitted) ?? "–")")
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
                if investments.isEmpty { Text("No investments yet").foregroundStyle(Color.secondary) }
            } footer: {
                Text("Values are the ones you entered. AnoLife has no live prices.")
            }
        }
        .navigationTitle("Investments")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add", systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { InvestmentEditorView(item: nil, currency: currency) }
        .sheet(item: $editing) { InvestmentEditorView(item: $0, currency: $0.currency) }
        .errorAlert($errorMessage)
    }
}

private struct InvestmentEditorView: View {
    let item: InvestmentRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var category: String
    @State private var cost: String
    @State private var value: String
    @State private var returns: String
    @State private var currency: String
    @State private var purchasedAt: Date
    @State private var paidFromBalance: Bool
    @State private var notes: String
    @State private var errorMessage: String?

    init(item: InvestmentRecord?, currency: String) {
        self.item = item
        _name = State(initialValue: item?.name ?? "")
        _category = State(initialValue: item?.category ?? "")
        _cost = State(initialValue: item?.cost.fieldText ?? "")
        _value = State(initialValue: item.map { $0.value == 0 ? "0" : $0.value.fieldText } ?? "")
        _returns = State(initialValue: item?.returns.fieldText ?? "")
        _currency = State(initialValue: currency)
        _purchasedAt = State(initialValue: item?.purchasedAt ?? Date())
        _paidFromBalance = State(initialValue: item?.paidFromBalance ?? true)
        _notes = State(initialValue: item?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    TextField("Name", text: $name)
                    SuggestionField(title: "Category", text: $category, suggestions: MoneyCategories.investment)
                    CurrencyPicker(code: $currency)
                }
                Section {
                    AmountField(title: "Paid", text: $cost, currency: currency)
                    AmountField(title: "Value now", text: $value, currency: currency)
                    AmountField(title: "Returns received", text: $returns, currency: currency)
                    DatePicker("Bought on", selection: $purchasedAt, displayedComponents: .date)
                } footer: {
                    Text("Leave the value empty to use what you paid.")
                }
                Section {
                    Toggle("Paid from my recorded balance", isOn: $paidFromBalance)
                } footer: {
                    Text("Turn this off if you bought it with money you never recorded here, or already recorded it as an expense.")
                }
                Section { TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...6) }
            }
            .navigationTitle(item == nil ? "New investment" : "Edit investment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(name.isEmpty || cost.isEmpty) }
            }
            .errorAlert($errorMessage)
        }
    }

    private func save() {
        do {
            let paid = try MoneyInput.amount(cost)
            try MoneyStore(context: context).save(
                item, name: name, category: category, cost: paid, value: value.isEmpty ? paid : MoneyInput.amount(value),
                returns: MoneyInput.amount(returns, emptyIsZero: true), currency: currency, purchasedAt: purchasedAt,
                paidFromBalance: paidFromBalance, notes: notes)
            dismiss()
        } catch {
            errorMessage = error.moneyMessage
        }
    }
}

/// What-if calculations. Nothing here is saved or predicted.
struct SimulatorView: View {
    let currency: String

    @State private var initial = ""
    @State private var monthly = ""
    @State private var years = 10
    @State private var annualReturn = "8"
    @State private var inflation = "4"
    @State private var compounding = InvestmentSimulation.Compounding.monthly

    var body: some View {
        BrandForm {
            Section {
                Label("A what-if, not a forecast. Real returns change every year and you can lose money.", systemImage: "info.circle")
                    .font(.footnote)
            }
            Section("Your assumptions") {
                AmountField(title: "Start with", text: $initial, currency: currency)
                AmountField(title: "Add every month", text: $monthly, currency: currency)
                Stepper("For \(years) years", value: $years, in: 1...InvestmentSimulation.maximumYears)
                AmountField(title: "Return per year", text: $annualReturn, currency: "%")
                AmountField(title: "Inflation per year", text: $inflation, currency: "%")
                Picker("Compounding", selection: $compounding) {
                    ForEach(InvestmentSimulation.Compounding.allCases) { Text($0.title).tag($0) }
                }
            }
            if let results = run(), let last = results.last {
                Section {
                    LabeledContent("Paid in", value: last.paidIn.money(currency))
                    LabeledContent("Growth", value: last.growth.money(currency))
                    LabeledContent("Value") { Text(last.value.money(currency)).bold() }
                    LabeledContent("In today's money", value: last.valueToday.money(currency))
                    chart(results)
                } header: {
                    Text("Hypothetical result after \(years) years")
                } footer: {
                    Text("Monthly payments are made at the end of each month. Taxes and fees are not included.")
                }
            } else {
                Section { Text("Enter an amount to see a result.").foregroundStyle(Color.secondary) }
            }
        }
        .navigationTitle("Investment simulator")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func chart(_ results: [InvestmentSimulation.Year]) -> some View {
        Chart {
            ForEach(results) { year in
                LineMark(x: .value("Year", year.number), y: .value("Amount", NSDecimalNumber(decimal: year.value).doubleValue),
                         series: .value("Series", "Value"))
                    .foregroundStyle(by: .value("Series", "Value"))
                LineMark(x: .value("Year", year.number), y: .value("Amount", NSDecimalNumber(decimal: year.paidIn).doubleValue),
                         series: .value("Series", "Paid in"))
                    .foregroundStyle(by: .value("Series", "Paid in"))
            }
        }
        .chartForegroundStyleScale(["Value": Theme.highlight, "Paid in": Color.secondary])
        .frame(height: 180)
        .padding(.vertical, Theme.Spacing.small)
    }

    private func run() -> [InvestmentSimulation.Year]? {
        guard let start = try? MoneyInput.amount(initial, emptyIsZero: true),
              let added = try? MoneyInput.amount(monthly, emptyIsZero: true),
              let rate = try? MoneyInput.amount(annualReturn, emptyIsZero: true),
              let prices = try? MoneyInput.amount(inflation, emptyIsZero: true),
              start + added > 0, max(start, added) <= MoneyRules.maximum, rate <= 100, prices <= 100 else { return nil }
        return InvestmentSimulation(initial: start, monthly: added, years: years, annualReturn: rate,
                                    inflation: prices, compounding: compounding).run()
    }
}
