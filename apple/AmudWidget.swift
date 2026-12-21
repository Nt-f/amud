import SwiftUI
import WidgetKit

// Amud's widgets. They read the timeline the app writes (buildWidgetTimeline
// in widget_snapshot.dart): entries that change at each zman and at dawn and
// sunset, every word already in the reader's language. This file is built
// for the iPhone and iPad widgets, the Mac's and the watch's; the watch keeps
// its own faces (accessory families only).

struct AmudWidgetEntry: TimelineEntry {
    let date: Date
    let value: AmudEntry
    let location: String
    var labels: [String: String] = [:]

    func label(_ key: String, _ fallback: String) -> String {
        let l = labels[key] ?? ""
        return l.isEmpty ? fallback : l
    }
    var stale: Bool { value.at == 0 }
}

struct AmudProvider: TimelineProvider {
    func placeholder(in context: Context) -> AmudWidgetEntry { AmudWidgetEntry(date: Date(), value: .stale, location: "") }
    func getSnapshot(in context: Context, completion: @escaping (AmudWidgetEntry) -> Void) {
        let timeline = AmudTimeline.load()
        completion(AmudWidgetEntry(date: Date(), value: timeline?.active() ?? .stale, location: timeline?.location ?? "", labels: timeline?.labels ?? [:]))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<AmudWidgetEntry>) -> Void) {
        let loaded = AmudTimeline.load()
        guard let data = loaded, data.validUntil > Date().timeIntervalSince1970 * 1000 else {
            // Run out: ask for the app, in the reader's language if it has ever said.
            let stale = AmudWidgetEntry(date: Date(), value: .stale, location: loaded?.location ?? "", labels: loaded?.labels ?? [:])
            completion(Timeline(entries: [stale], policy: .after(Date().addingTimeInterval(3600))))
            return
        }
        let labels = data.labels ?? [:]
        var entries = [AmudWidgetEntry(date: Date(), value: data.active() ?? .stale, location: data.location, labels: labels)]
        for entry in data.entries where entry.at > Date().timeIntervalSince1970 * 1000 {
            entries.append(AmudWidgetEntry(date: Date(timeIntervalSince1970: entry.at / 1000), value: entry, location: data.location, labels: labels))
        }
        entries.append(AmudWidgetEntry(date: Date(timeIntervalSince1970: data.validUntil / 1000), value: .stale, location: data.location, labels: labels))
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Pieces

/// What a widget sits on: on iOS 17 and later the system's own background,
/// which iOS 26 draws as glass in its clear and tinted looks.
extension View {
    @ViewBuilder func amudBackground() -> some View {
        if #available(iOSApplicationExtension 17.0, macOSApplicationExtension 14.0, watchOSApplicationExtension 10.0, *) {
            self.containerBackground(for: .widget) { Color.clear }
        } else {
            self.padding(8)
        }
    }

    /// Marks the parts the system tints in the tinted and clear looks.
    @ViewBuilder func accent() -> some View {
        if #available(iOSApplicationExtension 16.0, macOSApplicationExtension 13.0, watchOSApplicationExtension 9.0, *) {
            self.widgetAccentable()
        } else {
            self
        }
    }
}

/// The time left until the next zman, counting down by itself.
struct Countdown: View {
    let entry: AmudWidgetEntry
    var body: some View {
        if let at = entry.value.nextZmanDate, at > entry.date {
            Text(at, style: .timer).monospacedDigit()
        } else {
            Text(entry.value.nextZmanTime)
        }
    }
}

/// A ring that fills from the last zman to the next, by itself.
struct ZmanRing<Label: View>: View {
    let entry: AmudWidgetEntry
    @ViewBuilder let label: () -> Label
    var body: some View {
        if #available(iOSApplicationExtension 16.0, macOSApplicationExtension 13.0, watchOSApplicationExtension 9.0, *),
           let next = entry.value.nextZmanDate, next > entry.date {
            let start = min(entry.value.prevZmanDate ?? entry.date, entry.date)
            ProgressView(timerInterval: start...next, countsDown: false) { EmptyView() } currentValueLabel: { label() }
                .progressViewStyle(.circular)
                .accent()
        } else {
            label()
        }
    }
}

/// Opens the app at amud://[route].
func amudURL(_ route: String) -> URL { URL(string: "amud://\(route)")! }

