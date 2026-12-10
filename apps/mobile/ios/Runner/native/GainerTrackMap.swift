import Flutter
import MapKit
import UIKit

/// Creation-Params der Plattformansicht `gainer/track-map` (#823) und reine Hilfen für die
/// Darstellung; ohne MapKit-Objekte testbar.
///
/// Params: `{mode: 'live'|'detail', latitudesE6, longitudesE6, segmentStarts (absolute
/// Indizes), colors (ARGB je Punkt, nur detail), markers: [{latitudeE6, longitudeE6, label}],
/// interactive}`.
struct GainerTrackMapConfig: Equatable {
  enum Mode: String {
    case live
    case detail
  }

  struct Marker: Equatable {
    let latitudeE6: Int
    let longitudeE6: Int
    let label: String
  }

  var mode: Mode = .live
  var latitudesE6: [Int] = []
  var longitudesE6: [Int] = []
  var segmentStarts: [Int] = []
  var colors: [Int]?
  var markers: [Marker] = []
  var interactive = true

  /// Unlesbare oder ungültige Punkte ergeben eine leere Strecke, nicht passende Farben keine
  /// Farben.
  static func parse(_ arguments: Any?) -> GainerTrackMapConfig {
    var config = GainerTrackMapConfig()
    guard let values = arguments as? [String: Any] else { return config }
    config.mode = (values["mode"] as? String).flatMap { Mode(rawValue: $0) } ?? .live
    config.interactive = (values["interactive"] as? Bool) ?? true
    if let latitudes = intList(values["latitudesE6"]),
      let longitudes = intList(values["longitudesE6"]),
      areValidCoordinates(latitudes: latitudes, longitudes: longitudes)
    {
      config.latitudesE6 = latitudes
      config.longitudesE6 = longitudes
      config.segmentStarts = intList(values["segmentStarts"]) ?? []
      if config.mode == .detail, let colors = intList(values["colors"]), colors.count == latitudes.count {
        config.colors = colors
      }
    }
    let markers = (values["markers"] as? [[String: Any]]) ?? []
    config.markers = markers.compactMap { marker -> Marker? in
      guard let latitude = (marker["latitudeE6"] as? NSNumber)?.intValue,
        let longitude = (marker["longitudeE6"] as? NSNumber)?.intValue,
        let label = marker["label"] as? String,
        areValidCoordinates(latitudes: [latitude], longitudes: [longitude])
      else { return nil }
      return Marker(latitudeE6: latitude, longitudeE6: longitude, label: label)
    }
    return config
  }

  /// Ganzzahlen aus einer Dart-Liste (`List<int>`) oder typisierten Liste (`Int32List`,
  /// `Int64List`).
  static func intList(_ value: Any?) -> [Int]? {
    if let numbers = value as? [NSNumber] {
      return numbers.map { $0.intValue }
    }
    guard let typed = value as? FlutterStandardTypedData else { return nil }
    switch typed.type {
    case .int32:
      return typed.data.withUnsafeBytes { Array($0.bindMemory(to: Int32.self)) }.map { Int($0) }
    case .int64:
      return typed.data.withUnsafeBytes { Array($0.bindMemory(to: Int64.self)) }.map { Int($0) }
    default:
      return nil
    }
  }

  static func areValidCoordinates(latitudes: [Int], longitudes: [Int]) -> Bool {
    latitudes.count == longitudes.count
      && latitudes.allSatisfy { (-90_000_000...90_000_000).contains($0) }
      && longitudes.allSatisfy { (-180_000_000...180_000_000).contains($0) }
  }

  /// Index-Bereiche der Segmente; 0 beginnt immer eines, Anfänge außerhalb entfallen.
  static func segmentRanges(count: Int, starts: [Int]) -> [Range<Int>] {
    guard count > 0 else { return [] }
    let bounds = Set(starts.filter { $0 > 0 && $0 < count } + [0]).sorted()
    return bounds.indices.map { index in
      bounds[index]..<(index + 1 < bounds.count ? bounds[index + 1] : count)
    }
  }

