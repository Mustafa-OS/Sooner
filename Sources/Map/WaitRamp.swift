import SwiftUI

/// The colour scale for the map.
///
/// **What it encodes, and why that choice.** The obvious variable is the median
/// wait — but across England the medians barely move: eight hospitals in ten
/// sit between six and seventeen weeks, so a map coloured by median is one
/// flat wash. The variable that actually varies is the share of people seen
/// inside the 18-week standard: from 8% at the worst service to 100% at the
/// best. That is also the NHS's own headline measure, and it is the app's
/// argument in one number — the typical patient is fine almost everywhere,
/// and the tail is where the damage is.
///
/// **Why diverging, and where the middle is.** A diverging scale needs a
/// midpoint the reader already believes in. There is a real one: the NHS
/// constitutional standard is that **92% of patients start treatment within
/// 18 weeks**. So 92% is the midpoint and it is painted grey, the colour of
/// nothing in particular. Clear it and you glow teal. Miss it and you glow
/// warm, brighter the further you fall.
///
/// Only 10.6% of services in England clear it. The map is mostly warm because
/// the country is mostly missing the standard, and a scale that hid that would
/// be a prettier lie.
///
/// The steps are not eyeballed: each arm was checked for monotone lightness, a
/// visible gap between steps (OKLCH ΔL ≥ 0.06), a single hue, and at least 3:1
/// contrast against the page. On a dark page the ramp brightens away from the
/// midpoint, so the standard is the dimmest point rather than the lightest.
nonisolated enum WaitRamp {

    /// The constitutional standard: 92% of patients within 18 weeks.
    static let standardShare = 92.0

    /// Anchored on the percentage seen within 18 weeks.
    static let stops: [(share: Double, color: Color)] = [
        (35,  Color(red: 1.000, green: 0.541, blue: 0.361)),   // #FF8A5C  failing badly
        (65,  Color(red: 0.886, green: 0.357, blue: 0.235)),   // #E25B3C
        (82,  Color(red: 0.659, green: 0.357, blue: 0.259)),   // #A85B42
        (92,  Color(red: 0.361, green: 0.392, blue: 0.447)),   // #5C6472  exactly the standard
        (94,  Color(red: 0.180, green: 0.584, blue: 0.514)),   // #2E9583
        (97,  Color(red: 0.310, green: 0.827, blue: 0.714)),   // #4FD3B6
        (100, Color(red: 0.549, green: 0.961, blue: 0.855)),   // #8CF5DA  everyone seen in time
    ]

    static func color(pctWithin18: Double) -> Color {
        guard let first = stops.first, let last = stops.last else { return .gray }
        if pctWithin18 <= first.share { return first.color }
        if pctWithin18 >= last.share { return last.color }
        for i in 1..<stops.count where pctWithin18 <= stops[i].share {
            let lower = stops[i - 1], upper = stops[i]
            let span = upper.share - lower.share
            let t = span > 0 ? (pctWithin18 - lower.share) / span : 0
            return lower.color.mix(with: upper.color, by: t)
        }
        return last.color
    }

    static func meetsStandard(_ pctWithin18: Double) -> Bool {
        pctWithin18 >= standardShare
    }

    /// Dot area carries list size; dot colour carries performance. Area rather
    /// than radius, because area is what the eye actually compares.
    static func radius(waiting: Int) -> CGFloat {
        let scaled = sqrt(Double(max(waiting, 1))) / sqrt(12000.0)
        return CGFloat(min(max(2.8 + scaled * 8.5, 2.8), 11.0))
    }
}

/// The key. Always present, because colour is carrying a quantity here and an
/// unlabelled gradient is decoration.
struct WaitRampKey: View {
    var compact = false

    /// The ramp runs right to left in data terms — worst at the left edge,
    /// best at the right — so the gradient is laid out in that order.
    private var gradientStops: [Gradient.Stop] {
        WaitRamp.stops.map {
            .init(color: $0.color, location: ($0.share - 35) / 65)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            GeometryReader { proxy in
                let w = proxy.size.width
                ZStack(alignment: .leading) {
                    LinearGradient(stops: gradientStops,
                                   startPoint: .leading, endPoint: .trailing)
                    .clipShape(Capsule())

                    // The standard, marked on the scale itself.
                    Rectangle()
                        .fill(Color.ink)
                        .frame(width: 1.5)
                        .offset(x: w * ((WaitRamp.standardShare - 35) / 65))
                }
            }
            .frame(height: compact ? 5 : 7)

            HStack(spacing: 0) {
                Text("missing it badly")
                Spacer(minLength: 4)
                Text("92% standard")
                    .foregroundStyle(.white.opacity(0.6))
                Spacer(minLength: 4)
                Text("meeting it")
            }
            .font(.system(size: compact ? 8 : 9, weight: .medium))
            .foregroundStyle(.white.opacity(0.38))
        }
    }
}
