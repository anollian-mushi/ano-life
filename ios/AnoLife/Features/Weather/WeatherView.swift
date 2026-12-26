import AnoCore
import SwiftUI

/// The chosen town and its last forecast.
@MainActor
final class WeatherStore: ObservableObject {
    static let shared = WeatherStore()
    nonisolated private static let file = OfflineCopy<WeatherReport>(name: "weather")

    /// Also read for widgets.
    nonisolated static var saved: WeatherReport? {
        guard place != nil, var report = file.load() else { return nil }
        #if DEBUG
        // A UI test cannot wait for days.
        if let days = ProcessInfo.processInfo.environment["uiTestForecastAge"].flatMap(Double.init) { report.fetchedAt.addTimeInterval(-days * 86_400) }
        #endif
        return report
    }

    nonisolated static var place: WeatherPlace? {
        UserDefaults.standard.data(forKey: SettingsKey.weatherPlace).flatMap { try? JSONDecoder().decode(WeatherPlace.self, from: $0) }
    }

    @Published private(set) var report = WeatherStore.saved
    @Published private(set) var place = WeatherStore.place
    @Published private(set) var message: String?
    private var isLoading = false

    nonisolated static var web: WebService {
        #if DEBUG
        if let test = LaunchOptions.testWeb { return test }
        #endif
        return WebService()
    }

    /// Nil turns the weather off and forgets the town.
    func choose(_ new: WeatherPlace?) {
        UserDefaults.standard.set(new.flatMap { try? JSONEncoder().encode($0) }, forKey: SettingsKey.weatherPlace)
        place = new
        report = nil
        message = nil
        Self.file.remove()
    }

    /// Asks for a new forecast when the last one is an hour old.
    func refresh(force: Bool = false) async {
        guard let place, !isLoading else { return }
        if !force, let report, abs(report.fetchedAt.timeIntervalSinceNow) < 3600 { return }
        guard let url = OpenMeteo.forecastURL(place) else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let fresh = try OpenMeteo.report(await Self.web.get(url), place: place)
            // The user may have picked another town meanwhile.
            guard place == self.place else { return }
            Self.file.save(fresh)
            report = fresh
            message = nil
        } catch where error.isCancelled {
        } catch {
            message = error is DecodingError ? "The weather service didn't answer as expected. Try again later." : error.discoverMessage
        }
    }
}

/// The temperature beside the greeting on Home.
struct WeatherButton: View {
    let now: Date
    @ObservedObject private var store = WeatherStore.shared
    @EnvironmentObject private var services: AppServices
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationLink {
            WeatherView()
        } label: {
            if let report = store.report, let hour = report.hour(at: now) {
                let age = WeatherFormat.age(report, at: now)
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: WeatherCode.symbol(hour.code, isNight: WeatherFormat.isNight(hour.date, report.timeZone)))
                        Text(WeatherFormat.degrees(hour.temperature)).font(.brand(18, relativeTo: .title3))
                    }
                    Text(age ?? report.place).font(.caption2).opacity(0.8).lineLimit(1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Weather in \(report.place): \(WeatherFormat.degrees(hour.temperature)), \(WeatherCode.text(hour.code))" + (age.map { ". Forecast \($0)" } ?? ""))
            } else {
                Label(store.place == nil ? "Weather" : "Connect for weather", systemImage: "cloud.sun").font(.subheadline)
            }
        }
        .padding(.horizontal, 13).padding(.vertical, 8)
        .background(Color(rgb: Palette.night).opacity(0.6), in: RoundedRectangle(cornerRadius: 18))
        .buttonStyle(.plain)
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await store.refresh()
            services.refresh()
        }
    }
}

struct WeatherView: View {
    @ObservedObject private var store = WeatherStore.shared
    @EnvironmentObject private var services: AppServices
    @State private var isChoosing = false

