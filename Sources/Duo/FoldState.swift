import CoreGraphics

/// Everything the app is allowed to know about the fold.
///
/// Deliberately tiny, and deliberately the *only* thing views read. Nothing outside
/// `FoldReader.swift` touches an operating-system hinge API, so if Apple's signatures
/// differ from what we expect there is exactly one file to fix.
///
/// On a device with no hinge — every iPhone except the Duo, plus every iPad — this
/// stays `.flat` with a zero division, and every view in the app lays out correctly
/// without a special case. One code path, four form factors.
struct FoldState: Equatable, Sendable {

    enum Shape: Equatable, Sendable {
        /// A normal phone or iPad, or a Duo opened right out. One continuous surface.
        case flat
        /// Shut. We are drawing on the small outer screen.
        case folded
        /// Partially open — the device is standing on its own. This is the interesting one.
        case propped
    }

    var shape: Shape = .flat

    /// The hinge's rectangle in window coordinates while partially open.
    /// `.zero` whenever the device is flat or has no hinge.
    var division: CGRect = .zero

    /// True when the device is holding itself up on a surface.
    /// The whole premise of the app: the first iPhone that is its own tripod.
    var isSelfStanding: Bool { shape == .propped }

    /// Apple ships no posture enum on purpose, so infer it from the division's shape.
    /// A taller-than-wide gap means the halves sit side by side; wider-than-tall
    /// means one is above the other.
    enum Posture: Equatable, Sendable {
        case none
        /// Side by side, like a book.
        case book
        /// One half flat on the table, one upright. The camera-rig posture.
        case tabletop
    }

    var posture: Posture {
        guard shape == .propped, division != .zero else { return .none }
        return division.height > division.width ? .book : .tabletop
    }
}
