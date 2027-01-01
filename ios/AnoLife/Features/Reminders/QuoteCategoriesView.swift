import AnoCore
import SwiftUI

/// Turns topics of the quote every hour on and off. Off by default: saints and spiritual teachers,
/// the Bible and the Quran, unless AnoFaith turned the Bible on already.
struct QuoteCategoriesView: View {
    @EnvironmentObject private var services: AppServices
    @AppStorage(SettingsKey.hourlyQuoteCategories) private var stored: String?
    @AppStorage(SettingsKey.faithEnabled) private var faithIsOn = true

    private var chosen: Set<Quote.Category> { Quote.Category.chosen(stored, faithEnabled: faithIsOn) }

    var body: some View {
        BrandForm {
            Section {
                ForEach(Quote.Category.allCases, id: \.self) { category in
                    Toggle(category.title, isOn: Binding(
                        get: { chosen.contains(category) },
                        set: { isOn in
                            var set = chosen
                            if isOn { set.insert(category) } else { set.remove(category) }
                            guard !set.isEmpty else { return }
                            stored = set.map(\.rawValue).sorted().joined(separator: ",")
                            services.refresh()
                        }))
                }
            } footer: {
                Text("A topic that is off is left out of the quote every hour. At least one must stay on.")
            }
        }
        .navigationTitle("Topics")
        .navigationBarTitleDisplayMode(.inline)
    }
}
