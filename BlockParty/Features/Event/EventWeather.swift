//
//  EventWeather.swift
//  Block Party — the weather an Event page's Location shows (BP app inside-cards 38): Apple Weather's forecast for
//  one hour at the Event's spot (`EventWhen.weatherHour`), as Luma shows it, with Apple's Weather mark and its legal
//  page, which Apple asks every app that shows its weather to show. No mark, no weather.
//

import CoreLocation
import SwiftUI
import WeatherKit

struct EventWeather {
    /// WeatherKit's SF Symbol for the hour ("cloud.moon").
    let symbol: String
    /// "22°", in the phone's unit.
    let temperature: String
    /// What VoiceOver says: "Snow, 22 degrees Fahrenheit".
    let spoken: String
    /// Apple's Weather mark for a light ground (the map's).
    let mark: UIImage
    let legal: URL

    /// The hour's forecast and Apple's mark, or nil when either fails (logged: a page that quietly shows no weather
    /// would go unnoticed).
    static func load(at spot: CLLocationCoordinate2D, hour: Date) async -> EventWeather? {
        let service = WeatherService.shared
        let place = CLLocation(latitude: spot.latitude, longitude: spot.longitude)
        do {
            async let hours = service.weather(for: place, including: .hourly(startDate: hour, endDate: hour.addingTimeInterval(3600)))
            async let credit = service.attribution
            guard let forecast = try await hours.first else { return nil }
            let attribution = try await credit
            let (data, _) = try await URLSession.shared.data(from: attribution.combinedMarkLightURL)
            guard let mark = UIImage(data: data) else { return nil }
            return EventWeather(symbol: forecast.symbolName, temperature: degrees(forecast.temperature),
                                spoken: "\(forecast.condition.description), \(forecast.temperature.formatted(.measurement(width: .wide, usage: .weather, numberFormatStyle: .number.precision(.fractionLength(0)))))",
                                mark: mark, legal: attribution.legalPageURL)
        } catch {
            Log.network("EventWeather: \(error)")
            return nil
        }
    }

    #if DEBUG
    /// `-event-weather`'s hour: snow at 22°, under a drawn copy of Apple's mark.
    @MainActor static var sample: EventWeather {
        let mark = ImageRenderer(content: HStack(spacing: 1) {
            Image(systemName: "applelogo").font(.glyph(30))
            Text("Weather").appleFont(36, weight: .medium)
        }.foregroundStyle(.black))
        mark.scale = 3
        return EventWeather(symbol: "cloud.snow", temperature: "22°", spoken: "Snow, 22 degrees Fahrenheit",
                            mark: mark.uiImage ?? UIImage(), legal: URL(string: "https://weatherkit.apple.com/legal-attribution.html")!)
    }
    #endif

    /// Luma's narrow temperature in whole degrees, in the unit the phone's region uses: "22°" in the US, "-6°C" in
    /// Britain (as Luma's "17°C").
    static func degrees(_ temperature: Measurement<UnitTemperature>, locale: Locale = .current) -> String {
        temperature.formatted(.measurement(width: .narrow, usage: .weather, numberFormatStyle: .number.precision(.fractionLength(0)))
            .locale(locale))
    }
}
