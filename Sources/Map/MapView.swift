import CoreLocation
import SwiftUI

/// Every hospital in England that treats this condition, drawn where it is,
/// coloured by how long its queue actually is.
///
/// The map is the argument. A list of trusts is abstract; four hundred dots
/// across the country, most of them red, with a cluster of teal ones twenty
/// miles from where you live, is not.
struct MapView: View {
    /// How much of the bottom edge the results panel is covering, so the key
    /// sits above it rather than underneath it.
    var bottomInset: CGFloat = 0

    @Environment(AppState.self) private var state

    @State private var camera = MapCamera.england
    @State private var hasFramed = false
    @State private var canvasSize: CGSize = .zero
    @State private var lastDrag: CGSize = .zero
    @State private var zoomAnchor: Double?
    /// Drives the staggered entrance of the markers.
    @State private var reveal: Double = 0

    private var options: [Option] { state.comparison?.options ?? [] }

    var body: some View {
        ZStack(alignment: .top) {
            Color.ink.ignoresSafeArea()

            canvas
                .ignoresSafeArea()
                .gesture(pan.simultaneously(with: zoom))
                .onTapGesture { select(at: $0) }

            VStack(spacing: 0) {
                SearchBar()
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            // Hold the national view for a beat, then let the markers land.
            withAnimation(.easeOut(duration: 1.5).delay(0.15)) { reveal = 1 }
        }
        .onChange(of: state.specialty) { _, _ in
            reveal = 0
            withAnimation(.easeOut(duration: 0.9)) { reveal = 1 }
        }
        .onChange(of: state.placeName) { _, new in
            guard new != nil else { return }
            flyToPlace(animated: true)
        }
    }

    // MARK: - Drawing

    private var canvas: some View {
        MapCanvas(camera: camera,
                  options: options,
                  baselineCode: state.comparison?.baseline?.provider.code,
                  selectedCode: state.selected?.provider.code,
                  here: state.hasPlace ? state.here : nil,
                  reveal: reveal)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { adopt(proxy.size) }
                    .onChange(of: proxy.size) { _, new in adopt(new) }
            }
        }
    }

    // MARK: - Camera

    /// The opening shot frames England to the viewport it actually has. Framing
    /// by a fixed width left a tall phone showing half the North Sea.
    private func adopt(_ size: CGSize) {
        canvasSize = size
        guard !hasFramed, size.width > 0, size.height > 0 else { return }
        hasFramed = true

        // Launched straight into a place (a deep link, or returning): skip the
        // national shot and open where the user is.
        if state.placeName != nil { flyToPlace(animated: false); return }
        // Frame into the uncovered strip, not the whole screen: the results
        // panel sits over the bottom third, and England centred in the full
        // rectangle puts the south coast underneath it.
        let visibleHeight = max(size.height - bottomInset, size.height * 0.4)
        guard var framed = MapCamera.framing(MapCamera.englandBounds,
                                             aspect: Double(size.width / visibleHeight),
                                             padding: 1.04) else { return }
        let scale = Double(size.width) / framed.width
        framed.centre.y -= Double(bottomInset) / (2 * scale)
        camera = framed
    }

    /// Frame the area around a place: close enough to see streets' worth of
    /// detail, wide enough that the alternatives worth travelling to are on
    /// screen at the same time. Thirty-five miles across is about an hour's
    /// travel in any direction, which is the real decision radius.
    private func flyToPlace(animated: Bool) {
        var target = MapCamera(lat: state.latitude, lon: state.longitude,
                               milesAcross: Self.localMilesAcross)
        if canvasSize.width > 0 {
            let scale = Double(canvasSize.width) / target.width
            target.centre.y -= Double(bottomInset) / (2 * scale)
        }
        guard animated else { camera = target; reveal = 1; return }
        reveal = 0
        withAnimation(.smooth(duration: 1.15)) { camera = target }
        withAnimation(.easeOut(duration: 0.8).delay(0.5)) { reveal = 1 }
    }

    /// Thirty-eight miles across is about an hour's travel in any direction,
    /// which is the real radius of the decision: close enough to see streets,
    /// wide enough that the alternatives worth the journey are on screen at
    /// the same time as the one you were sent to.
    private static let localMilesAcross = 38.0

    private var pan: some Gesture {
        DragGesture()
            .onChanged { value in
                guard canvasSize.width > 0 else { return }
                let scale = Double(canvasSize.width) / camera.width
                camera.centre.x -= Double(value.translation.width - lastDrag.width) / scale
                camera.centre.y += Double(value.translation.height - lastDrag.height) / scale
                lastDrag = value.translation
            }
            .onEnded { _ in lastDrag = .zero }
    }

    private var zoom: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let anchor = zoomAnchor ?? camera.logWidth
                zoomAnchor = anchor
                // Clamp: all of Britain at one end, a few streets at the other.
                camera.logWidth = min(max(anchor - log(value.magnification),
                                          log(MapCamera.closestWidth)),
                                      log(MapCamera.widestWidth))
            }
            .onEnded { _ in zoomAnchor = nil }
    }

    // MARK: - Hit testing

    private func select(at point: CGPoint) {
        guard canvasSize.width > 0 else { return }
        let projector = MapProjector(camera: camera, size: canvasSize)
        var best: (option: Option, distance: CGFloat)?
        for option in options {
            let p = projector.point(lat: option.provider.lat, lon: option.provider.lon)
            let d = hypot(p.x - point.x, p.y - point.y)
            // A 34pt target regardless of how small the dot is drawn.
            if d < 34, best == nil || d < best!.distance {
                best = (option, d)
            }
        }
        withAnimation(.snappy(duration: 0.25)) {
            state.selected = best?.option
        }
    }
}

