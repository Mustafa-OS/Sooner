import Foundation

/// What we managed to read off a referral letter.
nonisolated struct LetterReading: Sendable, Equatable {
    var providerCode: String?
    var providerName: String?
    var specialty: String?
    /// Many letters state a wait ("approximately 25 weeks"). Reading it lets us
    /// put the letter's own number next to the published one.
    var quotedWeeks: Double?
    /// 0–1. Below `LetterParser.minimumConfidence` we ask rather than assume.
    var confidence: Double = 0

    var isUsable: Bool { providerCode != nil && specialty != nil }
}

nonisolated enum LetterParser {

    static let minimumConfidence = 0.5

    /// Words that appear in so many provider names they identify nobody.
    private static let noise: Set<String> = [
        "NHS", "TRUST", "FOUNDATION", "HOSPITAL", "HOSPITALS", "HEALTH",
        "HEALTHCARE", "UNIVERSITY", "LONDON", "THE", "AND", "OF", "SERVICE",
        "SERVICES", "GROUP", "CENTRE", "CENTER", "LTD", "LIMITED", "CLINIC",
        "CLINICS", "ROYAL", "ST", "SAINT",
    ]

    /// Everyday words patients and letters use for each specialty.
    private static let synonyms: [String: [String]] = [
        "Dermatology Service":            ["DERMATOLOGY", "DERMATOLOGICAL", "SKIN"],
        "Gynaecology Service":            ["GYNAECOLOGY", "GYNECOLOGY", "GYNAE"],
        "Ear Nose and Throat Service":    ["EAR NOSE AND THROAT", "EAR, NOSE AND THROAT",
                                           "ENT", "OTOLARYNGOLOGY", "AUDIOVESTIBULAR"],
        "Trauma and Orthopaedic Service": ["ORTHOPAEDIC", "ORTHOPEDIC", "ORTHOPAEDICS",
                                           "TRAUMA AND ORTHOPAEDIC", "T&O"],
    ]

    static func normalise(_ text: String) -> String {
        text.uppercased()
            .replacingOccurrences(of: "[^A-Z0-9 ]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: " +", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// The words in a provider's name that actually distinguish it.
    static func distinctiveTokens(_ provider: Provider) -> [String] {
        normalise(provider.name)
            .split(separator: " ")
            .map(String.init)
            .filter { $0.count > 2 && !noise.contains($0) }
    }

    static func read(lines: [String], dataset: Dataset) -> LetterReading {
        let haystack = normalise(lines.joined(separator: " "))
        var reading = LetterReading()

        // --- provider: score by how many distinctive words appear ---
        var bestScore = 0.0
        for provider in dataset.providers {
            let tokens = distinctiveTokens(provider)
            guard !tokens.isEmpty else { continue }
            let hits = tokens.filter { haystack.contains($0) }.count
            let score = Double(hits) / Double(tokens.count)
            if score > bestScore {
                bestScore = score
                reading.providerCode = provider.code
                reading.providerName = provider.displayName
            }
        }
        if bestScore < 0.5 {                 // not convincing — report nothing
            reading.providerCode = nil
            reading.providerName = nil
            bestScore = 0
        }

        // --- specialty ---
        //
        // Whole-word matching, not substring. "ENT" lives inside "PATIENT" and
        // "RECENT", which silently turned a dermatology letter into an ENT one.
        // Scored and sorted so the answer is deterministic — a dictionary's
        // iteration order is not stable, so first-match made the bug flicker.
        let words = Set(haystack.split(separator: " ").map(String.init))
        var specialtyScores: [(specialty: String, score: Int)] = []
        for specialty in dataset.specialties.sorted() {
            guard let candidates = synonyms[specialty] else { continue }
            var score = 0
            for candidate in candidates {
                if candidate.contains(" ") {
                    if haystack.contains(candidate) { score += 2 }   // phrase: strong
                } else if words.contains(candidate) {
                    score += candidate.count >= 5 ? 2 : 1            // short acronyms: weak
                }
            }
            if score > 0 { specialtyScores.append((specialty, score)) }
        }
        specialtyScores.sort { ($0.score, $1.specialty) > ($1.score, $0.specialty) }
        reading.specialty = specialtyScores.first?.specialty
        let specialtyFound = reading.specialty != nil

        // --- a wait the letter quotes itself ---
        if let range = haystack.range(of: "[0-9]{1,3} WEEK", options: .regularExpression) {
            let digits = haystack[range].prefix { $0.isNumber }
            reading.quotedWeeks = Double(digits)
        }

        reading.confidence = (bestScore * 0.6) + (specialtyFound ? 0.4 : 0)
        return reading
    }
}
