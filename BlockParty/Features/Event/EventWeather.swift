//
//  EventWeather.swift
//  Block Party — the weather an Event page's small map shows (BP app inside-cards 38 and 48): Apple Weather's forecast
//  for one hour at the Event's spot (`EventWhen.weatherHour`), in the map's glass chip (`MapGlassChip`), with Apple's Weather mark and its legal
//  page, which Apple asks every app that shows its weather to show. No mark, no weather. Search's map card shows the
//  Town's weather now the same way (happening-now 12).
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
    /// Apple's Weather mark, for a light ground: it sits on the map.
    let mark: UIImage
    let legal: URL

    /// The hour's forecast and Apple's mark, or nil when either fails (logged: a page that quietly shows no weather
    /// would go unnoticed). `day`: the high of `hour`'s day instead, for an all-day Event on the photo page
    /// (inside-cards 42).
    static func load(at spot: CLLocationCoordinate2D, hour: Date, day: Bool = false) async -> EventWeather? {
        await read(at: spot) { service, place in
            if day {
                guard let start = Town.gregorian.dateInterval(of: .day, for: hour)?.start,
                      let end = Town.gregorian.date(byAdding: .day, value: 1, to: start),
                      let high = try await service.weather(for: place, including: .daily(startDate: start, endDate: end)).first
                else { return nil }
                return (high.symbolName, high.highTemperature, high.condition)
            }
            guard let forecast = try await service.weather(for: place, including: .hourly(startDate: hour, endDate: hour.addingTimeInterval(3600))).first
            else { return nil }
            return (forecast.symbolName, forecast.temperature, forecast.condition)
        }
    }

    /// Search's map card (happening-now 12): the weather now at `spot`, or tomorrow's high once the card says
    /// "Tomorrow".
    static func town(at spot: CLLocationCoordinate2D, tomorrow: Bool) async -> EventWeather? {
        await read(at: spot) { service, place in
            if tomorrow {
                let days = try await service.weather(for: place, including: .daily)
                guard let day = days.first(where: { Calendar.current.isDateInTomorrow($0.date) }) else { return nil }
                return (day.symbolName, day.highTemperature, day.condition)
            }
            let now = try await service.weather(for: place, including: .current)
            return (now.symbolName, now.temperature, now.condition)
        }
    }

    /// The town's days from `PostLines.weatherFrom` to today, for the line after a post (BP app backlog 72); nil when
    /// the read fails, logged.
    static func days(at spot: CLLocationCoordinate2D, now: Date = Date()) async -> [PostLines.WeatherDay]? {
        let end = Town.gregorian.date(byAdding: .day, value: 1, to: now) ?? now
        do {
            let days = try await WeatherService.shared.weather(
                for: CLLocation(latitude: spot.latitude, longitude: spot.longitude),
                including: .daily(startDate: PostLines.weatherFrom(now), endDate: end))
            let storms: Set<WeatherCondition> = [.thunderstorms, .isolatedThunderstorms, .scatteredThunderstorms,
                                                 .strongStorms]
            let rains: Set<WeatherCondition> = [.rain, .heavyRain, .drizzle]
            return days.map { day in
                PostLines.WeatherDay(day: Town.day(day.date),
                                     snow: day.precipitationAmountByType.snowfallAmount.amount.converted(to: .inches).value,
                                     low: day.lowTemperature.converted(to: .fahrenheit).value,
                                     high: day.highTemperature.converted(to: .fahrenheit).value,
                                     storm: storms.contains(day.condition), rain: rains.contains(day.condition))
            }
        } catch {
            Log.network("EventWeather: the days for a post's line: \(error)")
            return nil
        }
    }

    /// One forecast (symbol, temperature, condition) at `spot`, with Apple's mark; nil when either fails, logged.
    private static func read(at spot: CLLocationCoordinate2D,
                             _ forecast: (WeatherService, CLLocation) async throws -> (String, Measurement<UnitTemperature>, WeatherCondition)?)
        async -> EventWeather? {
        let service = WeatherService.shared
        do {
            async let credit = service.attribution
            guard let (symbol, temperature, condition) = try await forecast(service, CLLocation(latitude: spot.latitude, longitude: spot.longitude))
            else { return nil }
            let attribution = try await credit
            let (data, _) = try await URLSession.shared.data(from: attribution.combinedMarkLightURL)
            guard let mark = UIImage(data: data) else { Log.network("EventWeather: Apple's mark didn't read"); return nil }
            return EventWeather(symbol: symbol, temperature: degrees(temperature),
                                spoken: "\(condition.description), \(temperature.formatted(.measurement(width: .wide, usage: .weather, numberFormatStyle: .number.precision(.fractionLength(0)))))",
                                mark: mark, legal: attribution.legalPageURL)
        } catch {
            Log.network("EventWeather: \(error)")
            return nil
        }
    }

    #if DEBUG
    /// `-event-weather`'s hour: snow at 22°, under a drawn copy of Apple's mark.
    @MainActor static func sample() -> EventWeather {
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

/// Apple's Weather mark and its Legal link, on a map's bottom left wherever its weather shows (Event page, Search's map
/// card): Apple asks every app that shows its weather to show both.
struct WeatherCredit: View {
    let weather: EventWeather
    /// At the top right of Search's map, before its ⓘ (BP app backlog 148); else at the foot of the Event page's map.
    /// On top only the word opens Apple's page: a tap on the mark is the map's, so fewer fingers land there by accident.
    var onTop = false

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 0) {
            if onTop { mark.allowsHitTesting(false) }
            Button {
                InAppBrowser.open(weather.legal)
            } label: {
                HStack(alignment: .bottom, spacing: 0) {
                    if !onTop { mark }
                    Text("Legal")
                        .appleFont(EventLook.weatherLegal, weight: .medium)
                        .underline()
                        .foregroundStyle(Hue.ink.onLightCanvas.opacity(0.55))
                        // The mark's foot on the word's, on top too, where the word's button is 44 pt tall.
                        .alignmentGuide(.lastTextBaseline) { $0[.bottom] }
                }
                .padding(.horizontal, onTop ? 0 : EventLook.weatherMarkInset)
                .padding(.bottom, onTop ? 0 : EventLook.weatherMarkFoot)
                .frame(minHeight: MeetupPillStyle.minTarget, alignment: onTop ? .leading : .bottomLeading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.dim))
            .accessibilityLabel("Apple Weather, Legal")
        }
        .transition(.opacity)
    }

    private var mark: some View {
        Image(uiImage: weather.mark)
            .resizable()
            .scaledToFit()
            .frame(height: EventLook.weatherMark)
            .padding(.trailing, EventLook.weatherLegalGap)
            .accessibilityHidden(true)
    }
}