/// A button-like link, in medium and large widgets.
struct Pill: View {
    let title: String
    let route: String
    var prominent = false
    var body: some View {
        Link(destination: amudURL(route)) {
            Text(title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().fill(prominent ? Color.accentColor : Color.primary.opacity(0.1)))
                .foregroundColor(prominent ? .white : .primary)
        }
        .accent()
    }
}

/// The day's times in a row, the ones gone dimmed.
struct DayRow: View {
    let entry: AmudWidgetEntry
    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(entry.value.dayTimes ?? [], id: \.self) { t in
                VStack(spacing: 1) {
                    Text(t.label).font(.caption2).lineLimit(1).minimumScaleFactor(0.6)
                    Text(t.time).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity)
                .opacity(t.at / 1000 < entry.date.timeIntervalSince1970 ? 0.5 : 1)
            }
        }
    }
}

// MARK: - Today

struct TodayView: View {
    let entry: AmudWidgetEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        content.amudBackground().widgetURL(amudURL("zmanim"))
    }

    @ViewBuilder var content: some View {
        let v = entry.value
        switch family {
        #if os(watchOS)
        case .accessoryCircular:
            VStack { Text(v.nextZmanTime.isEmpty ? "Amud" : v.nextZmanTime).font(.caption).minimumScaleFactor(0.5)
                if v.omer > 0 { Text("\(v.omer)").font(.caption2) } }
        case .accessoryInline:
            Text("\(v.nextZman) \(v.nextZmanTime)")
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text(v.nextZman).font(.caption)
                Text(v.nextZmanTime).font(.headline)
                if !(v.omerText ?? "").isEmpty { Text(v.omerText ?? "") }
            }
        default:
            Text(v.nextZmanTime)
        #else
        #if os(iOS)
        case .accessoryCircular:
            ZmanRing(entry: entry) { Text(v.nextZmanTime).font(.system(size: 11, weight: .semibold)).minimumScaleFactor(0.5) }
        case .accessoryInline:
            Text("\(v.nextZman) · \(v.nextZmanTime)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(v.hebrewDate).font(.caption2).lineLimit(1)
                Text(v.nextZman).font(.headline).lineLimit(1).accent()
                HStack(spacing: 4) { Text(v.nextZmanTime); Text("·"); Countdown(entry: entry) }.font(.caption).lineLimit(1)
            }
        #endif
        case .systemSmall:
            VStack(alignment: .leading, spacing: 2) {
                Text(v.hebrewDate).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 2)
                Text(entry.stale ? entry.label("stale", v.parsha) : v.nextZman).font(.caption).lineLimit(2).foregroundColor(.secondary)
                Countdown(entry: entry).font(.title2.weight(.bold)).lineLimit(1).minimumScaleFactor(0.5).accent()
                Text(v.nextZmanTime).font(.caption).foregroundColor(.secondary)
                if !(v.omerText ?? "").isEmpty { Text(v.omerText ?? "").font(.caption2).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(v.hebrewDate).font(.headline).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer()
                    Text(entry.stale ? entry.label("stale", v.parsha) : ((v.holiday ?? "").isEmpty ? v.parsha : v.holiday!))
                        .font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
                DayRow(entry: entry)
                if !v.nextZman.isEmpty {
                    HStack(spacing: 4) {
                        Text("\(entry.label("nextZman", "Next")): \(v.nextZman)").lineLimit(1)
                        Spacer(minLength: 4)
                        Countdown(entry: entry).font(.subheadline.bold()).accent()
                    }.font(.subheadline)
                }
                if family == .systemLarge {
                    if !(v.omerText ?? "").isEmpty { Text(v.omerText ?? "").font(.subheadline) }
                    if !v.candleLighting.isEmpty { Text("🕯 \(v.candleLighting)").font(.subheadline) }
                    ForEach(v.learning ?? [], id: \.self) { l in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(l.title).font(.caption2).foregroundColor(.secondary)
                            Text(l.text).font(.subheadline.weight(.semibold)).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 8) {
                    if let service = v.service, let title = v.serviceLabel { Pill(title: title, route: "pray/\(service)", prominent: true) }
                    Pill(title: entry.label("zmanim", "Zmanim"), route: "zmanim")
                    if v.omer > 0 { Pill(title: entry.label("omer", "Omer"), route: "pray/omer") }
                }
            }
        #endif
        }
    }
}

