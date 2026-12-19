import Foundation

/// Ein Ort von Core Location, reduziert auf das, was der Filter braucht. Tests bauen ihn ohne
/// `CLLocationManager`. iPhone und Uhr (#845) filtern damit gleich.
struct GpsFix: Equatable {
  let latitude: Double
  let longitude: Double
  /// Meter; negativ heißt ungültig.
  let horizontalAccuracy: Double
  /// Meter über dem Meeresspiegel.
  let altitude: Double
  /// Meter; negativ heißt ungültig.
  let verticalAccuracy: Double
  /// m/s; negativ heißt ungültig.
  let speed: Double
  let timestamp: Date
}

/// Ein gespeicherter Punkt: Millisekunden ab Start der Einheit (Wanduhr), Grad · 10⁶ und Höhe in
/// Dezimetern (nil ohne ausreichend genaue Höhe).
struct GpsTrackPoint: Equatable {
  let offsetMs: Int64
  let latitudeE6: Int64
  let longitudeE6: Int64
  let altitudeDm: Int64?
}

/// Filter je Ort (#823, Design 2). Rein, ohne Core Location.
enum GpsTrackFilter {
  /// Sportarten mit Strecke (Wire-Namen).
  static let gpsActivityTypes: Set<String> = ["Running", "Walking", "Hiking", "OutdoorCycling"]
  static let maxHorizontalAccuracyMeters = 25.0
  static let maxVerticalAccuracyMeters = 15.0
  /// Wie die Distanz in Dart und auf dem Server (Haversine).
  static let earthRadiusMeters = 6_371_008.8

  /// „Rad“ im Sinne der Grenzwerte ist nur Rad draußen; alles andere gilt als zu Fuß.
  static func isCycling(_ activityType: String) -> Bool {
    activityType == "OutdoorCycling"
  }

  static func minimumDistanceMeters(cycling: Bool) -> Double {
    cycling ? 10 : 5
  }

  static func maximumSpeedMetersPerSecond(cycling: Bool) -> Double {
    cycling ? 25 : 12
  }

  static func milliseconds(_ date: Date) -> Int64 {
    Int64((date.timeIntervalSince1970 * 1000).rounded())
  }

  static func distanceMeters(
    latitude1: Double, longitude1: Double, latitude2: Double, longitude2: Double
  ) -> Double {
    let radians = Double.pi / 180
    let phi1 = latitude1 * radians
    let phi2 = latitude2 * radians
    let deltaPhi = (latitude2 - latitude1) * radians
    let deltaLambda = (longitude2 - longitude1) * radians
    let a = sin(deltaPhi / 2) * sin(deltaPhi / 2)
      + cos(phi1) * cos(phi2) * sin(deltaLambda / 2) * sin(deltaLambda / 2)
    return 2 * earthRadiusMeters * asin(min(1, sqrt(a)))
  }

  /// Der Punkt zum Ort oder nil, wenn der Filter ihn verwirft: Genauigkeit unter 0 oder über
  /// 25 m; Zeit vor dem Start, vor `notBeforeMs` (in der Pause) oder nicht nach dem letzten
  /// Punkt; näher als der Mindestabstand (5 m zu Fuß, 10 m Rad) oder schneller als 12 bzw.
  /// 25 m/s zum letzten Punkt (Sprung). Der erste Punkt nach einer Pause (`startsSegment`) kommt
  /// ohne Abstands- und Sprungprüfung (neues Segment). Höhe nur bei vertikaler Genauigkeit
  /// 0–15 m.
  static func point(
    for fix: GpsFix,
    startedAtMs: Int64,
    notBeforeMs: Int64,
    last: GpsTrackPoint?,
    cycling: Bool,
    startsSegment: Bool
  ) -> GpsTrackPoint? {
    guard fix.horizontalAccuracy >= 0, fix.horizontalAccuracy <= maxHorizontalAccuracyMeters,
      fix.latitude.isFinite, fix.longitude.isFinite,
      fix.latitude >= -90, fix.latitude <= 90, fix.longitude >= -180, fix.longitude <= 180
    else { return nil }
    let atMs = milliseconds(fix.timestamp)
    let offsetMs = atMs - startedAtMs
    guard offsetMs >= 0, atMs >= notBeforeMs else { return nil }
    if let last {
      guard offsetMs > last.offsetMs else { return nil }
      let distance = distanceMeters(
        latitude1: Double(last.latitudeE6) / 1_000_000,
        longitude1: Double(last.longitudeE6) / 1_000_000,
        latitude2: fix.latitude,
        longitude2: fix.longitude
      )
      // Nach einer Pause beginnt ein neues Segment: kein Abstand und keine Geschwindigkeit
      // gegen den Punkt vor der Pause (Bus oder Zug in der Pause ist kein Sprung).
      if !startsSegment {
        guard distance >= minimumDistanceMeters(cycling: cycling) else { return nil }
        let seconds = Double(offsetMs - last.offsetMs) / 1000
        guard distance / seconds <= maximumSpeedMetersPerSecond(cycling: cycling) else { return nil }
      }
    }
    let altitudeDm: Int64?
    if fix.verticalAccuracy >= 0, fix.verticalAccuracy <= maxVerticalAccuracyMeters,
      fix.altitude.isFinite, (-500.0...9_000.0).contains(fix.altitude)
    {
      altitudeDm = Int64((fix.altitude * 10).rounded())
    } else {
      altitudeDm = nil
    }
    return GpsTrackPoint(
      offsetMs: offsetMs,
      latitudeE6: Int64((fix.latitude * 1_000_000).rounded()),
      longitudeE6: Int64((fix.longitude * 1_000_000).rounded()),
      altitudeDm: altitudeDm
    )
  }
}
