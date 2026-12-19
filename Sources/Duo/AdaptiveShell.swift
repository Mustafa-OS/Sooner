import SwiftUI

/// The layout container the whole app sits inside.
///
/// You give it three ways to draw the same thing and it picks one from the fold.
/// Nothing feature-specific lives here, so whatever the brief turns out to be at
/// 10:30 this file does not change.
///
/// - `glanceable` draws on the shut outer screen. One number, large. You cannot
///   read a dashboard while you are talking.
/// - `propped` draws while the device stands on its own, and is handed the hinge's
///   rectangle so it can lay out around the gap rather than under it.
/// - `expanded` draws on the big inner screen, and on every ordinary phone and iPad.
///
/// The common failure in Duo apps right now is a layout that only works in one of
/// these. Three closures, one of which is the normal-phone layout, is how you avoid it.
struct AdaptiveShell<Glanceable: View, Propped: View, Expanded: View>: View {
    let fold: FoldState

    @ViewBuilder var glanceable: () -> Glanceable
    /// Receives the hinge rectangle in window coordinates. `.zero` means no gap.
    @ViewBuilder var propped: (CGRect) -> Propped
    @ViewBuilder var expanded: () -> Expanded

    var body: some View {
        Group {
            switch fold.shape {
            case .folded:  glanceable()
            case .propped: propped(fold.division)
            case .flat:    expanded()
            }
        }
        // Keep the safe area on. On the Duo the status bar can sit along the *side*
        // of the display next to the front camera, even in portrait, which no other
        // iPhone does. Ignoring the safe area here is how text ends up underneath it.
        .animation(.smooth(duration: 0.28), value: fold.shape)
    }
}

/// Splits the propped screen into the half above the hinge and the half below it,
/// leaving the hinge itself empty. Use for the tabletop posture: camera or content
/// up top, controls down below, nothing lost in the crease.
struct HingeSplit<Top: View, Bottom: View>: View {
    let division: CGRect
    @ViewBuilder var top: () -> Top
    @ViewBuilder var bottom: () -> Bottom

    var body: some View {
        GeometryReader { proxy in
            let gap = division == .zero ? 0 : division.height
            let topHeight = division == .zero
                ? proxy.size.height / 2
                : division.minY

            VStack(spacing: 0) {
                top().frame(height: max(topHeight, 0))
                Color.clear.frame(height: gap)   // the crease, left deliberately empty
                bottom().frame(maxHeight: .infinity)
            }
        }
    }
}

/// Drop this on top of anything while building to see what the fold is reporting.
/// Delete it before the demo.
struct FoldDebugBadge: View {
    let fold: FoldState

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).bold()
            if fold.division != .zero {
                Text("crease \(Int(fold.division.width))×\(Int(fold.division.height))")
            }
        }
        .font(.caption2.monospaced())
        .padding(6)
        .background(.black.opacity(0.7), in: .rect(cornerRadius: 6))
        .foregroundStyle(.white)
    }

    private var label: String {
        switch fold.shape {
        case .flat:    "flat"
        case .folded:  "folded"
        case .propped: "propped · \(fold.posture == .book ? "book" : "tabletop")"
        }
    }
}
