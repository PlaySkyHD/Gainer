import HealthKit

/// Alle Apple-Health-Typen, nach denen Gainer fragt: eine Quelle für den Dialog und jede
/// Statusprüfung, damit beide nie auseinanderlaufen. Runner und Watch-App kompilieren diese Datei.
///
/// Die iPhone-App fragt `phoneShare`/`phoneRead` in einer einzigen Anfrage an, die Watch-App
/// `watchShare`/`watchRead` auf der Uhr (watchOS fragt dort selbst). Ein neuer Typ kommt nur hier
/// hinzu; iOS fragt danach in der nächsten Anfrage nur nach dem Neuen.
enum GainerHealthTypes {
  // MARK: Teilmengen der iPhone-Funktionen

  /// Check-in und Körpermaße: Gewicht, Körperfett, fettfreie Masse, Taille (#1217), Schritte und
  /// Schlaf lesen.
  static var checkInRead: Set<HKObjectType> {
    [
      HKQuantityType(.bodyMass),
      HKQuantityType(.bodyFatPercentage),
      HKQuantityType(.leanBodyMass),
      HKQuantityType(.waistCircumference),
      HKQuantityType(.stepCount),
      HKCategoryType(.sleepAnalysis),
    ]
  }

  /// Check-in und Körpermaße: Gewicht, Körperfett, fettfreie Masse, Taille und Schlaf schreiben.
  static var checkInShare: Set<HKSampleType> {
    [
      HKQuantityType(.bodyMass),
      HKQuantityType(.bodyFatPercentage),
      HKQuantityType(.leanBodyMass),
      HKQuantityType(.waistCircumference),
      HKCategoryType(.sleepAnalysis),
    ]
  }

  /// Aktivitätsimport: Workouts, Schritte, aktive Energie, Puls und Distanz (Gehen/Laufen, Rad).
  /// Distanztypen für Rudern und Skilanglauf gibt es erst ab iOS 18; das Deployment-Ziel ist
  /// iOS 17, die Distanz kommt dann aus dem Workout.
  static var activityImportRead: Set<HKObjectType> {
    [
      HKObjectType.workoutType(),
      HKQuantityType(.stepCount),
      HKQuantityType(.activeEnergyBurned),
      HKQuantityType(.heartRate),
      HKQuantityType(.distanceWalkingRunning),
      HKQuantityType(.distanceCycling),
    ]
  }

  /// Erholungswerte (#1187): Ruhepuls lesen. Schlaf und HRV stehen schon in `checkInRead` und
  /// `heartRateVariability`; Gainer schreibt keinen Ruhepuls.
  static var restingHeartRate: HKQuantityType { HKQuantityType(.restingHeartRate) }

  /// HRV (SDNN) der Apple Watch für Erholungswerte und Ruhemessung; Gainer schreibt keine HRV.
  static var heartRateVariability: HKQuantityType { HKQuantityType(.heartRateVariabilitySDNN) }

  /// Strecke einer Outdoor-Einheit (#823), nur schreiben für den Export. Gainers eigene Route einer
  /// ersetzten Version findet HealthKit ohne Leserecht; ein Leserecht holt Gainer nicht ein (siehe
  /// `phoneRead`). Bewusst nicht in `cardioShare`: Ohne Route-Freigabe sichert der Export ohne
  /// Strecke, statt als nicht freigegeben zu gelten.
  static var workoutRoute: HKSeriesType { HKSeriesType.workoutRoute() }

  /// Krafttraining und Cardio sichern: Workout (alle Sportarten), Puls, Distanz (Rad,
  /// Gehen/Laufen) und aktive Energie schreiben. Auch der Status-Check des Cardio-Exports liest
  /// diese Menge, damit er genau das prüft, was der Export braucht.
  static var cardioShare: Set<HKSampleType> {
    [
      HKObjectType.workoutType(),
      HKQuantityType(.heartRate),
      HKQuantityType(.distanceCycling),
      HKQuantityType(.distanceWalkingRunning),
      HKQuantityType(.activeEnergyBurned),
    ]
  }

  // MARK: Gesamtmengen

  /// Alles, was die iPhone-App liest.
  static var phoneRead: Set<HKObjectType> {
    var types = checkInRead.union(activityImportRead)
    types.insert(heartRateVariability)
    types.insert(restingHeartRate)
    // Routen nur schreiben (#823): Eigene Routen findet HealthKit auch ohne Leserecht,
    // fremde liest Gainer nicht.
    return types
  }

  /// Alles, was die iPhone-App schreibt.
  static var phoneShare: Set<HKSampleType> {
    var types = checkInShare.union(cardioShare)
    types.insert(workoutRoute)
    return types
  }

  /// Was die Watch-App liest: Live-Puls, aktive Energie und Distanz (Gehen/Laufen, Rad) ihrer
  /// Workout-Sitzung (#831). Ohne Lesefreigabe liefert die Sitzung diese Summen nicht.
  static var watchRead: Set<HKObjectType> {
    [
      HKQuantityType(.heartRate),
      HKQuantityType(.activeEnergyBurned),
      HKQuantityType(.distanceWalkingRunning),
      HKQuantityType(.distanceCycling),
    ]
  }

  /// Was die Watch-App schreibt: das Workout ihrer Sitzung, das sie am Ende verwirft.
  static var watchShare: Set<HKSampleType> {
    [HKObjectType.workoutType()]
  }
}
