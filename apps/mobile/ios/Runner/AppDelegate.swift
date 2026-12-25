import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // UNUserNotificationCenter hält seinen Delegate nur schwach.
  private var timerNotificationDelegate: TimerNotificationDelegate?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let center = UNUserNotificationCenter.current()
    let delegate = TimerNotificationDelegate(previousDelegate: center.delegate)
    timerNotificationDelegate = delegate
    center.delegate = delegate
    NativeWatchConnectivity.shared.observeMirroredWorkouts()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    MobilePlatformApiSetup.setUp(
      binaryMessenger: engineBridge.applicationRegistrar.messenger(),
      api: GainerMobilePlatform()
    )
    HealthActivityApiSetup.setUp(
      binaryMessenger: engineBridge.applicationRegistrar.messenger(),
      api: NativeHealthActivity()
    )
    NativeRouteDispatcher.shared.attach(
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    NativeWatchConnectivity.shared.attach(
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    GainerLiveSetActions.attach(binaryMessenger: engineBridge.applicationRegistrar.messenger())
    // Karte der Outdoor-Einheiten (#823) als Plattformansicht.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "GainerTrackMap") {
      registrar.register(
        GainerTrackMapFactory(messenger: registrar.messenger()),
        withId: GainerTrackMapFactory.viewType
      )
    }
  }
}
