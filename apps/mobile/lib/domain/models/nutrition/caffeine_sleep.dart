import '../german_number_format.dart';

/// Satz unter der Koffeinkurve: Restmenge zur Schlafenszeit gegen die
/// Toleranz. [exceeds] ist true, wenn die gerundete Restmenge über der
/// Toleranz liegt (Gleichstand zählt nicht); dann trägt der Satz ein Symbol.
typedef CaffeineBedtimeSentence = ({String text, bool exceeds});

/// Genau ein Satz je nach gerundeter Restmenge [milligrams] zur Schlafenszeit
/// und [toleranceMilligrams]. Für vergangene Tage ([past]) „rechnerisch“ in
/// der Vergangenheit, sonst „voraussichtlich“. Bewusst ohne persönliche
/// Minutenangaben: Die Studien liefern nur Durchschnittswerte.
CaffeineBedtimeSentence caffeineBedtimeSentence({
  required int milligrams,
  required int toleranceMilligrams,
  required bool past,
}) {
  final amount = '${formatGermanNumber(milligrams)} mg';
  final tolerance = '${formatGermanNumber(toleranceMilligrams)} mg';
  final exceeds = milligrams > toleranceMilligrams;
  final text = switch ((exceeds, past)) {
    (true, false) =>
      'Zur Schlafenszeit sind voraussichtlich noch etwa $amount aktiv, über '
          'deiner Toleranz von $tolerance. Das kann Einschlafen und '
          'Tiefschlaf beeinträchtigen.',
    (true, true) =>
      'Zur Schlafenszeit waren rechnerisch noch etwa $amount aktiv, über '
          'deiner Toleranz von $tolerance. Das konnte Einschlafen und '
          'Tiefschlaf beeinträchtigen.',
    (false, false) =>
      'Zur Schlafenszeit voraussichtlich etwa $amount, unter deiner '
          'Toleranz von $tolerance.',
    (false, true) =>
      'Zur Schlafenszeit rechnerisch etwa $amount, unter deiner Toleranz '
          'von $tolerance.',
  };
  return (text: text, exceeds: exceeds);
}

/// Texte des Bereichs „Wie wirkt Koffein auf den Schlaf?“. Quelle: Gardiner
/// et al. 2023, „The effect of caffeine on subsequent sleep: A systematic
/// review and meta-analysis“, Sleep Medicine Reviews 69:101764,
/// doi:10.1016/j.smrv.2023.101764. Alle Werte sind Mittelwerte über die
/// Studien; eine Dosis-Wirkungs-Beziehung je mg liefert die Arbeit nicht.
abstract final class CaffeineSleepInfo {
  static const title = 'Wie wirkt Koffein auf den Schlaf?';

  static const intro = 'Im Mittel verändert Koffein den Schlaf so:';

  /// Gepoolte Effekte der Meta-Analyse.
  static const effects = [
    'Gesamtschlafzeit −45 min',
    'Schlafeffizienz −7 %',
    'Einschlaflatenz +9 min',
    'Wachzeit nach dem Einschlafen +12 min',
    'Leichter Schlaf (N1) +6,1 min',
    'Tiefschlaf (N3/N4) −11,4 min',
  ];

  /// Mindestabstände, ab denen die Studien keine kürzere Gesamtschlafzeit
  /// mehr sehen: Kaffee (107 mg) 8,8 h, Pre-Workout (217,5 mg) 13,2 h.
  static const spacing = [
    'Kaffee (107 mg): etwa 9 Stunden',
    'Pre-Workout (217,5 mg): etwa 13 Stunden',
  ];

  static const spacingIntro =
      'Abstand vor dem Schlafen, ab dem die Studien keine kürzere '
      'Schlafzeit mehr sahen:';

  static const averageNote =
      'Durchschnittswerte aus Studien, nicht deine persönliche Wirkung.';

  static const source =
      'Quelle: Gardiner et al. (2023), Sleep Medicine Reviews.';
}
