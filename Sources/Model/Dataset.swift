import Foundation

// Pure data. Deliberately nonisolated so it can be decoded anywhere, and
// deliberately all value types so there is nothing to race on.

nonisolated struct Provider: Identifiable, Hashable, Sendable, Decodable {
    let code: String
    let name: String
    let postcode: String
    let town: String
    let lat: Double
    let lon: Double
    let district: String?
    let region: String?

    var id: String { code }

    /// "Wandsworth, London" — enough to tell two similarly named trusts apart.
    var placeLabel: String {
        [district, region].compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    /// Source names are shouted ("BARKING, HAVERING AND REDBRIDGE UNIVERSITY
    /// HOSPITALS NHS TRUST"). Title-case them, keep real acronyms, keep small
    /// words small, and drop the trust suffix — it is the same on most of them
    /// and it is what forces every row onto two lines.
    var displayName: String {
        let acronyms: Set<String> = ["NHS", "UK", "PPG", "DMC", "RSA", "HQ", "LTD", "ENT"]
        let small: Set<String> = ["and", "of", "the", "for", "in", "at", "on"]

        var text = name

        // Drop a trailing parenthetical. The register is full of them —
        // "DORKING HEALTHCARE LIMITED (DHC)", "CORA HEALTH DIAGNOSTICS
        // (FORMERLY ...)" — and they are the first thing to be truncated away
        // anyway, taking the actual name with them.
        if let open = text.lastIndex(of: "("), text.hasSuffix(")") {
            text = String(text[text.startIndex..<open])
                .trimmingCharacters(in: .whitespaces)
        }

        // Independent providers name themselves by site:
        // "NEWMEDICA COMMUNITY OPHTHALMOLOGY - NORTH EAST LINCOLNSHIRE -
        // GRIMSBY". Everything after the first dash is where it is, which the
        // row already shows on its own line, so keep the part that is a name.
        if let dash = text.range(of: " - ") {
            text = String(text[text.startIndex..<dash.lowerBound])
                .trimmingCharacters(in: .whitespaces)
        }

        // Then the corporate and NHS furniture, which is identical on most of
        // them and carries no information at a glance. The kind of provider is
        // shown separately, under the name, where there is room for it.
        for suffix in [" NHS FOUNDATION TRUST", " NHS TRUST", " FOUNDATION TRUST",
                       " LIMITED", " LTD.", " LTD", " LLP", " PLC",
                       " COMMUNITY INTEREST COMPANY", " CIC"] {
            if text.hasSuffix(suffix) {
                text.removeLast(suffix.count)
                text = text.trimmingCharacters(in: .whitespaces)
            }
        }

        let words = text.split(separator: " ").enumerated().map { index, raw -> String in
            let word = String(raw)
            let bare = word.trimmingCharacters(in: .punctuationCharacters)
            if acronyms.contains(bare) { return word }
            let lower = word.lowercased()
            if index > 0, small.contains(lower.trimmingCharacters(in: .punctuationCharacters)) {
                return lower
            }
            return word.capitalized
        }
        return words.joined(separator: " ")
    }

    /// "NHS Trust", "Hospital" etc — shown small, under the name, when useful.
    var kind: String {
        if name.hasSuffix("NHS FOUNDATION TRUST") { "NHS Foundation Trust" }
        else if name.hasSuffix("NHS TRUST")       { "NHS Trust" }
        else                                       { "Independent provider, free on the NHS" }
    }
}

nonisolated struct Service: Hashable, Sendable, Decodable {
    let providerCode: String
    let specialty: String
    /// Patients still on this provider's list for this specialty at month end.
    let waiting: Int
    /// Median wait, in weeks, of those patients. A comparative measure — not a
    /// prediction of any individual's wait. See `Dataset.measure`.
    let medianWeeks: Double
    let pctWithin18: Double
    let pctOver52: Double
    /// The actual shape of the queue: how many people have been waiting 0-1
    /// weeks, 1-2, and so on to 51-52, with everyone past a year pooled in the
    /// final element. 53 values.
    ///
    /// This is the thing the official tools throw away. My Planned Care reports
    /// one average per service; the published data underneath it is a full
    /// distribution, and the distribution is what actually answers "what are my
    /// chances". Keeping it is the whole point of this app.
    let shape: [Int]

    /// Index 18 onwards is past the NHS 18-week standard.
    static let standardWeeks = 18

    var peakWeek: Int { shape.indices.max(by: { shape[$0] < shape[$1] }) ?? 0 }

    /// Specialty names arrive as "Dermatology Service". Drop the noise word.
    var specialtyLabel: String {
        specialty.replacingOccurrences(of: " Service", with: "")
    }
}

nonisolated struct Dataset: Sendable, Decodable {
    let source: String
    let sourceUrl: String
    let period: String
    let retrieved: String
    let measure: String
    let nationalMedianWeeks: Double
    let nationalPctWithin18: Double
    let nationalWaiting: Int
    let providers: [Provider]
    let services: [Service]

    /// Built once at decode. Looking a provider up by scanning the array is
    /// fine for thirty-seven of them and quietly quadratic for five hundred.
    let providersByCode: [String: Provider]
    let specialties: [String]

    private enum CodingKeys: String, CodingKey {
        case source, sourceUrl, period, retrieved, measure
        case nationalMedianWeeks, nationalPctWithin18, nationalWaiting
        case providers, services
    }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = try c.decode(String.self, forKey: .source)
        sourceUrl = try c.decode(String.self, forKey: .sourceUrl)
        period = try c.decode(String.self, forKey: .period)
        retrieved = try c.decode(String.self, forKey: .retrieved)
        measure = try c.decode(String.self, forKey: .measure)
        nationalMedianWeeks = try c.decode(Double.self, forKey: .nationalMedianWeeks)
        nationalPctWithin18 = try c.decode(Double.self, forKey: .nationalPctWithin18)
        nationalWaiting = try c.decode(Int.self, forKey: .nationalWaiting)
        providers = try c.decode([Provider].self, forKey: .providers)
        services = try c.decode([Service].self, forKey: .services)

        providersByCode = Dictionary(providers.map { ($0.code, $0) },
                                     uniquingKeysWith: { first, _ in first })
        specialties = Set(services.map(\.specialty)).sorted()
    }

    func provider(_ code: String) -> Provider? { providersByCode[code] }

    static func bundled() throws -> Dataset {
        guard let url = Bundle.main.url(forResource: "england-waits", withExtension: "json") else {
            throw DatasetError.missing
        }
        return try JSONDecoder().decode(Dataset.self, from: Data(contentsOf: url))
    }

    enum DatasetError: Error { case missing }
}
