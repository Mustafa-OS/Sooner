import CoreLocation
import Foundation

/// One place you could be treated, with everything needed to compare it.
nonisolated struct Option: Identifiable, Hashable, Sendable {
    let provider: Provider
    let service: Service
    /// Exact straight-line distance from where you are.
    let miles: Double
    /// Estimated door-to-door journey time. See `Geo.explanation`.
    let minutes: Int

    var id: String { provider.code }
    var medianWeeks: Double { service.medianWeeks }
}

/// How the list is ordered.
nonisolated enum Ordering: String, CaseIterable, Sendable {
    case soonest, nearest, best

    var label: String {
        switch self {
        case .soonest: "Soonest"
        case .nearest: "Nearest"
        case .best:    "Best trade-off"
        }
    }
}

nonisolated struct Comparison: Sendable {
    /// Where you were referred — the thing we are comparing against.
    let baseline: Option?
    /// Every alternative, already ordered.
    let options: [Option]
    let specialty: String

    /// The option this comparison is actually recommending: the top of the
    /// list under whichever ordering is in force. Naming the nationally
    /// soonest hospital while the list is sorted by travel trade-off is how
    /// you make a user distrust both numbers.
    var best: Option? { options.first }

    /// The shortest queue anywhere, regardless of travel. Used where the
    /// question really is "what is the best in England".
    var soonestAnywhere: Option? { options.min { $0.medianWeeks < $1.medianWeeks } }

    /// Weeks you would save at `option` versus where you were sent.
    func weeksSaved(_ option: Option) -> Double {
        guard let baseline else { return 0 }
        return baseline.medianWeeks - option.medianWeeks
    }

    /// Extra journey time versus where you were sent. Negative means it is closer.
    func extraMinutes(_ option: Option) -> Int {
        guard let baseline else { return 0 }
        return option.minutes - baseline.minutes
    }

    /// Only a headline if the recommendation is genuinely sooner than where
    /// you were sent. Under "Nearest" the top of the list often is not.
    var headline: (from: Double, to: Double)? {
        guard let baseline, let best, best.id != baseline.id,
              baseline.medianWeeks - best.medianWeeks > 0.5 else { return nil }
        return (baseline.medianWeeks, best.medianWeeks)
    }
}

nonisolated enum Ranker {

    /// The exchange rate between time waited and time travelled.
    ///
    /// The user sets this directly, because it is the only genuinely personal
    /// part of the decision: "I would travel N extra minutes to be seen a week
    /// sooner." Everything else is arithmetic on published data.
    static let defaultMinutesPerWeek = 10.0

    /// The nearest provider running this service. Stands in for "where your GP
    /// would send you" until the user says otherwise.
    static func nearestProviderCode(dataset: Dataset,
                                    specialty: String,
                                    from location: CLLocationCoordinate2D) -> String? {
        var best: (code: String, miles: Double)?
        for service in dataset.services where service.specialty == specialty {
            guard let provider = dataset.provider(service.providerCode) else { continue }
            let miles = Geo.miles(from: location,
                                  to: CLLocationCoordinate2D(latitude: provider.lat,
                                                             longitude: provider.lon))
            if best == nil || miles < best!.miles { best = (provider.code, miles) }
        }
        return best?.code
    }

    static func compare(
        dataset: Dataset,
        specialty: String,
        from location: CLLocationCoordinate2D,
        referredTo baselineCode: String?,
        ordering: Ordering,
        minutesPerWeek: Double = defaultMinutesPerWeek
    ) -> Comparison {
        var options: [Option] = []
        for service in dataset.services where service.specialty == specialty {
            guard let provider = dataset.provider(service.providerCode) else { continue }
            let coord = CLLocationCoordinate2D(latitude: provider.lat, longitude: provider.lon)
            let miles = Geo.miles(from: location, to: coord)
            options.append(Option(provider: provider, service: service,
                                  miles: miles,
                                  minutes: Geo.estimatedMinutes(milesApart: miles)))
        }

        let baseline = baselineCode.flatMap { code in options.first { $0.provider.code == code } }

        let ordered: [Option] = switch ordering {
        case .soonest:
            options.sorted { ($0.medianWeeks, $0.miles) < ($1.medianWeeks, $1.miles) }
        case .nearest:
            options.sorted { ($0.miles, $0.medianWeeks) < ($1.miles, $1.medianWeeks) }
        case .best:
            options.sorted {
                score($0, baseline: baseline, minutesPerWeek: minutesPerWeek)
                    > score($1, baseline: baseline, minutesPerWeek: minutesPerWeek)
            }
        }

        return Comparison(baseline: baseline, options: ordered, specialty: specialty)
    }

    /// Weeks saved, priced in minutes, less the extra travel it costs.
    /// Higher is better. With no baseline, price against the slowest option so
    /// the ordering still means something.
    static func score(_ option: Option, baseline: Option?, minutesPerWeek: Double) -> Double {
        let reference = baseline?.medianWeeks ?? 0
        let weeksSaved = reference - option.medianWeeks
        let extraMinutes = Double(option.minutes - (baseline?.minutes ?? 0))
        return weeksSaved * minutesPerWeek - extraMinutes
    }
}
