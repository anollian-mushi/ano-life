import AnoCore
import SwiftUI

extension Decimal {
    /// Whole amounts are shown without decimals, others with the usual number for the currency.
    func money(_ code: String) -> String {
        let decimals = self == rounded(0) ? 0 : (Currency(code: code)?.decimals ?? 2)
        return formatted(.currency(code: code).precision(.fractionLength(decimals)))
    }

    /// The same without the currency, for places that name it once.
    func figure(_ code: String) -> String {
        let decimals = self == rounded(0) ? 0 : (Currency(code: code)?.decimals ?? 2)
        // A real minus sign, which is as high as the figures.
        return formatted(.number.precision(.fractionLength(decimals))).replacingOccurrences(of: "-", with: "\u{2212}")
    }

    /// Text to put into a field for editing.
    var fieldText: String {
        self == 0 ? "" : formatted(.number.grouping(.never).precision(.fractionLength(0...12)))
    }
}

extension Error {
    var moneyMessage: String {
        switch self {
        case let error as MoneyError:
            switch error {
            case .amountNotPositive: "Enter an amount above zero."
            case .amountTooLarge: "That amount is too large."
            case .unknownCurrency: "Use a three-letter currency code, such as TZS."
            }
        case is MoneyStore.SavingError: "You can't take out more than you have saved."
        case let error as MoneyStore.LoanError:
            switch error {
            case .moreThanOwed: "That is more than what is still owed."
            case .invalidInterest: "Enter an interest above zero, up to 1000 %."
            }
        default: userMessage
        }
    }
}

enum MoneyInput {
    /// Throws for anything that is not a number, so a typing mistake is never saved as another amount.
    static func amount(_ text: String, emptyIsZero: Bool = false) throws -> Decimal {
        if emptyIsZero, text.trimmingCharacters(in: .whitespaces).isEmpty { return 0 }
        guard let value = Decimal(userInput: text) else { throw MoneyError.amountNotPositive }
        return value
    }
}

struct AmountField: View {
    let title: String
    @Binding var text: String
    var currency: String?
    @FocusState private var isFocused: Bool

    var body: some View {
        // Not a LabeledContent: that adds its title to each part, so VoiceOver said it twice.
        HStack {
            Text(title).accessibilityHidden(true)
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .focused($isFocused)
                .multilineTextAlignment(.trailing)
                .accessibilityLabel(title)
                .accessibilityHint(currency ?? "")
            if let currency { Text(currency).foregroundStyle(Color.secondary).accessibilityHidden(true) }
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        // The number keyboard has no return key. Only the active field adds the button.
        .toolbar {
            if isFocused {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isFocused = false }
                }
            }
        }
    }
}

struct CurrencyPicker: View {
    var title = "Currency"
    @Binding var code: String

    var body: some View {
        Picker(title, selection: $code) {
            ForEach(codes, id: \.self) { code in
                Text("\(code) – \(Locale.current.localizedString(forCurrencyCode: code) ?? code)").tag(code)
            }
        }
        .pickerStyle(.navigationLink)
    }

    private var codes: [String] {
        let common = Currency.common.map(\.code)
        let others = Set(Locale.commonISOCurrencyCodes + [code]).subtracting(common).filter { Currency(code: $0) != nil }.sorted()
        return common + others
    }
}

enum MoneyCategories {
    static let expense = ["Food", "Transport", "Rent", "Utilities", "Airtime and data", "Health", "Education", "Family", "Church", "Clothing", "Entertainment"]
    static let income = ["Salary", "Business", "Gift", "Interest"]
    static let investment = ["Shares", "Bonds", "Fund", "Land", "Business", "Crypto"]
}

/// Free text with a menu of suggestions.
struct SuggestionField: View {
    let title: String
    @Binding var text: String
    let suggestions: [String]

    var body: some View {
        HStack {
            TextField(title, text: $text)
            Menu {
                ForEach(Set(suggestions).filter { !$0.isEmpty }.sorted(), id: \.self) { name in
                    Button(name) { text = name }
                }
            } label: {
                Label("Choose: \(title)", systemImage: "tag").labelStyle(.iconOnly)
            }
        }
    }
}
