import HealthKit
import SwiftUI
import WatchKit

@main
struct GainerWatchApp: App {
  @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate

  var body: some Scene {
    WindowGroup {
      WatchRootView(
        link: WatchPhoneLink.shared, workout: WatchWorkoutManager.shared,
        recorder: WatchOutdoorRecorder.shared)
    }
  }
}

/// Workout-Sitzungen entstehen, wenn das iPhone die App mit einer Konfiguration startet, wenn
/// der Nutzer auf der Uhr eine Outdoor-Einheit startet (#845), oder nach einem Absturz als
/// Wiederaufnahme. Eine offene Aufzeichnung der Uhr übernimmt ihre Sitzung selbst.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
  func applicationDidFinishLaunching() {
    Task { @MainActor in
      WatchPhoneLink.shared.activate()
      WatchOutdoorRecorder.shared.restore()
    }
  }

  func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
    Task { @MainActor in
      WatchPhoneLink.shared.activate()
      WatchWorkoutManager.shared.start(workoutConfiguration)
    }
  }

  func handleActiveWorkoutRecovery() {
    Task { @MainActor in
      WatchPhoneLink.shared.activate()
      // Gehört die Sitzung einer Aufzeichnung der Uhr, übernimmt `restore` sie.
      guard !WatchOutdoorRecorder.shared.hasOpenRecording else { return }
      WatchWorkoutManager.shared.recover()
    }
  }
}