#if !os(watchOS)
// MARK: - Next zman

struct NextZmanView: View {
    let entry: AmudWidgetEntry
    @Environment(\.widgetFamily) var family
    var body: some View {
        let v = entry.value
        Group {
            switch family {
            #if os(iOS)
            case .accessoryCircular:
                ZmanRing(entry: entry) { Countdown(entry: entry).font(.system(size: 10, weight: .semibold)).minimumScaleFactor(0.4) }
            case .accessoryInline:
                Text("\(v.nextZman) · \(v.nextZmanTime)")
            #endif
            default:
                VStack(spacing: 4) {
                    ZmanRing(entry: entry) { Countdown(entry: entry).font(.caption.weight(.bold)).minimumScaleFactor(0.4) }
                        .frame(width: 74, height: 74)
                    Text(entry.stale ? entry.label("stale", v.parsha) : v.nextZman).font(.caption).multilineTextAlignment(.center).lineLimit(2)
                    Text(v.nextZmanTime).font(.subheadline.weight(.semibold)).accent()
                }
            }
        }
        .amudBackground()
        .widgetURL(amudURL("zmanim"))
    }
}

// MARK: - Shabbat

struct ShabbatView: View {
    let entry: AmudWidgetEntry
    @Environment(\.widgetFamily) var family
    var body: some View {
        let v = entry.value
        let candles = v.candleTime ?? ""
        let havdalah = v.havdalahTime ?? ""
        let title = (v.holiday ?? "").isEmpty ? v.parsha : v.holiday!
        Group {
            switch family {
            #if os(iOS)
            case .accessoryInline:
                Text("🕯 \(candles)")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.caption2).lineLimit(1)
                    Text("🕯 \(candles)").font(.headline).accent()
                    if !havdalah.isEmpty { Text("\(entry.label("havdalah", "Havdalah")) \(havdalah)").font(.caption) }
                }
            #endif
            default:
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.caption.weight(.semibold)).lineLimit(2)
                    Spacer(minLength: 0)
                    Text(entry.label("candles", "Candle lighting")).font(.caption2).foregroundColor(.secondary)
                    Text(entry.stale ? entry.label("stale", "") : v.candleLighting).font(.subheadline.weight(.bold)).lineLimit(2).minimumScaleFactor(0.7).accent()
                    if !havdalah.isEmpty {
                        Text(entry.label("havdalah", "Havdalah")).font(.caption2).foregroundColor(.secondary)
                        Text(havdalah).font(.subheadline.weight(.semibold))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .amudBackground()
        .widgetURL(amudURL("zmanim"))
    }
}

// MARK: - Omer and holidays