    var body: some View {
        BrandList {
            if let report = store.report {
                let now = Date(), zone = TimeZone(identifier: report.timeZone) ?? .current
                let hours = report.hours.filter { $0.date > now }.prefix(24), days = report.days.filter { $0.date > now.addingTimeInterval(-86_400) }
                if let hour = report.hour(at: now) {
                    Section {
                        VStack(spacing: 6) {
                            Image(systemName: WeatherCode.symbol(hour.code, isNight: WeatherFormat.isNight(hour.date, report.timeZone)))
                                .font(.system(size: 52)).foregroundStyle(Theme.highlight)
                            Text(WeatherFormat.degrees(hour.temperature)).font(.brand(56, relativeTo: .largeTitle))
                            Text(WeatherCode.text(hour.code)).font(.title3)
                            if let rain = hour.rainChance { Text("Chance of rain this hour: \(rain)%").foregroundStyle(Color.secondary) }
                            if let age = WeatherFormat.age(report, at: now) {
                                Label("\(age), shown without internet", systemImage: "wifi.slash").font(.footnote.weight(.semibold)).foregroundStyle(Color.secondary).padding(.top, 4)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    }
                } else {
                    Section { Text("The saved forecast has run out. Connect to the internet and pull down to update it.") }
                }
                if !hours.isEmpty { Section("Next hours") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 18) {
                            ForEach(hours, id: \.date) { hour in
                                VStack(spacing: 6) {
                                    Text(hour.date.formatted(format(.dateTime.hour(), zone))).font(.caption)
                                    Image(systemName: WeatherCode.symbol(hour.code, isNight: WeatherFormat.isNight(hour.date, report.timeZone)))
                                        .foregroundStyle(Theme.highlight).frame(height: 24)
                                    Text(WeatherFormat.degrees(hour.temperature)).bold()
                                    Text(hour.rainChance.map { "\($0)%" } ?? "–").font(.caption2).foregroundStyle(Color.secondary)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                } }
                if !days.isEmpty { Section("Next days") {
                    ForEach(days, id: \.date) { day in
                        HStack {
                            Text(day.date.formatted(format(.dateTime.weekday(.wide), zone)))
                            Spacer()
                            if let rain = day.rainChance { Text("\(rain)%").font(.footnote).foregroundStyle(Color.secondary).accessibilityLabel("Chance of rain \(rain) percent") }
                            Image(systemName: WeatherCode.symbol(day.code)).foregroundStyle(Theme.highlight).frame(width: 30).accessibilityLabel(WeatherCode.text(day.code))
                            Text("\(WeatherFormat.degrees(day.low)) – \(WeatherFormat.degrees(day.high))").monospacedDigit().frame(width: 90, alignment: .trailing)
                        }
                        .accessibilityElement(children: .combine)
                    }
                } }
            }
            Section {
                Button(store.place == nil ? "Choose your town" : "Change town", systemImage: "mappin.and.ellipse") { isChoosing = true }
                if store.place != nil {
                    Button("Turn weather off", systemImage: "xmark.circle", role: .destructive) {
                        store.choose(nil)
                        services.refresh()
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if let message = store.message { Text(message).foregroundStyle(store.report?.hour(at: Date()) == nil ? Color.red : Color.secondary) }
                    if let report = store.report { Text("Updated \(report.fetchedAt.formatted(date: .abbreviated, time: .shortened)). A forecast is an estimate. It is kept for seven days without internet; rain is the least certain in the last ones.") }
                    Text("AnoLife doesn't use your location. Only the approximate position of the town you choose is sent.")
                    if let url = URL(string: "https://open-meteo.com/") { Link("Weather data by Open-Meteo.com (CC BY 4.0), from Germany's DWD ICON model", destination: url) }
                }
            }
        }
        .navigationTitle(store.place?.name ?? "Weather")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await update(force: true) }
        .task { await update() }
        .sheet(isPresented: $isChoosing) {
            PlacePicker { place in
                store.choose(place)
                Task { await update(force: true) }
            }
        }
    }

    private func update(force: Bool = false) async {
        await store.refresh(force: force)
        services.refresh()
    }

    /// Times are those of the town, not of the iPhone. Not for `Text(_:format:)`, which puts the iPhone's zone back.
    private func format(_ style: Date.FormatStyle, _ zone: TimeZone) -> Date.FormatStyle {
        var style = style
        style.timeZone = zone
        return style
    }
}

private struct PlacePicker: View {
    let choose: (WeatherPlace) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var places: [WeatherPlace] = []
    @State private var message: String?

    var body: some View {
        NavigationStack {
            BrandList(places) { place in
                Button {
                    choose(place)
                    dismiss()
                } label: {
                    VStack(alignment: .leading) {
                        Text(place.name).foregroundStyle(Color.primary)
                        Text(place.region).font(.footnote).foregroundStyle(Color.secondary)
                    }
                }
            }
            .overlay {
                if places.isEmpty {
                    ContentUnavailableView("Find your town", systemImage: "mappin.and.ellipse", description: Text(message ?? "Type its name above."))
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Town or city")
            .task(id: query) {
                let name = query.trimmingCharacters(in: .whitespaces)
                guard name.count >= 2, let url = OpenMeteo.searchURL(name) else {
                    places = []
                    return
                }
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                do {
                    places = try OpenMeteo.places(await WeatherStore.web.get(url))
                    message = "Nothing found. Check the spelling."
                } catch where error.isCancelled {
                } catch {
                    places = []
                    message = error is DecodingError ? "The search didn't answer as expected." : error.discoverMessage
                }
            }
            .navigationTitle("Choose your town")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}
