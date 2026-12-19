import SwiftUI

/// The app's main screen: the country, and the list, together.
///
/// The map answers "where are they and how bad is it"; the list answers "so
/// what should I do". Neither is much use alone, which is why they share a
/// screen rather than a tab bar.
struct MapScreen: View {
    @Environment(AppState.self) private var state
    @State private var panel: PanelHeight = .peek
    @State private var dragOffset: CGFloat = 0
    @State private var showingMethod = false

    var body: some View {
        @Bindable var state = state

        GeometryReader { proxy in
            let wide = proxy.size.width > 600

            ZStack(alignment: .bottom) {
                Color.ink.ignoresSafeArea()

                if state.comparison != nil {
                    if wide {
                        // The Duo's inner screen, and iPad. There is room for
                        // both at full size, so neither has to cover the other.
                        HStack(spacing: 0) {
                            ZStack(alignment: .bottom) {
                                MapView()
                                mapKey.padding(16)
                            }
                            Divider().overlay(Color.inkLine)
                            ResultsPanel(showingMethod: $showingMethod)
                                .frame(width: min(max(proxy.size.width * 0.40, 300), 420))
                                .background(Color.ink)
                        }
                    } else {
                        MapView(bottomInset: PanelHeight.peek.points(in: proxy.size))
                        mapKey
                            .padding(.horizontal, 16)
                            .padding(.bottom, PanelHeight.peek.points(in: proxy.size) + 12)
                            .ignoresSafeArea(edges: .bottom)
                        bottomPanel(in: proxy.size)
                    }
                } else {
                    ContentUnavailableView("No data",
                        systemImage: "exclamationmark.triangle",
                        description: Text(state.loadError ?? "The bundled dataset did not load."))
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $state.selected) { ProviderDetailView(option: $0) }
        .sheet(isPresented: $showingMethod) { MethodSheet() }
        .onAppear(perform: applyDemoArguments)
    }

    /// The key for the map's colours. It lives here rather than inside the
    /// map because this is the view that knows what else is covering the
    /// screen, and a key hidden behind a panel is not a key.
    private var mapKey: some View {
        VStack(alignment: .leading, spacing: 9) {
            WaitRampKey()
            HStack(spacing: 5) {
                Text("\(state.comparison?.options.count ?? 0)")
                    .font(.figure(12, .bold))
                    .foregroundStyle(.white.opacity(0.85))
                Text("hospitals · colour is the share seen inside 18 weeks")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.38))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.inkLine, lineWidth: 1)
        }
    }

    // MARK: - The bottom panel

    private enum PanelHeight {
        case peek, full
        func points(in size: CGSize) -> CGFloat {
            switch self {
            case .peek: min(236, size.height * 0.34)
            case .full: size.height * 0.80
            }
        }
    }

    private func bottomPanel(in size: CGSize) -> some View {
        let height = panel.points(in: size)
        let offset = max(dragOffset, -(size.height * 0.80 - height))

        return VStack(spacing: 0) {
            grabber
            ResultsPanel(showingMethod: $showingMethod)
        }
        .frame(height: height - min(offset, 0))
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22,
                                   style: .continuous)
            .fill(Color.ink)
            .overlay(alignment: .top) {
                UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22,
                                       style: .continuous)
                .stroke(Color.inkLine, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.5), radius: 20, y: -6)
        }
        .offset(y: max(offset, 0))
        .gesture(
            DragGesture()
                .onChanged { dragOffset = $0.translation.height }
                .onEnded { value in
                    let goingUp = value.predictedEndTranslation.height < -60
                    let goingDown = value.predictedEndTranslation.height > 60
                    withAnimation(.snappy(duration: 0.32)) {
                        if goingUp { panel = .full }
                        else if goingDown { panel = .peek }
                        dragOffset = 0
                    }
                })
        .ignoresSafeArea(edges: .bottom)
    }

    private var grabber: some View {
        Button {
            withAnimation(.snappy(duration: 0.32)) {
                panel = panel == .peek ? .full : .peek
            }
        } label: {
            Capsule()
                .fill(Color.white.opacity(0.22))
                .frame(width: 38, height: 4)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Deep-links so a demo, or a screenshot run, can land on any screen
    /// without tapping through to it.
    private func applyDemoArguments() {
        let args = ProcessInfo.processInfo.arguments
        // Place first: setting a place clears the selection, so selecting
        // before it would be silently undone.
        if let i = args.firstIndex(of: "-at"), i + 1 < args.count,
           let place = state.places?.find(args[i + 1]) {
            state.setPlace(place)
        }
        if args.contains("-detail") { state.selected = state.comparison?.best }
        if args.contains("-method") { showingMethod = true }
        if args.contains("-list") { panel = .full }
    }
}

// MARK: - Results

/// The ranked list, and the one sentence that explains why it is ranked that way.
struct ResultsPanel: View {
    @Binding var showingMethod: Bool
    @Environment(AppState.self) private var state
    @Namespace private var segNamespace

    var body: some View {
        if let comparison = state.comparison, let dataset = state.dataset {
            VStack(alignment: .leading, spacing: 12) {
                header(dataset, comparison)
                orderingPicker
                ScrollView {
                    VStack(spacing: 9) {
                        ForEach(comparison.options) { option in
                            Button { state.selected = option } label: {
                                OptionRow(option: option,
                                          isBaseline: option.provider.code == state.referredTo,
                                          isBest: option.provider.code == comparison.best?.provider.code,
                                          weeksSaved: comparison.weeksSaved(option),
                                          extraMinutes: comparison.extraMinutes(option))
                            }
                            .buttonStyle(.plain)
                        }
                        method
                            .padding(.top, 6)
                            .padding(.bottom, 34)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
    }

    private func header(_ dataset: Dataset, _ comparison: Comparison) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Menu {
                    Picker("Specialty", selection: Binding(
                        get: { state.specialty },
                        set: { state.specialty = $0 })) {
                            ForEach(dataset.specialties, id: \.self) { spec in
                                Text(spec.replacingOccurrences(of: " Service", with: "")).tag(spec)
                            }
                        }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(state.specialty.replacingOccurrences(of: " Service", with: ""))
                            .font(.figure(21, .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.sooner)
                    }
                }
                Spacer(minLength: 0)
            }

            if let h = comparison.headline, let best = comparison.best {
                HStack(spacing: 7) {
                    Text("\(Int((h.from - h.to).rounded())) weeks sooner")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.sooner)
                    Text("at \(best.provider.displayName)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
            } else {
                Text("\(comparison.options.count) hospitals · \(state.placeName ?? "central London")")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
            }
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
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(active ? Color.ink : .white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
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

    private var method: some View {
        Button { showingMethod = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                Text("Median wait of people currently on each list — not a prediction of yours. Source and method.")
                    .multilineTextAlignment(.leading)
            }
            .font(.system(size: 10.5))
            .foregroundStyle(.white.opacity(0.38))
        }
        .buttonStyle(.plain)
    }
}
