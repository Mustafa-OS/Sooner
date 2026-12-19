import SwiftUI

@main
struct SoonerApp: App {
    @State private var fold = FoldState()
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView(fold: fold)
                .readingFold(into: $fold)
                .environment(state)
        }
    }
}

struct RootView: View {
    let fold: FoldState
    @Environment(AppState.self) private var state

    var body: some View {
        AdaptiveShell(fold: fold) {
            GlanceView()                      // shut — outer screen
        } propped: { division in
            HingeSplit(division: division) {
                GlanceView()
            } bottom: {
                MapScreen()
            }
        } expanded: {
            MapScreen()                       // opened out, and every normal phone
        }
    }
}

/// The outer screen, and the top half when propped. One comparison, nothing else.
/// You cannot read a table on a 5.4-inch screen held at arm's length, and you do
/// not need to: the only thing that matters is the gap between two numbers.
struct GlanceView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            if let c = state.comparison, let h = c.headline, let best = c.best {
                VStack(alignment: .leading, spacing: 10) {
                    Text(c.specialty.replacingOccurrences(of: " Service", with: "").uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(.white.opacity(0.4))

                    WeeksFigure(weeks: h.from, size: 32, tint: .referred)
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.3))
                        Text("\(Int((h.from - h.to).rounded())) weeks sooner")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    WeeksFigure(weeks: h.to, size: 32, tint: .sooner)

                    Text(best.provider.displayName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(2)
                    Text("\(best.miles, format: .number.precision(.fractionLength(1))) mi · ~\(best.minutes) min")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.4))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(22)
            }
        }
        .preferredColorScheme(.dark)
    }
}
