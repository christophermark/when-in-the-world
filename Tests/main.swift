import Foundation

func date(_ stamp: String) -> Date {
    ISO8601DateFormatter().date(from: stamp + ":00Z")!
}
func check(_ id: String, _ local: String, _ expected: [String]) {
    let zone = TimeZone(identifier: id)!
    let matches = Meeting.candidates(date(local), zone)
    precondition(matches == expected.map(date), "\(id) \(local) \(matches)")
    for instant in matches { precondition(Meeting.wall(instant, zone) == date(local)) }
}
check("America/Los_Angeles", "2026-03-08T02:15", [])
check("America/Los_Angeles", "2026-11-01T01:30", ["2026-11-01T08:30","2026-11-01T09:30"])
check("Europe/Zurich", "2026-03-29T02:15", [])
check("Europe/Zurich", "2026-10-25T02:30", ["2026-10-25T00:30","2026-10-25T01:30"])
check("Australia/Lord_Howe", "2026-04-05T01:45", ["2026-04-04T14:45","2026-04-04T15:15"])
check("Asia/Kathmandu", "2026-01-01T01:00", ["2025-12-31T19:15"])
check("Pacific/Apia", "2011-12-30T12:00", [])
let zones = Meeting.defaults.compactMap(TimeZone.init(identifier:))
let winter = date("2026-12-13T12:00")
let newYear = date("2026-12-31T23:30")
precondition(Meeting.dayDifference(newYear, from: zones[0], to: zones[4]) == 1)
precondition(Meeting.dayDifference(newYear, from: zones[4], to: zones[0]) == -1)
precondition(Meeting.dayDifference(winter, from: zones[0], to: zones[4]) == 0)
precondition(Meeting.dayDifference(date("2026-03-08T07:15"), from: zones[0], to: zones[4]) == 1)
precondition(Meeting.dayDifference(date("2026-12-13T10:30"), from: TimeZone(identifier: "Pacific/Pago_Pago")!, to: TimeZone(identifier: "Pacific/Kiritimati")!) == 2)
precondition(Meeting.comparison(winter, from: zones[4], to: zones[0]) == "U.S. Pacific is 9h behind")
precondition(Meeting.comparison(winter, from: zones[0], to: zones[4]) == "Switzerland is 9h ahead")
precondition(Meeting.comparison(winter, from: zones[5], to: zones[0]) == "U.S. Pacific is 17h behind")
for local in ["Europe/Zurich", "Asia/Tokyo", "America/Los_Angeles", "America/New_York"] {
    let choices = [""] + Meeting.defaults.filter { $0 != local }
    let expected = local.hasPrefix("America/") ? "Europe/Zurich" : "America/Los_Angeles"
    precondition(Meeting.defaultPartner(local: local, top: "", choices: choices) == expected)
}
precondition(Meeting.defaultPartner(local: "Asia/Tokyo", top: "", choices: ["", "America/Denver"]) == "America/Denver")
for (day, hour) in [("15","9:00 AM"),("30","8:00 AM")] {
    let instant = Meeting.candidates(date("2026-03-\(day)T17:00"), zones[4])[0]
    precondition(Meeting.format(instant, zones[0], "h:mm a") == hour)
}
let message = Meeting.proposal(date("2026-12-31T18:00"), [zones[0], zones[5]].map { ($0, Meeting.name($0)) }, true)
precondition(message.contains("Dec 31, 2026 at 10:00") && message.contains("Jan 1, 2027 at 03:00"))
precondition(Meeting.name(zones[0]) == "U.S. Pacific")
precondition(message.contains("U.S. Pacific") && message.contains("Japan"))
print("Time conversion checks passed")
let directory = CityDirectory(url: URL(fileURLWithPath: "App/Cities.tsv"))
let chengdu = directory.search("  CHENGdu ").first!
precondition(chengdu.name == "Chengdu" && chengdu.region == "Sichuan" && chengdu.country == "CN")
precondition(chengdu.zone.identifier == "Asia/Shanghai")
precondition(Meeting.format(winter, chengdu.zone, "HH:mm") == "20:00")
precondition(Meeting.proposal(winter, [(chengdu.zone, chengdu.name)], true).contains("in Chengdu (UTC+8)"))
precondition(directory.search("Zurich").first?.name == "Zürich")
precondition(directory.search("Portland").filter { $0.name == "Portland" }.count > 1)
precondition(directory.search("Beijing").first?.zone == chengdu.zone)
print("City lookup checks passed")

