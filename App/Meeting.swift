import Foundation

enum Meeting {
    static let defaults = ["America/Los_Angeles", "America/Denver", "America/Chicago",
                           "America/New_York", "Europe/Zurich", "Asia/Tokyo"]
    static let names = Dictionary(uniqueKeysWithValues: zip(defaults, [
        "Pacific", "Mountain", "Central", "Eastern", "Switzerland", "Japan"
    ]))

    static func savedZone(_ key: String) -> TimeZone? {
        if let city = City(key) { return city.zone }
        return TimeZone(identifier: Country.saved(key)?.zones.first ?? key)
    }

    static func savedTitle(_ key: String) -> String? {
        City(key)?.name ?? Country.saved(key)?.name ?? TimeZone(identifier: key).map(name)
    }

    static func defaultPartner(local: String, top: String, choices: [String]) -> String {
        let preferred = ["Europe/Zurich", "Asia/Tokyo"].contains(local)
            ? "America/Los_Angeles" : "Europe/Zurich"
        if preferred != top && choices.contains(preferred) { return preferred }
        return choices.first { $0 != top } ?? ""
    }

    static func city(_ id: String) -> String {
        String(id.split(separator: "/").last ?? "").replacingOccurrences(of: "_", with: " ")
    }

    static func place(_ id: String, short: Bool = false) -> String {
        if short, let title = names[id] {
            return Countries.regions[id] == "US" ? "U.S. " + title : title
        }
        let town = city(id)
        guard let code = Countries.regions[id],
              let country = Locale(identifier: "en_US").localizedString(forRegionCode: code),
              town != country else { return town }
        return town + ", " + (code == "US" ? "U.S." : country)
    }

    static func name(_ zone: TimeZone) -> String {
        place(zone.identifier, short: true)
    }

    static func calendar(_ zone: TimeZone) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal
    }

    static func format(_ date: Date, _ zone: TimeZone, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar(zone)
        formatter.timeZone = zone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    static func dayDifference(_ date: Date, from top: TimeZone, to bottom: TimeZone) -> Int {
        // Compare civil dates on a common calendar, even on 23- or 25-hour days.
        let cal = calendar(utc)
        let first = cal.startOfDay(for: wall(date, top))
        let second = cal.startOfDay(for: wall(date, bottom))
        return cal.dateComponents([.day], from: first, to: second).day ?? 0
    }

    static func comparison(_ date: Date, from top: TimeZone, to bottom: TimeZone, title: String? = nil) -> String {
        let delta = bottom.secondsFromGMT(for: date) - top.secondsFromGMT(for: date)
        guard delta != 0 else { return "Same local time" }
        return (title ?? name(bottom)) + " is " + duration(delta) + (delta > 0 ? " ahead" : " behind")
    }

    static func duration(_ seconds: Int) -> String {
        let minutes = abs(seconds) / 60
        return [minutes >= 60 ? "\(minutes / 60)h" : "", minutes % 60 > 0 ? "\(minutes % 60)m" : ""]
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func offset(_ date: Date, _ zone: TimeZone) -> String {
        let seconds = zone.secondsFromGMT(for: date)
        let minutes = abs(seconds) / 60
        let fraction = minutes % 60 == 0 ? "" : String(format: ":%02d", minutes % 60)
        return seconds == 0 ? "UTC" : "UTC" + (seconds > 0 ? "+" : "−") + String(minutes / 60) + fraction
    }

    static func proposal(_ date: Date, _ zones: [(TimeZone, String)], _ military: Bool) -> String {
        let lines = zones.map { zone, title in
            let stamp = format(date, zone, military ? "EEE, MMM d, yyyy 'at' HH:mm" : "EEE, MMM d, yyyy 'at' h:mm a")
            return "\(stamp) in \(title) (\(offset(date, zone)))"
        }
        return "Does this time work for a call?\n" + lines.joined(separator: "\n")
    }

    static let utc = TimeZone(secondsFromGMT: 0)!

    // A UTC wheel represents civil fields only. It can show even a skipped hour.
    static func wall(_ date: Date, _ zone: TimeZone) -> Date {
        date.addingTimeInterval(Double(zone.secondsFromGMT(for: date)))
    }

    static func candidates(_ wall: Date, _ zone: TimeZone) -> [Date] {
        let minute = floor(wall.timeIntervalSince1970 / 60) * 60
        // Try the offsets on both sides of a transition and round-trip each
        // candidate. This also handles non-hour changes and skipped dates.
        let offsets = Set((-2...2).map {
            zone.secondsFromGMT(for: Date(timeIntervalSince1970: minute + Double($0 * 86400)))
        })
        return offsets.compactMap { offset -> Date? in
            let date = Date(timeIntervalSince1970: minute - Double(offset))
            return zone.secondsFromGMT(for: date) == offset ? date : nil
        }.sorted()
    }
}
