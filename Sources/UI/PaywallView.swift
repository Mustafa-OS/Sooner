import SwiftUI

/// A native paywall that works today.
///
/// The plan is to serve this from Adapty's Flow & Paywall Builder instead, so it
/// can be changed and A/B tested without an App Store release. Keeping a native
/// one means the app still has a working purchase path if the network is down.
///
/// The Adapty-served version is targeted on the onboarding answers (specialty
/// and how far you will travel) and on device, so an iPhone Duo gets a layout
/// built for two screens rather than a stretched phone one.
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var annual = true

    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 12)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Every queue in England,\nnot just this one.")
                        .font(.figure(27, .bold))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("You are looking at one specialty in London. There are 7.1 million people on a waiting list.")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.5))
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 13) {
                    benefit("All 65 specialties, every provider in England")
                    benefit("Scan any referral letter, not just one")
                    benefit("Alerts when a shorter queue opens near you")
                    benefit("The full queue shape, not an average")
                }
                .padding(.vertical, 26)

                Spacer(minLength: 0)

                VStack(spacing: 9) {
                    plan(title: "Annual", price: "£24.99", note: "£2.08 a month", isAnnual: true)
                    plan(title: "Monthly", price: "£4.99", note: nil, isAnnual: false)
                }

                Button {
                    dismiss()           // Adapty.makePurchase(product) goes here
                } label: {
                    Text(annual ? "Start 7 days free" : "Subscribe")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.sooner, in: .capsule)
                }
                .buttonStyle(.plain)
                .padding(.top, 14)

                Text(annual ? "7 days free, then £24.99 a year. Cancel anytime."
                            : "£4.99 a month. Cancel anytime.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.35))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 9)

                Button("Not now") { dismiss() }
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)

                Spacer(minLength: 10)
            }
            .padding(.horizontal, 24)
        }
        .preferredColorScheme(.dark)
    }

    private func benefit(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color.sooner)
                .padding(.top, 2)
            Text(text)
                .font(.system(size: 13.5))
                .foregroundStyle(.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func plan(title: String, price: String, note: String?, isAnnual: Bool) -> some View {
        let active = annual == isAnnual
        return Button {
            withAnimation(.snappy(duration: 0.2)) { annual = isAnnual }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    if let note {
                        Text(note).font(.system(size: 11)).foregroundStyle(.white.opacity(0.45))
                    }
                }
                Spacer()
                Text(price).font(.figure(16, .bold)).monospacedDigit()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 17)
            .padding(.vertical, 14)
            .background(active ? Color.sooner.opacity(0.1) : Color.inkRaised, in: .rect(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .stroke(active ? Color.sooner : Color.inkLine, lineWidth: active ? 1.5 : 1)
            }
        }
        .buttonStyle(.plain)
    }
}
