import SwiftUI
import Adapty
import AdaptyUI

// ─────────────────────────────────────────────────────────────────────────────
//  Adapty plumbing. Signatures are from Adapty's 3.x documentation and have not
//  been compiled yet — check against autocomplete tomorrow. Confined to this file.
//
//  Pin the latest stable 3.x in Swift Package Manager:
//    • 4.0 is a PRE-RELEASE. Do not pin it blindly.
//    • 3.15.7 or later is required from Xcode 26.4 onwards.
//
//  The public SDK key is designed to ship inside the app binary, so having it in
//  project.yml is not a secret leak — it is the same key every published Adapty
//  app carries. The private key is the one that never leaves the dashboard.
// ─────────────────────────────────────────────────────────────────────────────

@MainActor
@Observable
final class Monetisation {
    private(set) var paywall: AdaptyPaywall?
    private(set) var configuration: AdaptyUI.PaywallConfiguration?
    private(set) var isSubscriber = false
    private(set) var lastError: String?

    /// The placement set up in the Adapty dashboard. One string, used everywhere.
    static let placement = "main"

    func start() async {
        let key = Bundle.main.object(forInfoDictionaryKey: "AdaptySDKKey") as? String ?? ""
        guard !key.isEmpty else {
            lastError = "No AdaptySDKKey in Info.plist — paste it into project.yml"
            return
        }

        do {
            try await Adapty.activate(with: .init(withAPIKey: key))
            await refresh()
        } catch {
            lastError = String(describing: error)
        }
    }

    /// Fetching the placement is what makes the Duo segment work. Adapty decides
    /// which flow to return from the device it sees, so the app asks for one
    /// placement and gets whichever paywall the dashboard says this device should
    /// see. No device check in our code at all — that is the point.
    func refresh() async {
        do {
            let paywall = try await Adapty.getPaywall(placementId: Self.placement)
            self.paywall = paywall
            self.configuration = try await AdaptyUI.getPaywallConfiguration(forPaywall: paywall)

            let profile = try await Adapty.getProfile()
            self.isSubscriber = profile.accessLevels["premium"]?.isActive ?? false
        } catch {
            lastError = String(describing: error)
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Setting up the Duo paywall: dashboard work in Adapty, not code.
//
//  1. Build with the iOS 27.1 SDK.
//  2. Flow & Paywall Builder → build the default flow. Keep Safe area ON, or
//     text slides under the Duo's side-mounted status bar.
//  3. Duplicate it. In the device list pick iPhone Duo and preview BOTH screens
//     in BOTH orientations. Design the fold as the "learn more" gesture: shut
//     shows one price, opening reveals the full comparison. Publish.
//  4. Audience → new segment → Device attribute = iPhone Duo.
//  5. On placement "main", add an audience pairing that segment with the Duo
//     flow, and raise its priority ABOVE the default audience, or the default
//     wins and you will see the wrong paywall.
//
//  Then: same app, two devices, two different paywalls, chosen automatically.
// ─────────────────────────────────────────────────────────────────────────────
