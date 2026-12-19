import Foundation
import SwiftUI

/// The coastline, bundled. No tile server, no network, no grey squares if the
/// venue wifi drops — the whole map is 200 KB of public-domain geometry
/// (Natural Earth 1:10m) simplified to about eleven thousand points.
nonisolated struct MapShapes: Sendable {

    /// England, drawn a shade brighter: it is the only country in the dataset.
    let england: [[MercatorPoint]]
    /// Scotland, Wales, Northern Ireland, Ireland, the Isle of Man. Context,
    /// so the map reads as these islands rather than a shape floating in space.
    let context: [[MercatorPoint]]
    /// County and borough boundaries. Invisible at national zoom by design;
    /// they appear as you come in, so a close view has structure instead of
    /// being an empty field with dots on it.
    let divisions: [[MercatorPoint]]

    private struct Raw: Decodable {
        let land: [String: [[[Double]]]]
        let divisions: [[[Double]]]
    }

    static func bundled() throws -> MapShapes {
        guard let url = Bundle.main.url(forResource: "uk-outline", withExtension: "json") else {
            throw ShapeError.missing
        }
        let raw = try JSONDecoder().decode(Raw.self, from: Data(contentsOf: url))

        func rings(_ source: [[[Double]]]) -> [[MercatorPoint]] {
            source.map { ring in
                ring.compactMap { pair in
                    guard pair.count >= 2 else { return nil }
                    return Mercator.project(lat: pair[1], lon: pair[0])
                }
            }
            .filter { $0.count > 2 }
        }

        let contextKeys = ["scotland", "wales", "nireland", "ireland", "man"]
        return MapShapes(
            england: rings(raw.land["england"] ?? []),
            context: contextKeys.flatMap { rings(raw.land[$0] ?? []) },
            divisions: rings(raw.divisions))
    }

    enum ShapeError: Error { case missing }
}

/// Paths built once in Mercator units and then drawn through the canvas's own
/// transform. Rebuilding eleven thousand points on every animation frame is
/// the obvious way to make a map stutter, so we do not do it.
@MainActor
final class MapPaths {
    let england: Path
    let context: Path
    let divisions: Path

    init(_ shapes: MapShapes) {
        england = Self.path(shapes.england, closed: true)
        context = Self.path(shapes.context, closed: true)
        divisions = Self.path(shapes.divisions, closed: false)
    }

    private static func path(_ rings: [[MercatorPoint]], closed: Bool) -> Path {
        var path = Path()
        for ring in rings {
            guard let first = ring.first else { continue }
            path.move(to: CGPoint(x: first.x, y: first.y))
            for p in ring.dropFirst() {
                path.addLine(to: CGPoint(x: p.x, y: p.y))
            }
            if closed { path.closeSubpath() }
        }
        return path
    }
}