  /// Farbstopps eines Segments für `MKGradientPolylineRenderer`: Anteil der Länge je Punkt.
  /// Läufe gleicher Farbe behalten nur Anfang und Ende. Nil ohne Länge oder ohne passende Farben.
  static func gradientStops(
    latitudesE6: [Int], longitudesE6: [Int], colors: [Int]
  ) -> (colors: [Int], locations: [Double])? {
    let count = latitudesE6.count
    guard count > 1, longitudesE6.count == count, colors.count == count else { return nil }
    var cumulative: [Double] = [0]
    cumulative.reserveCapacity(count)
    for index in 1..<count {
      let step = GpsTrackFilter.distanceMeters(
        latitude1: Double(latitudesE6[index - 1]) / 1_000_000,
        longitude1: Double(longitudesE6[index - 1]) / 1_000_000,
        latitude2: Double(latitudesE6[index]) / 1_000_000,
        longitude2: Double(longitudesE6[index]) / 1_000_000
      )
      cumulative.append(cumulative[index - 1] + step)
    }
    guard let total = cumulative.last, total > 0 else { return nil }
    var stopColors: [Int] = []
    var locations: [Double] = []
    for index in 0..<count {
      let isEdge = index == 0 || index == count - 1
      if isEdge || colors[index] != colors[index - 1] || colors[index] != colors[index + 1] {
        stopColors.append(colors[index])
        locations.append(cumulative[index] / total)
      }
    }
    return (stopColors, locations)
  }

  static func color(argb: Int) -> UIColor {
    UIColor(
      red: CGFloat((argb >> 16) & 0xFF) / 255,
      green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255
    )
  }

  static func coordinate(latitudeE6: Int, longitudeE6: Int) -> CLLocationCoordinate2D {
    CLLocationCoordinate2D(latitude: Double(latitudeE6) / 1_000_000, longitude: Double(longitudeE6) / 1_000_000)
  }
}

/// Registriert die Karte als `gainer/track-map`.
final class GainerTrackMapFactory: NSObject, FlutterPlatformViewFactory {
  static let viewType = "gainer/track-map"

  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  /// Flutter legt Plattformansichten auf dem Main Thread an.
  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let messenger = self.messenger
    let view: GainerTrackMapView = MainActor.assumeIsolated {
      GainerTrackMapView(frame: frame, viewId: viewId, arguments: args, messenger: messenger)
    }
    return view
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

/// Hülle um die Karte: meldet Größenänderungen, damit die Detailkarte die Strecke einpasst,
/// sobald Flutter die Ansicht ausgelegt hat.
private final class TrackMapContainer: UIView {
  var onLayout: (@MainActor () -> Void)?

  override func layoutSubviews() {
    super.layoutSubviews()
    onLayout?()
  }
}

/// `MKMapView` für eine Strecke. Live: Linie je Segment, aktuelle Position, folgt ihr, bis der
/// Nutzer die Karte verschiebt (`userMoved`), `recenter` folgt wieder. Detail: Linie je Segment
/// mit Farbverlauf, Marken, Ausschnitt passend zur Strecke.
///
/// Kanal `gainer/track-map/<viewId>`: Dart → nativ `append` ({latitudesE6, longitudesE6,
/// segmentStarts}) und `recenter`; nativ → Dart `loadFailed`, `loadFinished`, `userMoved`.
@MainActor
final class GainerTrackMapView: NSObject, FlutterPlatformView, MKMapViewDelegate {
  private static let liveColor = UIColor.systemBlue
  private static let markerReuseIdentifier = "gainer.track-map.marker"
  /// Kleinster Ausschnitt um die Strecke in Metern, etwa bei einem einzelnen Punkt.
  private static let minimumFitMeters = 400.0

  private let container = TrackMapContainer()
  private let mapView = MKMapView()
  private let channel: FlutterMethodChannel
  private let mode: GainerTrackMapConfig.Mode
  private var segments: [[CLLocationCoordinate2D]] = []
  private var polylines: [MKPolyline] = []
  private var pointCount = 0
  private var gradients: [ObjectIdentifier: (colors: [UIColor], locations: [CGFloat])] = [:]
  private var flatColors: [ObjectIdentifier: UIColor] = [:]
  private var following = false
  private var lastLayoutSize = CGSize.zero
  private var lastLoadEvent: String?

