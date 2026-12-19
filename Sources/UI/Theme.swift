import SwiftUI

// A small, strict visual system. Mostly monochrome on near-black, with one
// accent that always means the same thing: sooner. The only other colour is
// the baseline marker, and it is semantic — where you were sent, for contrast.

extension Color {
    static let ink        = Color(red: 0.035, green: 0.040, blue: 0.055)   // page
    static let inkRaised  = Color(red: 0.075, green: 0.082, blue: 0.102)   // cards
    static let inkLine    = Color(red: 0.145, green: 0.155, blue: 0.180)   // hairlines

    /// The accent. Means "sooner" everywhere, and nothing else.
    static let sooner     = Color(red: 0.44, green: 0.92, blue: 0.80)
    /// Where you were referred. Not an alarm — a reference point.
    static let referred   = Color(red: 0.98, green: 0.58, blue: 0.42)
}

extension Font {
    /// Numbers are the product, so they get their own scale and never wrap.
    static func figure(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// A horizontal scale showing where every option sits, so the spread is visible
/// before any number is read. This is the thing a table cannot do.
struct WaitScale: View {
    let options: [Option]
    let baselineCode: String?
    let highlightCode: String?

    private var maxWeeks: Double { max(options.map(\.medianWeeks).max() ?? 1, 1) }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.inkLine)
                    .frame(height: 3)
                    .frame(maxHeight: .infinity, alignment: .center)

                ForEach(options) { option in
                    let isBaseline  = option.provider.code == baselineCode
                    let isHighlight = option.provider.code == highlightCode
                    let x = (option.medianWeeks / maxWeeks) * (w - 14)

                    Circle()
                        .fill(isBaseline ? Color.referred
                              : isHighlight ? Color.sooner
                              : Color.white.opacity(0.28))
                        .frame(width: isBaseline || isHighlight ? 14 : 7,
                               height: isBaseline || isHighlight ? 14 : 7)
                        .overlay {
                            if isBaseline || isHighlight {
                                Circle().stroke(Color.ink, lineWidth: 2.5)
                            }
                        }
                        .offset(x: x + (isBaseline || isHighlight ? 0 : 3.5))
                        .frame(maxHeight: .infinity, alignment: .center)
                }
            }
        }
        .frame(height: 18)
    }
}

/// Weeks, rendered big, with the unit kept visually subordinate.
struct WeeksFigure: View {
    let weeks: Double
    var size: CGFloat = 34
    var tint: Color = .white

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(weeks, format: .number.precision(.fractionLength(1)))
                .font(.figure(size, .bold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text("wks")
                .font(.system(size: size * 0.36, weight: .semibold, design: .rounded))
                .foregroundStyle(tint.opacity(0.45))
        }
    }
}

/// Small label/value pair used across cards.
struct Stat: View {
    let value: String
    let label: String
    var tint: Color = .white

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.figure(15, .semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.42))
        }
    }
}

extension View {
    func cardSurface() -> some View {
        self.background(Color.inkRaised, in: .rect(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.inkLine, lineWidth: 1)
            }
    }
}

/// The shape of a queue: how long the people currently waiting have been waiting.
///
/// Every other tool in this space reduces a waiting list to one average. The
/// published data is a distribution, and the distribution is what tells you
/// whether a service is slow-but-steady or has a long tail that might be you.
struct QueueShape: View {
    let shape: [Int]
    var barWidth: CGFloat = 5
    var height: CGFloat = 86
    var showsStandard = true

    private var peak: Int { max(shape.max() ?? 1, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .bottom, spacing: 1) {
                ForEach(Array(shape.enumerated()), id: \.offset) { week, count in
                    let past = week >= Service.standardWeeks
                    RoundedRectangle(cornerRadius: 1)
                        .fill(past ? Color.referred.opacity(0.55) : Color.sooner.opacity(0.9))
                        .frame(width: barWidth,
                               height: max(1.5, (CGFloat(count) / CGFloat(peak)) * height))
                }
            }
            .frame(height: height, alignment: .bottom)
            .overlay(alignment: .bottomLeading) {
                if showsStandard {
                    Rectangle()
                        .fill(.white.opacity(0.28))
                        .frame(width: 1, height: height + 5)
                        .offset(x: CGFloat(Service.standardWeeks) * (barWidth + 1) - 1)
                }
            }

            if showsStandard {
                HStack(spacing: 0) {
                    Text("0")
                    Spacer()
                    Text("18-week standard")
                        .foregroundStyle(.white.opacity(0.5))
                    Spacer()
                    Text("52+")
                }
                .font(.system(size: 9, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.3))
            }
        }
    }
}

/// The same shape, shrunk to sit inside a list row.
struct QueueSparkline: View {
    let shape: [Int]
    var width: CGFloat = 62
    var height: CGFloat = 20

    private var peak: Int { max(shape.max() ?? 1, 1) }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width / CGFloat(max(shape.count, 1))
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(shape.enumerated()), id: \.offset) { week, count in
                    Rectangle()
                        .fill(week >= Service.standardWeeks
                              ? Color.referred.opacity(0.5)
                              : Color.sooner.opacity(0.75))
                        .frame(width: max(w - 0.4, 0.8),
                               height: max(1, (CGFloat(count) / CGFloat(peak)) * proxy.size.height))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: width, height: height)
    }
}
