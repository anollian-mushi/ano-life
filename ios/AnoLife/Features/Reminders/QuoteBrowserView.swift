import AnoCore
import SwiftUI

/// Every topic of quote, to look through on its own, not only as the quote every hour.
struct QuoteBrowserView: View {
    var body: some View {
        BrandList {
            Section {
                ForEach(Quote.Category.allCases, id: \.self) { category in
                    NavigationLink(category.title) { CategoryQuotesView(category: category) }
                }
            }
        }
        .navigationTitle("Quotes")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Every quotation of one topic. Tap one to see it on its own, share it or hide it.
struct CategoryQuotesView: View {
    let category: Quote.Category

    var body: some View {
        BrandList {
            Section {
                ForEach(Quote.of(category), id: \.text) { quote in
                    NavigationLink {
                        QuoteDetailView(quote: quote)
                    } label: {
                        Text(quote.text).lineLimit(2)
                    }
                }
            }
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
