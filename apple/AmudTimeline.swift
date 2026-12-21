import Foundation

struct AmudEntry: Codable {
    let at: Double
    let prayerDay: Int
    let hebrewDate: String
    let dateLabel: String
    let parsha: String
    let omer: Int
    let nextZman: String
    let nextZmanAt: Double?
    let nextZmanTime: String
    let candleLighting: String
    // Newer fields: optional, so a timeline written by an older app still reads.
    var prevZmanAt: Double? = nil
    var candleTime: String? = nil
    var havdalahTime: String? = nil
    var service: String? = nil
    var serviceLabel: String? = nil
    var omerText: String? = nil
    var holiday: String? = nil
    var countdown: String? = nil
    var dayTimes: [DayTime]? = nil
    var learning: [LearningItem]? = nil

    var nextZmanDate: Date? { nextZmanAt.map { Date(timeIntervalSince1970: $0 / 1000) } }
    var prevZmanDate: Date? { prevZmanAt.map { Date(timeIntervalSince1970: $0 / 1000) } }
    static let stale = AmudEntry(at: 0, prayerDay: 0, hebrewDate: "Amud", dateLabel: "", parsha: "Open Amud to refresh", omer: 0,
                                  nextZman: "", nextZmanAt: nil, nextZmanTime: "", candleLighting: "")
}
/// A time on the day bar: "Netz", "7:16 AM".
struct DayTime: Codable, Hashable {
    let label: String
    let time: String
    let at: Double
}
/// One of today's learning schedules: "Daf Yomi (Bavli)", "Menachos 54".
struct LearningItem: Codable, Hashable {
    let title: String
    let text: String
}
struct WatchPrayer: Codable, Identifiable {
    let key: String
    let title: String
    let hebrewTitle: String
    let text: String
    var id: String { key }
}
struct WatchPrayerDay: Codable {
    let day: Int
    let prayers: [WatchPrayer]
}
struct AmudTimeline: Codable {
    let version: Int
    let validUntil: Double
    let location: String
    let entries: [AmudEntry]
    /// The widgets' own words, in the reader's language.
    var labels: [String: String]? = nil
    let prayerDays: [WatchPrayerDay]?
    static let defaults = UserDefaults(suiteName: "group.page.amud")!
    static func load() -> AmudTimeline? {
        guard let json = defaults.string(forKey: "amudTimeline"), let data = json.data(using: .utf8),
              let timeline = try? JSONDecoder().decode(AmudTimeline.self, from: data), timeline.version == 1 else { return nil }
        return timeline
    }
    func prayers(at date: Date = Date()) -> [WatchPrayer] {
        guard let entry = active(at: date) else { return [] }
        return prayerDays?.first(where: { $0.day == entry.prayerDay })?.prayers ?? []
    }
    func active(at date: Date = Date()) -> AmudEntry? {
        let stamp = date.timeIntervalSince1970 * 1000
        guard validUntil > stamp else { return nil }
        return entries.last(where: { $0.at <= stamp })
    }
}
