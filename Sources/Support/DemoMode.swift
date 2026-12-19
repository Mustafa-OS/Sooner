import Foundation

/// Demo mode replays a recorded session instead of using the camera and
/// microphone, so the app can be shown without permission dialogs or an empty
/// state.
///
/// Turn it on with a launch argument in the Xcode scheme (`-demo 1`) or with the
/// hidden toggle: five taps on the title.
enum DemoMode {
    static let isOn: Bool = {
        if UserDefaults.standard.bool(forKey: "demo") { return true }
        return ProcessInfo.processInfo.arguments.contains("-demo")
    }()

    static func enable()  { UserDefaults.standard.set(true,  forKey: "demo") }
    static func disable() { UserDefaults.standard.set(false, forKey: "demo") }
}
