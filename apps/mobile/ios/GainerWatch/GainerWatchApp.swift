import HealthKit
import SwiftUI
import WatchKit

@main
struct GainerWatchApp: App {
  @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate

  var body: some Scene {
    WindowGroup {
      WatchRootView(link: WatchPhoneLink.shared, workout: WatchWorkoutManager.shared)
    }
  }
}

/// Die Uhr startet nie selbst eine Einheit: Workout-Sitzungen entstehen nur, wenn das
/// iPhone die App mit einer Konfiguration startet, oder nach einem Absturz als Wiederaufnahme.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
  func applicationDidFinishLaunching() {
    Task { @MainActor in WatchPhoneLink.shared.activate() }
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
      WatchWorkoutManager.shared.recover()
    }
  }
}
