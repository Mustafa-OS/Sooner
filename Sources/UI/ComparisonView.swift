import SwiftUI

struct ComparisonView: View {
    @Environment(AppState.self) private var state
    @State private var showingMethod = false
    @State private var showingPaywall = false
    @State private var selected: Option?
    @Namespace private var segNamespace

    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()

            if let comparison = state.comparison, let dataset = state.dataset {
                GeometryReader { proxy in
                    // The iPhone Duo's inner screen is 669pt wide; an ordinary
                    // iPhone is about 402. Stretching one column across that is
                    // exactly how unoptimised apps look on it — acres of empty
                    // line length and a list you have to scroll past the fold.
                    // Past ~600pt we split: the comparison stays put on the left
                    // while the list scrolls on the right. iPads get it too.
                    if proxy.size.width > 600 {
                        HStack(alignment: .top, spacing: 24) {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 20) {
                                    header(dataset)
                                    Hero(comparison: comparison)
                                    scale(comparison)
                                    if let baseline = comparison.baseline {
                                        baselineShape(baseline)
                                    }
                                    footer(dataset)
                                }
                            }
                            .frame(width: (proxy.size.width - 64) * 0.46)

                            VStack(alignment: .leading, spacing: 14) {
                                orderingPicker
                                ScrollView {
                                    list(comparison).padding(.bottom, 24)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 22) {
                                header(dataset)
                                Hero(comparison: comparison)
                                scale(comparison)
                                orderingPicker
                                list(comparison)
                                footer(dataset)
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 8)
                            .padding(.bottom, 40)
                        }
                    }
                }
            } else {
                ContentUnavailableView("No data",
                    systemImage: "exclamationmark.triangle",
                    description: Text(state.loadError ?? "The bundled dataset did not load."))
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            // Deep-links for demos and for screenshotting without tapping:
            //   -detail  opens the soonest provider
            //   -method  opens the sources and method sheet
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-detail") { selected = state.comparison?.best }
            if args.contains("-method") { showingMethod = true }
            if args.contains("-paywall") { showingPaywall = true }
        }
        .sheet(isPresented: $showingMethod) { MethodSheet() }
        .sheet(item: $selected) { ProviderDetailView(option: $0) }
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }

    private func header(_ dataset: Dataset) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Menu {
                Picker("Specialty", selection: Binding(
                    get: { state.specialty },
                    set: { state.specialty = $0 })) {
                        ForEach(dataset.specialties, id: \.self) { spec in
                            Text(spec.replacingOccurrences(of: " Service", with: "")).tag(spec)
                        }
                    }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(state.specialty.replacingOccurrences(of: " Service", with: ""))
                        .font(.figure(27, .bold))
                        .foregroundStyle(.white)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.sooner)
                }
            }
            Text("NHS England waiting lists · \(dataset.period)")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.45))
        }
        .padding(.top, 4)
    }

    private func scale(_ comparison: Comparison) -> some View {
        let weeks = comparison.options.map(\.medianWeeks)
        return VStack(alignment: .leading, spacing: 9) {
            WaitScale(options: comparison.options,
                      baselineCode: state.referredTo,
                      highlightCode: comparison.best?.provider.code)
            HStack(spacing: 14) {
                Text("\(Int((weeks.min() ?? 0).rounded()))")
                Spacer(minLength: 0)
                key(.sooner, "soonest")
                key(.referred, "where you were sent")
                Spacer(minLength: 0)
                Text("\(Int((weeks.max() ?? 0).rounded())) wks")
            }
            .font(.system(size: 9.5, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.32))
        }
    }

    /// On a wide screen there is room to show the queue you were put in, not
    /// just its headline number. This is the chart nobody else draws.
    private func baselineShape(_ baseline: Option) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("THE QUEUE YOU WERE PUT IN")
                .font(.system(size: 9, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.35))
            QueueShape(shape: baseline.service.shape, barWidth: 4, height: 64)
            Text("\(baseline.service.waiting.formatted()) people waiting at \(baseline.provider.displayName). "
                 + "\(Int(baseline.service.pctWithin18.rounded()))% are inside the 18-week standard.")
                .font(.system(size: 11.5))
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func key(_ colour: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(colour).frame(width: 6, height: 6)
            Text(label).foregroundStyle(.white.opacity(0.45))
        }
    }

    private var orderingPicker: some View {
        HStack(spacing: 4) {
            ForEach(Ordering.allCases, id: \.self) { option in
                let active = state.ordering == option
                Button {
                    withAnimation(.snappy(duration: 0.22)) { state.ordering = option }
                } label: {
                    Text(option.label)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(active ? Color.ink : .white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if active {
                                Capsule().fill(Color.sooner)
                                    .matchedGeometryEffect(id: "seg", in: segNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.inkRaised, in: .capsule)
        .overlay { Capsule().stroke(Color.inkLine, lineWidth: 1) }
    }

    private func list(_ comparison: Comparison) -> some View {
        VStack(spacing: 10) {
            ForEach(comparison.options) { option in
                Button { selected = option } label: {
                    OptionRow(option: option,
                              isBaseline: option.provider.code == state.referredTo,
                              isBest: option.provider.code == comparison.best?.provider.code,
                              weeksSaved: comparison.weeksSaved(option),
                              extraMinutes: comparison.extraMinutes(option))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func footer(_ dataset: Dataset) -> some View {
        Button { showingMethod = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                Text("Median wait of people currently on the list — not a prediction of yours. Source and method.")
                    .multilineTextAlignment(.leading)
            }
            .font(.system(size: 11))
            .foregroundStyle(.white.opacity(0.4))
        }
        .buttonStyle(.plain)
    }
}

/// The money shot: two numbers and an arrow.
struct Hero: View {
    let comparison: Comparison

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let baseline = comparison.baseline {
                VStack(alignment: .leading, spacing: 2) {
                    Text("YOU WERE REFERRED TO")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.35))
                    Text(baseline.provider.displayName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }

            if let h = comparison.headline, let best = comparison.best {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    WeeksFigure(weeks: h.from, size: 40, tint: .referred)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white.opacity(0.3))
                    WeeksFigure(weeks: h.to, size: 40, tint: .sooner)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("\(Int((h.from - h.to).rounded())) weeks sooner at \(best.provider.displayName)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    let extra = comparison.extraMinutes(best)
                    Text(extra >= 0
                         ? "about \(extra) min further to travel"
                         : "and about \(-extra) min closer")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .cardSurface()
    }
}

struct OptionRow: View {
    let option: Option
    let isBaseline: Bool
    let isBest: Bool
    let weeksSaved: Double
    let extraMinutes: Int

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(option.provider.displayName)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(isBaseline ? 0.75 : 0.95))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                HStack(spacing: 6) {
                    Text(option.provider.district ?? "")
                        .lineLimit(1)
                    Text("·")
                    Text("\(option.miles, format: .number.precision(.fractionLength(1))) mi")
                    Text("·")
                    Text("~\(option.minutes) min")
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.42))
                .lineLimit(1)

                if isBaseline {
                    Text("WHERE YOU WERE SENT")
                        .font(.system(size: 8, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Color.referred)
                } else if weeksSaved > 0.5 {
                    Text("\(Int(weeksSaved.rounded())) wks sooner" +
                         (extraMinutes > 0 ? " · +\(extraMinutes) min" : ""))
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(Color.sooner.opacity(0.95))
                }
            }

            Spacer(minLength: 2)

            VStack(alignment: .trailing, spacing: 3) {
                WeeksFigure(weeks: option.medianWeeks, size: 22,
                            tint: isBaseline ? .referred : isBest ? .sooner : .white)
                Text("\(Int(option.service.pctWithin18.rounded()))% in 18 wks")
                    .font(.system(size: 9.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.4))
                QueueSparkline(shape: option.service.shape, width: 68, height: 15)
                    .padding(.top, 1)
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .background(
            isBaseline ? Color.referred.opacity(0.07)
            : isBest   ? Color.sooner.opacity(0.07)
            : Color.inkRaised,
            in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(isBaseline ? Color.referred.opacity(0.35)
                        : isBest  ? Color.sooner.opacity(0.35)
                        : Color.inkLine, lineWidth: 1)
        }
    }
}

private struct DotLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.font(.system(size: 7))
            configuration.title.foregroundStyle(.white.opacity(0.45))
        }
    }
}