// Regional choices must never depend on whether two zones happen to agree today.
for country in Country.all {
    precondition(Country.search(country.name).contains { $0.id == country.id }, country.name)
    precondition(Country.search(country.id).first?.id == country.id, country.id)
    if country.zones.count == 1 {
        let key = country.savedID!
        precondition(!key.contains(",") && Meeting.savedTitle(key) == country.name, country.name)
        precondition(Meeting.savedZone(key) == TimeZone(identifier: country.zones[0]))
    } else {
        precondition(country.savedID == nil)
        for zone in country.zones {
            precondition(Countries.regions[zone] == country.id && Meeting.savedZone(zone) != nil)
        }
    }
}
for (query, zone) in [("Switz", "Europe/Zurich"), ("Japan", "Asia/Tokyo"), (" india ", "Asia/Kolkata"), ("UK", "Europe/London")] {
    let key = Country.search(query).first!.savedID!
    precondition(Meeting.savedZone(key) == TimeZone(identifier: zone))
}
for (query, region) in [("United States", "America/Phoenix"), ("U.S.", "America/Los_Angeles"),
                        ("USA", "America/New_York"), ("Australia", "Australia/Brisbane"), ("Canada", "America/Toronto")] {
    let country = Country.search(query).first!
    precondition(country.savedID == nil && country.zones.contains(region))
}
let swiss = Country.search("Switzerland").first!.savedID!
let zurich = directory.search("Zurich").first!
precondition(swiss == "Europe/Zurich" && swiss != zurich.id)
precondition(Meeting.savedTitle(zurich.id) == "Zürich" && Meeting.savedTitle(swiss) == "Switzerland")
precondition(Meeting.savedZone(zurich.id) == Meeting.savedZone(swiss))
precondition(Meeting.comparison(winter, from: zones[4], to: zurich.zone) == "Same local time")
precondition(Meeting.savedZone("country:US") == nil && Meeting.savedZone("country:ZZ") == nil)
precondition(Meeting.savedZone("Unknown/City|Place||XX") == nil)
precondition(Country.search(" ").isEmpty && Country.search("qwertyui").isEmpty)
precondition(directory.search(" ").isEmpty && directory.search("qwertyui").isEmpty)
precondition(directory.search("Chengdu").map(\.id) == [chengdu.id])
precondition(Meeting.savedTitle(chengdu.id) == "Chengdu")
precondition(Meeting.comparison(winter, from: zones[0], to: chengdu.zone, title: chengdu.name) == "Chengdu is 16h ahead")
print("Country and region checks passed for \(Country.all.count) entries")

precondition(zones.map(Meeting.name) == ["U.S. Pacific", "U.S. Mountain", "U.S. Central", "U.S. Eastern", "Switzerland", "Japan"])
precondition(Meeting.defaultPartner(local: "Asia/Tokyo", top: "", choices: [""]) == "")
let kathmandu = TimeZone(identifier: "Asia/Kathmandu")!
precondition(Meeting.offset(winter, kathmandu) == "UTC+5:45")
precondition(Meeting.offset(winter, Meeting.utc) == "UTC")
precondition(Meeting.offset(winter, TimeZone(identifier: "America/St_Johns")!) == "UTC−3:30")
precondition(Meeting.duration(1800) == "30m")
precondition(Meeting.comparison(winter, from: zones[0], to: kathmandu, title: "Kathmandu") == "Kathmandu is 13h 45m ahead")
let exactCopy = Meeting.proposal(date("2026-12-31T15:00"), [(zones[0], "U.S. Pacific"), (zones[5], "Japan")], false)
precondition(exactCopy == """
Does this time work for a call?
Thu, Dec 31, 2026 at 7:00 AM in U.S. Pacific (UTC−8)
Fri, Jan 1, 2027 at 12:00 AM in Japan (UTC+9)
""", exactCopy)
precondition(Meeting.format(winter, Meeting.utc, "h:mm a") == "12:00 PM")
precondition(Meeting.format(date("2028-02-29T00:00"), Meeting.utc, "HH:mm") == "00:00")
for (stamp, expected) in [("2026-10-24T12:00", 9), ("2026-10-28T12:00", 8), ("2026-11-02T12:00", 9)] {
    precondition(Meeting.comparison(date(stamp), from: zones[0], to: zones[4]) == "Switzerland is \(expected)h ahead")
}
// Round trip both sides of every default-zone transition at 15-minute intervals.
for zone in zones {
    for stamp in ["2026-03-08T00:00", "2026-03-29T00:00", "2026-10-25T00:00", "2026-11-01T00:00"] {
        let start = date(stamp)
        for step in -8...56 {
            let instant = start.addingTimeInterval(Double(step * 900))
            let matches = Meeting.candidates(Meeting.wall(instant, zone), zone)
            precondition(matches.contains(instant), "\(zone) \(instant)")
        }
    }
}
print("Copy, clock format and transition round trips passed")
