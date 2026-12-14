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
