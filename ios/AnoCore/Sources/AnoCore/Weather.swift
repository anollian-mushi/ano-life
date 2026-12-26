import Foundation

/// A town the user picked. Its position is rounded, so it says only roughly where it is.
public struct WeatherPlace: Codable, Equatable, Identifiable, Sendable {
    public var name: String
    public var region: String
    public var latitude: Double
    public var longitude: Double

    public init(name: String, region: String, latitude: Double, longitude: Double) {
        (self.name, self.region) = (name, region)
        self.latitude = (latitude * 100).rounded() / 100
        self.longitude = (longitude * 100).rounded() / 100
    }

    public var id: String { "\(latitude),\(longitude),\(name)" }
}

public struct WeatherReport: Codable, Equatable, Sendable {
    public struct Hour: Codable, Equatable, Sendable {
        public var date: Date
        public var temperature: Double
        public var code: Int
        /// In percent.
        public var rainChance: Int?

        public init(date: Date, temperature: Double, code: Int, rainChance: Int?) {
            (self.date, self.temperature, self.code, self.rainChance) = (date, temperature, code, rainChance)
        }
    }

    public struct Day: Codable, Equatable, Sendable {
        /// Midnight at the place.
        public var date: Date
        public var high: Double
        public var low: Double
        public var code: Int
        public var rainChance: Int?
        /// In millimetres.
        public var rain: Double?

        public init(date: Date, high: Double, low: Double, code: Int, rainChance: Int?, rain: Double?) {
            (self.date, self.high, self.low, self.code, self.rainChance, self.rain) = (date, high, low, code, rainChance, rain)
        }
    }

    public var place: String
    public var timeZone: String
    public var fetchedAt: Date
    public var hours: [Hour]
    public var days: [Day]

    public init(place: String, timeZone: String, fetchedAt: Date, hours: [Hour], days: [Day]) {
        (self.place, self.timeZone, self.fetchedAt, self.hours, self.days) = (place, timeZone, fetchedAt, hours, days)
    }

    /// The hour that contains the moment. Nil once the forecast has run out.
    public func hour(at date: Date) -> Hour? { hours.last { $0.date <= date && date < $0.date.addingTimeInterval(3600) } }
    public func day(at date: Date) -> Day? { days.last { $0.date <= date && date < $0.date.addingTimeInterval(90_000) } }

    /// Without internet the saved forecast goes on for its seven days. Forecasts change several times a day, so the user is
    /// told when it is more than a day old.
    public func isOld(at date: Date) -> Bool { abs(date.timeIntervalSince(fetchedAt)) >= 24 * 3600 }

    /// What is still to come, for widgets. They go on without the app being opened.
    public func trimmed(from date: Date) -> WeatherReport {
        var copy = self
        copy.hours = hours.filter { $0.date > date.addingTimeInterval(-3600) }
        copy.days = days.filter { $0.date > date.addingTimeInterval(-86_400) }
        return copy
    }
}

/// The numbers the World Meteorological Organization uses for weather.
public enum WeatherCode {
    public static func text(_ code: Int) -> String {
        switch code {
        case 0: "Clear"
        case 1: "Mostly clear"
        case 2: "Partly cloudy"
        case 3: "Cloudy"
        case 45, 48: "Fog"
        case 51...57: "Drizzle"
        case 61, 80: "Light rain"
        case 63, 66, 81: "Rain"
        case 65, 67, 82: "Heavy rain"
        case 71...77, 85, 86: "Snow"
        case 95...99: "Thunderstorm"
        default: "Unknown"
        }
    }

    public static func symbol(_ code: Int, isNight: Bool = false) -> String {
        switch code {
        case 0, 1: isNight ? "moon.stars.fill" : "sun.max.fill"
        case 2: isNight ? "cloud.moon.fill" : "cloud.sun.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51...57: "cloud.drizzle.fill"
        case 61, 63, 66, 80, 81: "cloud.rain.fill"
        case 65, 67, 82: "cloud.heavyrain.fill"
        case 71...77, 85, 86: "cloud.snow.fill"
        case 95...99: "cloud.bolt.rain.fill"
        default: "cloud.fill"
        }
    }
}

