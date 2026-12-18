//
//  EventWeather.swift
//  Block Party — the weather an Event page's Location shows (BP app inside-cards 38): Apple Weather's forecast for
//  one hour at the Event's spot (`EventWhen.weatherHour`), as Luma shows it, with Apple's Weather mark and its legal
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
    /// Apple's Weather mark: for a light ground (the map's), or the white one for a dark ground (the photo page's
    /// chip, inside-cards 42).
    let mark: UIImage
    let legal: URL

    /// The hour's forecast and Apple's mark, or nil when either fails (logged: a page that quietly shows no weather
    /// would go unnoticed). `day`: the high of `hour`'s day instead, for an all-day Event on the photo page
    /// (inside-cards 42), with Apple's mark for a dark ground.
    static func load(at spot: CLLocationCoordinate2D, hour: Date, day: Bool = false, dark: Bool = false) async -> EventWeather? {
        await read(at: spot, dark: dark) { service, place in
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
    /// "Happening tomorrow".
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
    private static func read(at spot: CLLocationCoordinate2D, dark: Bool = false,
                             _ forecast: (WeatherService, CLLocation) async throws -> (String, Measurement<UnitTemperature>, WeatherCondition)?)
        async -> EventWeather? {
        let service = WeatherService.shared
        do {
            async let credit = service.attribution
            guard let (symbol, temperature, condition) = try await forecast(service, CLLocation(latitude: spot.latitude, longitude: spot.longitude))
            else { return nil }
            let attribution = try await credit
            let (data, _) = try await URLSession.shared.data(from: dark ? attribution.combinedMarkDarkURL
                                                                        : attribution.combinedMarkLightURL)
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
    @MainActor static func sample(dark: Bool = false) -> EventWeather {
        func drawn(_ ink: Color) -> UIImage {
            let mark = ImageRenderer(content: HStack(spacing: 1) {
                Image(systemName: "applelogo").font(.glyph(30))
                Text("Weather").appleFont(36, weight: .medium)
            }.foregroundStyle(ink))
            mark.scale = 3
            return mark.uiImage ?? UIImage()
        }
        return EventWeather(symbol: "cloud.snow", temperature: "22°", spoken: "Snow, 22 degrees Fahrenheit",
                            mark: drawn(dark ? .white : .black), legal: URL(string: "https://weatherkit.apple.com/legal-attribution.html")!)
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
    /// In from the map's left: the Event page's 10.5; none after the map card's ⓘ.
    var lead: CGFloat = EventLook.weatherMarkInset

    var body: some View {
        Button {
            InAppBrowser.open(weather.legal)
        } label: {
            HStack(alignment: .bottom, spacing: EventLook.weatherLegalGap) {
                Image(uiImage: weather.mark)
                    .resizable()
                    .scaledToFit()
                    .frame(height: EventLook.weatherMark)
                Text("Legal")
                    .appleFont(EventLook.weatherLegal, weight: .medium)
                    .underline()
                    .foregroundStyle(Hue.ink.onLightCanvas.opacity(0.55))
            }
            .padding(.leading, lead)
            .padding(.trailing, EventLook.weatherMarkInset)
            .padding(.bottom, EventLook.weatherMarkFoot)
            .frame(minHeight: MeetupPillStyle.minTarget, alignment: .bottomLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
        .accessibilityLabel("Apple Weather, Legal")
        .transition(.opacity)
    }
}

/// The weather in Search's map card pill's words (happening-now 12): WeatherKit's symbol in its own colours, then the
/// temperature. Its caller gives it `MeetupPillStyle` at the map card's size; the Event page's photo top too
/// (inside-cards 42).
struct WeatherPillWords: View {
    let weather: EventWeather

    var body: some View {
        HStack(spacing: NowMapFrame.weatherGap) {
            Image(systemName: weather.symbol)
                .symbolRenderingMode(.multicolor)
                .font(.glyph(NowMapFrame.weatherGlyph))
            Text(weather.temperature).font(.displaySemi(NowMapFrame.pillWords))
        }
    }
}

/// Apple's mark for a dark ground and Legal in the photo credit's chip, beside the weather pill on a photo Event
/// page (inside-cards 42); Legal opens Apple's legal page in the in-app browser.
struct WeatherChip: View {
    let weather: EventWeather
    /// Apple's mark, 47 pt wide: its 231 x 42 file.
    static let markWidth: CGFloat = 47
    static let gap: CGFloat = 7

    var body: some View {
        Button {
            InAppBrowser.open(weather.legal)
        } label: {
            HStack(spacing: Self.gap) {
                Image(uiImage: weather.mark)
                    .resizable()
                    .scaledToFit()
                    .frame(width: Self.markWidth)
                Text("Legal").underline()
            }
            .creditChip()
            .frame(minHeight: MeetupPillStyle.minTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
        .accessibilityLabel("Apple Weather, Legal")
    }
}
