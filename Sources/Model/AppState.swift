import CoreLocation
import Observation
import SwiftUI

@Observable
final class AppState {
    private(set) var dataset: Dataset?
    private(set) var places: PlaceLookup?
    private(set) var loadError: String?

    /// The ranked comparison, held rather than recomputed.
    ///
    /// This used to be a computed property. With England-wide data that meant
    /// ranking several hundred providers on every single view update — which
    /// is every frame of a camera animation. Caching it is the difference
    /// between a map that flies and a map that stutters.
    private(set) var comparison: Comparison?

    var specialty = "Dermatology Service" { didSet { recompute() } }

    /// Provider code you were referred to — the baseline everything is
    /// compared against.
    ///
    /// Until the user tells us otherwise this is simply their nearest hospital
    /// that runs the service, which is where a GP referral usually goes. That
    /// matters more than it sounds: it means anyone can type any postcode in
    /// England and immediately see their own local queue against the
    /// alternatives, with nothing hardcoded for one city.
    private(set) var referredTo: String?
    private var referralIsExplicit = false
    var ordering: Ordering = .soonest {
        didSet { orderingIsExplicit = true; recompute() }
    }
    private var orderingIsExplicit = false
    var minutesPerWeek = Ranker.defaultMinutesPerWeek { didSet { recompute() } }

    /// The marker the user has tapped. Not an input to the ranking, so it does
    /// not trigger a recompute.
    var selected: Option?

    /// Where the user is. Starts at the centre of London so the app has
    /// something to show before anyone types anything, and so a sixty-second
    /// demo is not spent waiting on a location permission dialog.
    private(set) var latitude = 51.5074
    private(set) var longitude = -0.1278
    private(set) var placeName: String?

    var here: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// True once the user has told us where they are, so the map knows whether
    /// to draw a "you are here" marker or stay quiet about it.
    var hasPlace: Bool { placeName != nil }

    init() {
        do {
            dataset = try Dataset.bundled()
            places = try PlaceLookup.bundled()
        } catch {
            loadError = String(describing: error)
        }
        recompute()
    }

    /// The user naming their actual referral, which overrides the nearest-
    /// hospital assumption from then on.
    func setReferral(_ code: String?) {
        referredTo = code
        referralIsExplicit = code != nil
        recompute()
    }

    func setPlace(_ place: PlaceLookup.Place) {
        latitude = place.latitude
        longitude = place.longitude
        placeName = place.outcode
        selected = nil
        // Once we know where someone is, "soonest anywhere in England" stops
        // being the useful ordering — the Isle of Wight is not an option for
        // most people. Switch to the trade-off, unless they have already said
        // how they want the list ordered.
        if !orderingIsExplicit {
            ordering = .best
            orderingIsExplicit = false
        }
        recompute()
    }

    private func recompute() {
        guard let dataset else { comparison = nil; return }
        if !referralIsExplicit {
            referredTo = Ranker.nearestProviderCode(dataset: dataset,
                                                    specialty: specialty,
                                                    from: here)
        }
        comparison = Ranker.compare(dataset: dataset, specialty: specialty, from: here,
                                    referredTo: referredTo, ordering: ordering,
                                    minutesPerWeek: minutesPerWeek)
    }
}
