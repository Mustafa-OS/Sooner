import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
//  THE ONLY FILE IN THE PROJECT THAT TOUCHES AN OS HINGE API.
//
//  Verified against the iOS 27.2 SDK (SwiftUICore), not guessed:
//
//    struct DeviceHinge         { var status: Status; var angle: Angle }
//    DeviceHinge.Status         static .closed / .partiallyOpen / .fullyOpen
//                               (a struct with static properties, NOT an enum)
//    struct DeviceHingeContext  { var hinge: DeviceHinge? }   // nil = no hinge
//    View.onHingeChange(isEnabled:_:)  (oldContext, newContext) -> Void
//    GeometryProxy.reservedRegions(kind:options:layoutDirectionBehavior:)
//                               -> [ReservedRegion]
//    struct ReservedRegion      { kind, frame: CGRect, margins, isActive: Bool }
//    ReservedRegion.Kind        static .occlusion / .division
//
//  All of the above are @available(anyAppleOS 27.1, *), hence the availability
//  check — the deployment target is iOS 18, so this file must compile and run
//  on phones that have never heard of a hinge.
//
//  No Xcode 27.1+? Build with DUO_SDK off (project.yml) and the app still
//  compiles and runs, reporting .flat — which is what a slab phone reports.
// ─────────────────────────────────────────────────────────────────────────────

extension View {
    /// Bridges the operating system's hinge reporting into a single `FoldState`.
    func readingFold(into state: Binding<FoldState>) -> some View {
        modifier(FoldReader(state: state))
    }
}

private struct FoldReader: ViewModifier {
    @Binding var state: FoldState

    func body(content: Content) -> some View {
        content
            .background {
                // Reserved regions are read off a GeometryProxy, so we need one
                // behind the content. Color.clear costs nothing to draw.
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { readDivision(from: proxy) }
                        .onChange(of: proxy.size) { _, _ in readDivision(from: proxy) }
                }
            }
            .observingHinge(into: $state)
    }

    private func readDivision(from proxy: GeometryProxy) {
        #if DUO_SDK
        if #available(iOS 27.1, *) {
            // `isActive` is the system's own answer to "is there a crease right
            // now", which beats inferring it from a zero rect.
            let division = proxy
                .reservedRegions(kind: .division)
                .first { $0.isActive }
            state.division = division?.frame ?? .zero
            return
        }
        #endif
        state.division = .zero
    }
}

private extension View {
    @ViewBuilder
    func observingHinge(into state: Binding<FoldState>) -> some View {
        #if DUO_SDK
        if #available(iOS 27.1, *) {
            // Two arguments: the previous context and the new one. We only want
            // the new one. `hinge` is nil on any device without a hinge.
            self.onHingeChange { _, newContext in
                state.wrappedValue.shape = Self.shape(from: newContext)
            }
        } else {
            self
        }
        #else
        self
        #endif
    }

    #if DUO_SDK
    @available(iOS 27.1, *)
    static func shape(from context: DeviceHingeContext) -> FoldState.Shape {
        guard let hinge = context.hinge else { return .flat }
        // Status is a struct with static members, so compare rather than switch.
        if hinge.status == .closed        { return .folded }
        if hinge.status == .partiallyOpen { return .propped }
        return .flat
    }
    #endif
}
