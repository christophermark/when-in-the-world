import Foundation

/// A saved city carries its own label and IANA zone, even after directory updates.
struct City: Identifiable {
    let id: String
    let name: String
    let region: String
    let country: String
    let zone: TimeZone

    init?(_ id: String) {
        let parts = id.components(separatedBy: "|")
        guard parts.count == 4, let zone = TimeZone(identifier: parts[0]) else { return nil }
        self.id = id
        self.zone = zone
        name = parts[1]
        region = parts[2]
        country = parts[3]
    }

    var detail: String {
        let nation = ["US": "U.S.", "CN": "China"][country] ?? Locale(identifier: "en_US").localizedString(forRegionCode: country) ?? country
        return [region, nation].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    var label: String { name + ", " + detail }
}

struct CityDirectory {
    static let shared = CityDirectory(url: Bundle.main.url(forResource: "Cities", withExtension: "tsv"))
    private let rows: [Substring]

    init(url: URL?) {
        let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        rows = text.split(separator: "\n")
    }

    func search(_ query: String) -> [City] {
        let prefix = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: .diacriticInsensitive, locale: nil).lowercased()
        guard !prefix.isEmpty else { return [] }
        // The file is sorted by normalized UTF-8 search key.
        var low = 0, high = rows.count
        while low < high {
            let mid = (low + high) / 2
            if rows[mid].utf8.lexicographicallyPrecedes(prefix.utf8) { low = mid + 1 }
            else { high = mid }
        }
        var hits: [(exact: Bool, size: Int, key: String)] = []
        for row in rows[low...] {
            guard row.utf8.starts(with: prefix.utf8) else { break }
            let fields = row.split(separator: "\t", maxSplits: 2)
            guard fields.count == 3 else { continue }
            hits.append((fields[0] == prefix, Int(fields[1]) ?? 0, String(fields[2])))
        }
        hits.sort { $0.exact == $1.exact ? $0.size > $1.size : $0.exact }
        var seen = Set<String>()
        var results: [City] = []
        for hit in hits where seen.insert(hit.key).inserted {
            if let city = City(hit.key) { results.append(city) }
            if results.count == 40 { break }
        }
        return results
    }
}

/// Use IANA's country assignments, never a snapshot of today's UTC offsets.
struct Country: Identifiable {
    let id: String
    let name: String
    let zones: [String]

    static let all: [Country] = {
        let grouped = Dictionary(grouping: Countries.regions.keys) { Countries.regions[$0]! }
        return grouped.compactMap { code, identifiers -> Country? in
            let zones = identifiers.filter { TimeZone(identifier: $0) != nil }.sorted()
            guard !zones.isEmpty else { return nil }
            let name = code == "CN" ? "China" : Locale(identifier: "en_US").localizedString(forRegionCode: code) ?? code
            return Country(id: code, name: name, zones: zones)
        }.sorted { $0.name < $1.name }
    }()

    // Preserve existing Switzerland and Japan selections and distinguish
    // other countries from their representative city and raw zone entries.
    var savedID: String? {
        guard zones.count == 1 else { return nil }
        return Meeting.names[zones[0]] == name ? zones[0] : "country:" + id
    }

    private static let byKey = Dictionary(uniqueKeysWithValues: all.compactMap { country in
        country.savedID.map { ($0, country) }
    })

    static func saved(_ key: String) -> Country? { byKey[key] }

    static func search(_ query: String) -> [Country] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return [] }
        let alias = ["USA": "US", "UK": "GB", "UAE": "AE"]
        let code = term.uppercased().replacingOccurrences(of: ".", with: "")
        let exact = alias[code] ?? code
        let options: String.CompareOptions = [.anchored, .caseInsensitive, .diacriticInsensitive]
        return all.filter { $0.id == exact || $0.name.range(of: term, options: options) != nil }
            .sorted { lhs, rhs in
                let a = lhs.id == exact || lhs.name.localizedCaseInsensitiveCompare(term) == .orderedSame
                let b = rhs.id == exact || rhs.name.localizedCaseInsensitiveCompare(term) == .orderedSame
                return a == b ? lhs.name < rhs.name : a
            }
    }
}