  init(frame: CGRect, viewId: Int64, arguments: Any?, messenger: FlutterBinaryMessenger) {
    let config = GainerTrackMapConfig.parse(arguments)
    mode = config.mode
    channel = FlutterMethodChannel(name: "gainer/track-map/\(viewId)", binaryMessenger: messenger)
    super.init()

    container.frame = frame
    mapView.frame = container.bounds
    mapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    mapView.delegate = self
    container.addSubview(mapView)

    // Ohne Gesten öffnet Flutter beim Antippen das Vollbild.
    container.isUserInteractionEnabled = config.interactive
    mapView.isScrollEnabled = config.interactive
    mapView.isZoomEnabled = config.interactive
    mapView.isRotateEnabled = config.interactive
    mapView.isPitchEnabled = config.interactive

    addTrack(config)
    addMarkers(config.markers)
    if mode == .live {
      mapView.showsUserLocation = true
      follow(animated: false)
    }

    container.onLayout = { [weak self] in
      self?.containerDidLayout()
    }
    // Nach dem Verwerfen der Ansicht antwortet der Kanal nur noch „nicht implementiert“.
    channel.setMethodCallHandler { [weak self] call, result in
      MainActor.assumeIsolated {
        guard let self else {
          result(FlutterMethodNotImplemented)
          return
        }
        self.handle(call, result: result)
      }
    }
  }

  func view() -> UIView {
    container
  }

  // MARK: - Kanal