// MARK: - The canvas

/// Separated out and made `Animatable` so SwiftUI interpolates the camera and
/// redraws, which is what turns a jump into a flight.
private struct MapCanvas: View, Animatable {
    var camera: MapCamera
    let options: [Option]
    let baselineCode: String?
    let selectedCode: String?
    let here: CLLocationCoordinate2D?
    var reveal: Double

    @State private var paths: MapPaths?

    /// Centre and zoom animate together; zoom in log space so the flight is
    /// even rather than crawling at the end.
    var animatableData: AnimatablePair<AnimatablePair<Double, Double>,
                                       AnimatablePair<Double, Double>> {
        get { .init(.init(camera.centre.x, camera.centre.y),
                    .init(camera.logWidth, reveal)) }
        set {
            camera.centre.x = newValue.first.first
            camera.centre.y = newValue.first.second
            camera.logWidth = newValue.second.first
            reveal = newValue.second.second
        }
    }

    var body: some View {
        Canvas(opaque: true, rendersAsynchronously: false) { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .color(.ink))
            guard let paths else { return }
            let projector = MapProjector(camera: camera, size: size)
            draw(land: paths, in: &context, size: size, projector: projector)
            draw(markers: &context, projector: projector)
        }
        .task {
            if paths == nil, let shapes = try? MapShapes.bundled() {
                paths = MapPaths(shapes)
            }
        }
    }

    /// Coastline and county lines, drawn through the canvas transform so the
    /// eleven thousand points are laid down once and then moved, rather than
    /// recomputed every frame.
    private func draw(land paths: MapPaths, in context: inout GraphicsContext,
                      size: CGSize, projector: MapProjector) {
        var ctx = context
        ctx.translateBy(x: size.width / 2, y: size.height / 2)
        ctx.scaleBy(x: projector.scale, y: -projector.scale)
        ctx.translateBy(x: -camera.centre.x, y: -camera.centre.y)

        let hair = 1.0 / projector.scale

        ctx.fill(paths.context, with: .color(Color(red: 0.055, green: 0.062, blue: 0.082)))
        ctx.stroke(paths.context, with: .color(Color(red: 0.11, green: 0.12, blue: 0.15)),
                   lineWidth: hair)
        ctx.fill(paths.england, with: .color(Color(red: 0.082, green: 0.092, blue: 0.118)))

        // County and borough lines fade in as they become meaningful. At the
        // national view they would be noise; close in, they are the difference
        // between a map and a scatter plot.
        let detail = 1 - min(max((projector.milesPerPoint - 0.18) / 0.55, 0), 1)
        if detail > 0.01 {
            ctx.stroke(paths.divisions,
                       with: .color(Color(red: 0.27, green: 0.30, blue: 0.37)
                           .opacity(detail)),
                       lineWidth: hair)
        }
        ctx.stroke(paths.england, with: .color(Color(red: 0.22, green: 0.25, blue: 0.31)),
                   lineWidth: hair * 1.2)
    }

    private func draw(markers context: inout GraphicsContext, projector: MapProjector) {
        // Markers land nearest-first, so the eye is led to where you are
        // rather than watching four hundred dots appear at once.
        let ranked = options.enumerated().sorted { $0.element.miles < $1.element.miles }

        var selectedMark: (CGPoint, Option)?

        for (rank, pair) in ranked.enumerated() {
            let option = pair.element
            let point = projector.point(lat: option.provider.lat, lon: option.provider.lon)
            guard projector.isVisible(point) else { continue }

            let share = Double(rank) / Double(max(ranked.count - 1, 1))
            let progress = entrance(share: share)
            guard progress > 0.01 else { continue }

            let isBaseline = option.provider.code == baselineCode
            let isSelected = option.provider.code == selectedCode
            let radius = WaitRamp.radius(waiting: option.service.waiting) * progress
            let colour = WaitRamp.color(pctWithin18: option.service.pctWithin18)

            // One in ten services clears the standard. Give them a halo as
            // well as a colour: the threshold is the story, and a threshold
            // deserves a channel of its own rather than a shade of one.
            if WaitRamp.meetsStandard(option.service.pctWithin18) {
                context.fill(circle(at: point, r: radius + 6),
                             with: .color(colour.opacity(0.16 * progress)))
                context.fill(circle(at: point, r: radius + 3),
                             with: .color(colour.opacity(0.22 * progress)))
            }

            // A dark ring so overlapping dots stay countable.
            context.fill(circle(at: point, r: radius + 1.4),
                         with: .color(Color.ink.opacity(0.85 * progress)))
            context.fill(circle(at: point, r: radius),
                         with: .color(colour.opacity(progress)))

            if isBaseline {
                // Where you were referred. Marked by shape, never by colour —
                // colour is already carrying performance and cannot carry
                // identity as well.
                context.stroke(circle(at: point, r: radius + 4.5),
                               with: .color(Color.ink.opacity(progress)),
                               lineWidth: 3.5)
                context.stroke(circle(at: point, r: radius + 4.5),
                               with: .color(.white.opacity(0.95 * progress)),
                               lineWidth: 1.8)
            }
            if isSelected { selectedMark = (point, option) }
        }

        if let (point, option) = selectedMark {
            let radius = WaitRamp.radius(waiting: option.service.waiting)
            context.stroke(circle(at: point, r: radius + 9),
                           with: .color(.white), lineWidth: 2)
            context.stroke(circle(at: point, r: radius + 14),
                           with: .color(.white.opacity(0.25)), lineWidth: 1)
        }

        if let here {
            let point = projector.point(lat: here.latitude, lon: here.longitude)
            context.fill(circle(at: point, r: 13),
                         with: .color(.white.opacity(0.10 * reveal)))
            context.fill(circle(at: point, r: 5.5), with: .color(.ink))
            context.fill(circle(at: point, r: 4), with: .color(.white))
        }
    }

    /// A marker's own slice of the reveal: each one gets a window, and the
    /// windows overlap, so the group arrives as a wave rather than a parade.
    private func entrance(share: Double) -> Double {
        let window = 0.45
        let start = share * (1 - window)
        return min(max((reveal - start) / window, 0), 1)
    }

    private func circle(at p: CGPoint, r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
}

