import CoreGraphics
import Foundation

// Projection and camera for the map. All value types, all nonisolated: this is
// arithmetic, it has no business belonging to an actor.

/// A point in Web Mercator space. x is longitude in radians; y is the
/// Mercator ordinate. Both are small numbers near Britain, which keeps the
/// transforms well conditioned.
nonisolated struct MercatorPoint: Hashable, Sendable {
    var x: Double
    var y: Double
}

nonisolated enum Mercator {
    static func project(lat: Double, lon: Double) -> MercatorPoint {
        // Clamp before the tangent: the poles are infinitely far away and we
        // would rather return an edge value than an infinity.
        let clamped = min(max(lat, -85), 85)
        return MercatorPoint(x: lon * .pi / 180,
                             y: log(tan(.pi / 4 + clamped * .pi / 360)))
    }

    static func latitude(y: Double) -> Double {
        (2 * atan(exp(y)) - .pi / 2) * 180 / .pi
    }

    static func longitude(x: Double) -> Double {
        x * 180 / .pi
    }
}

/// Where the map is looking.
///
/// The viewport width is stored as its logarithm. Zoom is multiplicative —
/// going from the whole country to one borough is a factor of about 200 — so
/// interpolating the raw width would spend most of the animation crawling
/// across the last mile. Interpolating the logarithm gives even motion.
nonisolated struct MapCamera: Equatable, Sendable {
    var centre: MercatorPoint
    var logWidth: Double

    var width: Double { exp(logWidth) }

    init(centre: MercatorPoint, width: Double) {
        self.centre = centre
        self.logWidth = log(max(width, 1e-6))
    }

    init(lat: Double, lon: Double, milesAcross: Double) {
        // One degree of longitude is 360/(2*pi) radians; at this latitude a
        // mile of longitude is wider than a mile of latitude, and Mercator x
        // is longitude, so the conversion only needs the latitude correction.
        let milesPerDegreeLon = 69.172 * cos(lat * .pi / 180)
        let degrees = milesAcross / max(milesPerDegreeLon, 1)
        self.init(centre: Mercator.project(lat: lat, lon: lon),
                  width: degrees * .pi / 180)
    }

    /// The camera that fits every given point, with a little air around it.
    /// `aspect` is the viewport's width divided by its height.
    static func framing(_ points: [MercatorPoint],
                        aspect: Double,
                        padding: Double = 1.14) -> MapCamera? {
        guard let first = points.first else { return nil }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for p in points {
            minX = min(minX, p.x); maxX = max(maxX, p.x)
            minY = min(minY, p.y); maxY = max(maxY, p.y)
        }
        let spanX = max(maxX - minX, 1e-6)
        let spanY = max(maxY - minY, 1e-6)
        // Fit whichever axis binds, then pad. A tall screen is usually bound
        // by latitude, which is why framing by width alone left England
        // floating in a sea of empty canvas.
        let needed = max(spanX, spanY * aspect) * padding
        return MapCamera(centre: MercatorPoint(x: (minX + maxX) / 2,
                                               y: (minY + maxY) / 2),
                         width: needed)
    }
}

/// Turns Mercator coordinates into screen points for one particular frame.
nonisolated struct MapProjector: Sendable {
    let camera: MapCamera
    let size: CGSize

    /// Screen points per Mercator unit.
    var scale: Double { Double(size.width) / camera.width }

    func point(_ p: MercatorPoint) -> CGPoint {
        CGPoint(x: Double(size.width) / 2 + (p.x - camera.centre.x) * scale,
                y: Double(size.height) / 2 - (p.y - camera.centre.y) * scale)
    }

    func point(lat: Double, lon: Double) -> CGPoint {
        point(Mercator.project(lat: lat, lon: lon))
    }

    /// Generous margin so a marker sliding in from off-screen is still drawn.
    func isVisible(_ p: CGPoint, margin: CGFloat = 80) -> Bool {
        p.x > -margin && p.y > -margin
            && p.x < size.width + margin && p.y < size.height + margin
    }

    /// How many miles one screen point covers — used to decide how much
    /// detail is worth drawing.
    var milesPerPoint: Double {
        let lat = Mercator.latitude(y: camera.centre.y)
        let milesPerRadianLon = 69.172 * cos(lat * .pi / 180) * 180 / .pi
        return milesPerRadianLon / scale
    }
}