  private func handle(_ call: FlutterMethodCall, result: FlutterResult) {
    switch call.method {
    case "append":
      let arguments = call.arguments as? [String: Any]
      guard let latitudes = GainerTrackMapConfig.intList(arguments?["latitudesE6"]),
        let longitudes = GainerTrackMapConfig.intList(arguments?["longitudesE6"]),
        GainerTrackMapConfig.areValidCoordinates(latitudes: latitudes, longitudes: longitudes)
      else {
        result(FlutterError(code: "invalid_arguments", message: "The track points are invalid.", details: nil))
        return
      }
      append(
        latitudesE6: latitudes,
        longitudesE6: longitudes,
        segmentStarts: GainerTrackMapConfig.intList(arguments?["segmentStarts"]) ?? []
      )
      result(nil)
    case "recenter":
      recenter()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Strecke

  private func addTrack(_ config: GainerTrackMapConfig) {
    let coordinates = zip(config.latitudesE6, config.longitudesE6).map { latitude, longitude in
      GainerTrackMapConfig.coordinate(latitudeE6: latitude, longitudeE6: longitude)
    }
    pointCount = coordinates.count
    for range in GainerTrackMapConfig.segmentRanges(count: coordinates.count, starts: config.segmentStarts) {
      let segment = Array(coordinates[range])
      let polyline = MKPolyline(coordinates: segment, count: segment.count)
      if let colors = config.colors {
        let segmentColors = Array(colors[range])
        if let stops = GainerTrackMapConfig.gradientStops(
          latitudesE6: Array(config.latitudesE6[range]),
          longitudesE6: Array(config.longitudesE6[range]),
          colors: segmentColors
        ) {
          gradients[ObjectIdentifier(polyline)] = (
            stops.colors.map { GainerTrackMapConfig.color(argb: $0) },
            stops.locations.map { CGFloat($0) }
          )
        } else if let first = segmentColors.first {
          flatColors[ObjectIdentifier(polyline)] = GainerTrackMapConfig.color(argb: first)
        }
      }
      segments.append(segment)
      polylines.append(polyline)
    }
    mapView.addOverlays(polylines)
  }

  /// Neue Punkte der Live-Karte; `segmentStarts` sind absolute Indizes neuer Segmentanfänge.
  /// Nur die geänderten Segmente bekommen eine neue Linie.
  private func append(latitudesE6: [Int], longitudesE6: [Int], segmentStarts: [Int]) {
    guard !latitudesE6.isEmpty else { return }
    let starts = Set(segmentStarts)
    var changed = Set<Int>()
    for offset in latitudesE6.indices {
      let index = pointCount + offset
      let coordinate = GainerTrackMapConfig.coordinate(
        latitudeE6: latitudesE6[offset], longitudeE6: longitudesE6[offset])
      if segments.isEmpty || starts.contains(index) {
        segments.append([coordinate])
      } else {
        segments[segments.count - 1].append(coordinate)
      }
      changed.insert(segments.count - 1)
    }
    pointCount += latitudesE6.count
    for segmentIndex in changed.sorted() {
      let segment = segments[segmentIndex]
      let polyline = MKPolyline(coordinates: segment, count: segment.count)
      if segmentIndex < polylines.count {
        mapView.removeOverlay(polylines[segmentIndex])
        polylines[segmentIndex] = polyline
      } else {
        polylines.append(polyline)
      }
      mapView.addOverlay(polyline)
    }
  }

  private func addMarkers(_ markers: [GainerTrackMapConfig.Marker]) {
    let annotations = markers.map { marker -> MKPointAnnotation in
      let annotation = MKPointAnnotation()
      annotation.coordinate = GainerTrackMapConfig.coordinate(
        latitudeE6: marker.latitudeE6, longitudeE6: marker.longitudeE6)
      annotation.title = marker.label
      return annotation
    }
    mapView.addAnnotations(annotations)
  }

  // MARK: - Ausschnitt

  private func follow(animated: Bool) {
    following = true
    mapView.setUserTrackingMode(.follow, animated: animated)
  }

  private func recenter() {
    switch mode {
    case .live:
      follow(animated: true)
    case .detail:
      fitTrack(animated: true)
    }
  }

  private func containerDidLayout() {
    let size = container.bounds.size
    guard size.width > 0, size.height > 0, size != lastLayoutSize else { return }
    lastLayoutSize = size
    // Live folgt der Position; ein gesetzter Ausschnitt beendete das Folgen.
    if mode == .detail { fitTrack(animated: false) }
  }

  private func fitTrack(animated: Bool) {
    guard let first = polylines.first else { return }
    var rect = first.boundingMapRect
    for polyline in polylines.dropFirst() {
      rect = rect.union(polyline.boundingMapRect)
    }
    let minimumSide = Self.minimumFitMeters * MKMapPointsPerMeterAtLatitude(first.coordinate.latitude)
    let growX = max(0, (minimumSide - rect.size.width) / 2)
    let growY = max(0, (minimumSide - rect.size.height) / 2)
    rect = rect.insetBy(dx: -growX, dy: -growY)
    mapView.setVisibleMapRect(
      rect, edgePadding: UIEdgeInsets(top: 32, left: 32, bottom: 32, right: 32), animated: animated)
  }

  // MARK: - MKMapViewDelegate

  func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
    guard let polyline = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
    let renderer: MKPolylineRenderer
    if let stops = gradients[ObjectIdentifier(polyline)] {
      let gradient = MKGradientPolylineRenderer(polyline: polyline)
      gradient.setColors(stops.colors, locations: stops.locations)
      renderer = gradient
    } else {
      renderer = MKPolylineRenderer(polyline: polyline)
      renderer.strokeColor = flatColors[ObjectIdentifier(polyline)] ?? Self.liveColor
    }
    renderer.lineWidth = mode == .detail ? 5 : 4
    renderer.lineCap = .round
    renderer.lineJoin = .round
    return renderer
  }

  func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
    guard !(annotation is MKUserLocation) else { return nil }
    let view =
      (mapView.dequeueReusableAnnotationView(withIdentifier: Self.markerReuseIdentifier) as? MKMarkerAnnotationView)
      ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: Self.markerReuseIdentifier)
    view.annotation = annotation
    let label = annotation.title ?? nil
    // Kurze Marken („1“, „12“) im Marker, längere („Start“, „Ziel“) darunter.
    let isShort = (label?.count ?? 0) <= 3
    view.glyphText = isShort ? label : nil
    view.titleVisibility = isShort ? .hidden : .visible
    view.displayPriority = .required
    view.canShowCallout = false
    return view
  }

  func mapView(_ mapView: MKMapView, didChange mode: MKUserTrackingMode, animated: Bool) {
    // Ohne bekannte Position setzt MapKit das Folgen selbst zurück; das ist kein Verschieben.
    guard self.mode == .live, mode == MKUserTrackingMode.none, following,
      mapView.userLocation.location != nil
    else { return }
    following = false
    channel.invokeMethod("userMoved", arguments: nil)
  }

  func mapViewDidFinishLoadingMap(_ mapView: MKMapView) {
    sendLoadState("loadFinished")
  }

  func mapViewDidFailLoadingMap(_ mapView: MKMapView, withError error: Error) {
    sendLoadState("loadFailed")
  }

  /// MapKit meldet das Laden bei jedem Nachladen; Dart bekommt nur Wechsel.
  private func sendLoadState(_ method: String) {
    guard method != lastLoadEvent else { return }
    lastLoadEvent = method
    channel.invokeMethod(method, arguments: nil)
  }
}