// MARK: - Search

private struct SearchBar: View {
    @Environment(AppState.self) private var state
    @State private var text = ""
    @State private var missed = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "location.magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(missed ? 0.75 : 0.4))

            TextField("", text: $text, prompt:
                        Text(missed ? "Not a postcode we know" : "Your postcode")
                .foregroundColor(.white.opacity(0.35)))
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused)
                .onSubmit(resolve)
                .onChange(of: text) { _, _ in missed = false }

            if !text.isEmpty {
                Button {
                    text = ""; focused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.3))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay {
            Capsule().stroke(missed ? Color.referred.opacity(0.6) : Color.inkLine,
                             lineWidth: 1)
        }
        .padding(.top, 8)
    }

    private func resolve() {
        guard let place = state.places?.find(text) else {
            withAnimation(.snappy) { missed = true }
            return
        }
        focused = false
        text = place.outcode
        state.setPlace(place)
    }
}

// MARK: - Default cameras

extension MapCamera {
    /// The corners of England, Scillies to Northumberland. The data is
    /// England's, so the opening shot is England's — framing the whole UK
    /// would spend a third of the screen on the Highlands and the sea.
    static let englandBounds = [
        Mercator.project(lat: 49.92, lon: -6.05),
        Mercator.project(lat: 55.84, lon: 1.78),
    ]

    /// A sensible starting frame before the viewport size is known.
    static let england = MapCamera(lat: 52.86, lon: -2.1, milesAcross: 300)

    static let widestWidth = MapCamera(lat: 54, lon: -2, milesAcross: 900).width
    static let closestWidth = MapCamera(lat: 54, lon: -2, milesAcross: 4).width
}