/// Addresses and answers of Open-Meteo, free for personal use and without an account.
public enum OpenMeteo {
    /// ICON, by Germany's weather service. It was the most accurate of eight at Tanzanian airports;
    /// see docs/WEATHER.md.
    static let model = "icon_seamless"

    public static func forecastURL(_ place: WeatherPlace) -> URL? {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            ("latitude", "\(place.latitude)"), ("longitude", "\(place.longitude)"), ("models", model),
            ("timezone", "auto"), ("timeformat", "unixtime"), ("forecast_days", "7"),
            ("hourly", "temperature_2m,weather_code,precipitation_probability"),
            ("daily", "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum"),
        ].map { URLQueryItem(name: $0.0, value: $0.1) }
        return components?.url
    }

    public static func searchURL(_ name: String) -> URL? {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [URLQueryItem(name: "name", value: name), URLQueryItem(name: "count", value: "15"), URLQueryItem(name: "language", value: "en")]
        return components?.url
    }

    public static func report(_ data: Data, place: WeatherPlace, now: Date = Date()) throws -> WeatherReport {
        struct Answer: Decodable {
            struct Hourly: Decodable {
                let time: [Double]
                let temperature_2m: [Double?]
                let weather_code: [Int?]
                let precipitation_probability: [Int?]?
            }
            struct Daily: Decodable {
                let time: [Double]
                let weather_code: [Int?]
                let temperature_2m_max: [Double?]
                let temperature_2m_min: [Double?]
                let precipitation_probability_max: [Int?]?
                let precipitation_sum: [Double?]?
            }
            let timezone: String
            let hourly: Hourly
            let daily: Daily
        }
        let answer = try JSONDecoder().decode(Answer.self, from: data)
        /// Lists can be shorter than promised, and single values can be missing.
        func value<Value>(_ list: [Value?]?, _ index: Int) -> Value? {
            guard let list, list.indices.contains(index) else { return nil }
            return list[index]
        }
        let hourly = answer.hourly, daily = answer.daily
        return WeatherReport(
            place: place.name, timeZone: answer.timezone, fetchedAt: now,
            hours: hourly.time.indices.compactMap { index in
                guard let temperature = value(hourly.temperature_2m, index), let code = value(hourly.weather_code, index) else { return nil }
                return .init(date: Date(timeIntervalSince1970: hourly.time[index]), temperature: temperature, code: code,
                             rainChance: value(hourly.precipitation_probability, index))
            },
            days: daily.time.indices.compactMap { index in
                guard let high = value(daily.temperature_2m_max, index), let low = value(daily.temperature_2m_min, index),
                      let code = value(daily.weather_code, index) else { return nil }
                return .init(date: Date(timeIntervalSince1970: daily.time[index]), high: high, low: low, code: code,
                             rainChance: value(daily.precipitation_probability_max, index), rain: value(daily.precipitation_sum, index))
            })
    }

    public static func places(_ data: Data) throws -> [WeatherPlace] {
        struct Answer: Decodable {
            struct Result: Decodable {
                let name: String
                let latitude: Double
                let longitude: Double
                let country: String?
                let admin1: String?
            }
            /// Missing when nothing was found.
            let results: [Result]?
        }
        var seen = Set<String>()
        return (try JSONDecoder().decode(Answer.self, from: data).results ?? []).map { item in
            WeatherPlace(name: item.name, region: [item.admin1, item.country].compactMap { $0 }.filter { $0 != item.name }.joined(separator: ", "),
                         latitude: item.latitude, longitude: item.longitude)
        }.filter { seen.insert($0.id).inserted }
    }
}