struct OmerView: View {
    let entry: AmudWidgetEntry
    @Environment(\.widgetFamily) var family
    var body: some View {
        let v = entry.value
        let counting = v.omer > 0
        let text = entry.stale ? entry.label("stale", "Amud") : (counting ? (v.omerText ?? "\(v.omer)") : (v.countdown ?? ""))
        Group {
            switch family {
            #if os(iOS)
            case .accessoryCircular:
                VStack(spacing: 0) {
                    Text(counting ? "\(v.omer)" : "—").font(.title2.weight(.bold)).accent()
                    Text(entry.label("omer", "Omer")).font(.system(size: 9)).lineLimit(1).minimumScaleFactor(0.5)
                }
            case .accessoryInline:
                Text(text)
            case .accessoryRectangular:
                VStack(alignment: .leading) {
                    Text(counting ? entry.label("omer", "Omer") : v.hebrewDate).font(.caption2)
                    Text(text).font(.headline).lineLimit(2).accent()
                }
            #endif
            default:
                VStack(alignment: .leading, spacing: 4) {
                    Text(counting ? entry.label("omer", "Omer") : v.hebrewDate).font(.caption.weight(.semibold)).foregroundColor(.secondary).lineLimit(1)
                    Spacer(minLength: 0)
                    if counting { Text("\(v.omer)").font(.system(size: 44, weight: .bold)).accent() }
                    Text(text).font(counting ? .caption : .headline).lineLimit(3).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .amudBackground()
        .widgetURL(amudURL(counting ? "pray/omer" : "calendar"))
    }
}

// MARK: - Daily learning

struct LearningView: View {
    let entry: AmudWidgetEntry
    @Environment(\.widgetFamily) var family
    var body: some View {
        let items = entry.value.learning ?? []
        Group {
            switch family {
            #if os(iOS)
            case .accessoryInline:
                Text(items.first?.text ?? entry.label("learning", "Amud"))
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(items.prefix(2), id: \.self) { l in Text(l.text).font(.caption.weight(.semibold)).lineLimit(1) }
                }
            #endif
            default:
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.label("learning", "Daily learning")).font(.caption.weight(.bold)).foregroundColor(.accentColor).accent()
                    if entry.stale { Text(entry.label("stale", "")).font(.caption) }
                    ForEach(items.prefix(family == .systemSmall ? 2 : 3), id: \.self) { l in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(l.title).font(.caption2).foregroundColor(.secondary).lineLimit(1)
                            Text(l.text).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .amudBackground()
        .widgetURL(amudURL("learning"))
    }
}

#endif

// MARK: - The widgets

/// The sizes a widget offers: each platform has only some of them (the
/// Lock Screen's are the iPhone's; the watch has only its own).
struct Sizes: OptionSet {
    let rawValue: Int
    static let small = Sizes(rawValue: 1), medium = Sizes(rawValue: 2), large = Sizes(rawValue: 4)
    static let circular = Sizes(rawValue: 8), rectangular = Sizes(rawValue: 16), inline = Sizes(rawValue: 32)
}

func amudFamilies(_ sizes: Sizes) -> [WidgetFamily] {
    #if os(watchOS)
    return [.accessoryCircular, .accessoryRectangular, .accessoryInline]
    #else
    var out: [WidgetFamily] = []
    if sizes.contains(.small) { out.append(.systemSmall) }
    if sizes.contains(.medium) { out.append(.systemMedium) }
    if sizes.contains(.large) { out.append(.systemLarge) }
    #if os(iOS)
    if sizes.contains(.circular) { out.append(.accessoryCircular) }
    if sizes.contains(.rectangular) { out.append(.accessoryRectangular) }
    if sizes.contains(.inline) { out.append(.accessoryInline) }
    #endif
    return out
    #endif
}

struct AmudWidget: Widget {
    let kind = "AmudWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AmudProvider()) { entry in TodayView(entry: entry) }
            .configurationDisplayName("Amud · Today")
            .description("Hebrew date, the day's times, the next zman and this time's service.")
            .supportedFamilies(amudFamilies([.small, .medium, .large, .circular, .rectangular, .inline]))
    }
}

#if !os(watchOS)
struct AmudNextZman: Widget {
    let kind = "AmudNextZman"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AmudProvider()) { entry in NextZmanView(entry: entry) }
            .configurationDisplayName("Amud · Next zman")
            .description("A live countdown to the next zman.")
            .supportedFamilies(amudFamilies([.small, .circular, .inline]))
    }
}

struct AmudShabbat: Widget {
    let kind = "AmudShabbat"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AmudProvider()) { entry in ShabbatView(entry: entry) }
            .configurationDisplayName("Amud · Shabbat")
            .description("Candle lighting and havdalah.")
            .supportedFamilies(amudFamilies([.small, .rectangular, .inline]))
    }
}

struct AmudOmer: Widget {
    let kind = "AmudOmer"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AmudProvider()) { entry in OmerView(entry: entry) }
            .configurationDisplayName("Amud · Omer and holidays")
            .description("Tonight's Omer count, or the days to the next holiday.")
            .supportedFamilies(amudFamilies([.small, .circular, .rectangular, .inline]))
    }
}

struct AmudLearning: Widget {
    let kind = "AmudLearning"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AmudProvider()) { entry in LearningView(entry: entry) }
            .configurationDisplayName("Amud · Daily learning")
            .description("Daf Yomi and the rest of today's learning.")
            .supportedFamilies(amudFamilies([.small, .medium, .rectangular, .inline]))
    }
}
#endif

@main
struct AmudWidgetBundle: WidgetBundle {
    var body: some Widget {
        AmudWidget()
        #if !os(watchOS)
        AmudNextZman()
        AmudShabbat()
        AmudOmer()
        AmudLearning()
        #endif
    }
}
