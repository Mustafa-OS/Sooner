import CoreLocation
import Foundation

nonisolated enum Geo {

    /// Great-circle distance in miles. Exact — this is the number we show as fact.
    static func miles(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let earthMiles = 3958.7613
        let dLat = (b.latitude - a.latitude) * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2)
              + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthMiles * asin(min(1, sqrt(h)))
    }

    /// A deliberately simple, stated model — NOT a routing result.
    ///
    /// Two things make a flat speed wrong across a whole country. Short
    /// journeys are slow: you walk, wait, change, and crawl through traffic,
    /// so a three-mile trip across a city averages well under fifteen miles an
    /// hour door to door. Long journeys are fast: an intercity train or a
    /// motorway holds a high average for hours. A single figure cannot be
    /// right for both, and the earlier London-only figure made a trip to
    /// Newcastle look like a day's expedition.
    ///
    /// So effective speed rises with distance, from local-transit pace towards
    /// intercity pace, and never reaches either extreme. Shown in the UI with
    /// an explicit "est." marker and this explanation one tap away.
    static let fixedOverheadMinutes = 12.0
    private static let slowestMPH = 12.0     // door to door across a city
    private static let speedGainMPH = 48.0   // how much faster a long trip gets
    private static let halfwayMiles = 35.0   // distance at which half that gain is reached

    static func effectiveMPH(milesApart: Double) -> Double {
        let d = max(milesApart, 0)
        return slowestMPH + speedGainMPH * d / (d + halfwayMiles)
    }

    static func estimatedMinutes(milesApart: Double) -> Int {
        let minutes = fixedOverheadMinutes
            + (milesApart / effectiveMPH(milesApart: milesApart)) * 60
        return Int(minutes.rounded())
    }

    static let explanation = """
    Distance is exact: the straight line between postcodes.

    Journey time is an estimate, not a timetable. \(Int(fixedOverheadMinutes)) minutes to get to \
    and from the network at each end, then the distance at a speed that rises with it — about \
    \(Int(effectiveMPH(milesApart: 3))) mph for a trip across a city, \
    \(Int(effectiveMPH(milesApart: 40))) mph for a county, \
    \(Int(effectiveMPH(milesApart: 180))) mph for an intercity run.

    A real journey follows roads and rails, so treat this as a way to compare options, \
    not a departure time.
    """
}
