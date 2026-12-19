import SwiftUI

struct ProviderDetailView: View {
    let option: Option
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    private var script: String {
        """
        I'd like to be referred to \(option.provider.displayName) for \
        \(option.service.specialtyLabel.lowercased()), rather than my local trust.

        I understand that under NHS patient choice I can choose any provider holding a \
        qualifying NHS Standard Contract, and that this does not need approval from the \
        Integrated Care Board in advance.
        """
    }

    /// Says what the distribution actually shows, in a sentence, rather than
    /// leaving the reader to interpret a chart.
    private var queueSentence: String {
        let s = option.service
        let within = Int(s.pctWithin18.rounded())
        let over = s.pctOver52
        let tail = over >= 1
            ? " \(over.formatted(.number.precision(.fractionLength(1))))% have been waiting over a year."
            : " Almost nobody here has been waiting over a year."
        return "Each bar is one week. \(within)% of the people on this list are inside "
             + "the 18-week standard, and the longest waits sit to the right of the line."
             + tail
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.ink.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(option.provider.displayName)
                                .font(.figure(23, .bold))
                            Text("\(option.provider.placeLabel) · \(option.provider.postcode)")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.45))
                        }

                        HStack(spacing: 0) {
                            figure(option.medianWeeks.formatted(.number.precision(.fractionLength(1))),
                                   "median wait, weeks", .sooner)
                            divider
                            figure("\(Int(option.service.pctWithin18.rounded()))%", "seen within 18 wks")
                            divider
                            figure("\(option.minutes)", "min away, est.")
                        }
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity)
                        .cardSurface()

                        section("The shape of this queue") {
                            VStack(alignment: .leading, spacing: 12) {
                                QueueShape(shape: option.service.shape)
                                Text(queueSentence)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cardSurface()
                        }

                        section("The list here") {
                            row("People waiting", option.service.waiting.formatted())
                            row("Waiting over a year",
                                "\(option.service.pctOver52.formatted(.number.precision(.fractionLength(1))))%")
                            row("Distance",
                                "\(option.miles.formatted(.number.precision(.fractionLength(1)))) miles")
                        }

                        section("What to say to your GP") {
                            Text(script)
                                .font(.system(size: 13))
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.sooner.opacity(0.08), in: .rect(cornerRadius: 12))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.sooner.opacity(0.25), lineWidth: 1)
                                }

                            Button {
                                UIPasteboard.general.string = script
                            } label: {
                                Label("Copy", systemImage: "doc.on.doc")
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Color.sooner.opacity(0.16), in: .rect(cornerRadius: 11))
                                    .foregroundStyle(Color.sooner)
                            }
                            .buttonStyle(.plain)
                        }

                        Text("""
                        Your GP decides whether a referral is clinically appropriate. Patient \
                        choice does not apply to urgent or cancer pathways, maternity care, or \
                        if you are already being treated for this condition.
                        """)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.38))
                    }
                    .padding(20)
                    .padding(.bottom, 30)
                }
            }
            .preferredColorScheme(.dark)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(Color.sooner)
                }
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.inkLine).frame(width: 1, height: 34)
    }

    private func figure(_ value: String, _ label: String, _ tint: Color = .white) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.figure(21, .bold)).monospacedDigit().foregroundStyle(tint)
            Text(label)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.42))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func section<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 9.5, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.35))
            content()
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 13)).foregroundStyle(.white.opacity(0.6))
            Spacer()
            Text(value).font(.figure(13)).monospacedDigit()
        }
        .padding(.vertical, 2)
    }
}

struct MethodSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss


    var body: some View {
        NavigationStack {
            ZStack {
                Color.ink.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if let d = state.dataset {
                            block("Where the numbers come from", d.source)
                            block("What the median means", d.measure)
                            block("England, for comparison", """
                            \(d.nationalWaiting.formatted()) people were on a consultant-led \
                            waiting list. The median wait was \(d.nationalMedianWeeks.formatted()) \
                            weeks and \(d.nationalPctWithin18.formatted())% had been waiting under \
                            18 weeks, against a 92% standard.
                            """)
                        }
                        block("Distance and journey time", Geo.explanation)
                    }
                    .padding(20)
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Method")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(Color.sooner)
                }
            }
        }
    }

    private func block(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 13, weight: .bold))
            Text(body).font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.65))
        }
    }
}
