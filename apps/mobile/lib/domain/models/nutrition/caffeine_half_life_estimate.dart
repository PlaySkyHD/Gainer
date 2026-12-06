import 'caffeine_settings.dart';

/// Grobe Schätzung der Koffein-Halbwertszeit aus zwei Ja/Nein-Fragen
/// (`caffeine-half-life-estimate-v1`). Keine peer-reviewte Arbeit ab 2020
/// nennt Zahlenfaktoren; Grzegorzewski et al. 2022 (Front Pharmacol
/// 12:752826) bestätigt nur die Richtung beider Effekte. Die Faktoren
/// stammen deshalb aus den Primärstudien in [caffeineHalfLifeSources].
/// Alle Kovariaten zusammen erklären nur etwa 37 % der Unterschiede
/// (Tantcheva-Poór 1999); den größten Anteil hat die Genetik (CYP1A2).
abstract final class CaffeineHalfLifeEstimate {
  /// Rauchen beschleunigt den Abbau: Parsons & Neims 1978 (t½ 3,5 vs. 6,0 h),
  /// Tantcheva-Poór 1999 (11–20 Zigaretten am Tag ≈ 0,60); Spanne 0,58–0,75.
  static const smokingFactor = 0.65;

  /// Die Pille verlangsamt den Abbau: Abernethy & Todd 1985 (t½ 7,88 vs.
  /// 5,37 h), Tantcheva-Poór 1999 (≈ 1,39); Spanne 1,4–2,2.
  static const oralContraceptiveFactor = 1.5;

  /// Beide Faktoren werden multipliziert (0,975). Für Koffein nicht direkt
  /// belegt, nur analog zu Theophyllin (Gardner 1983: beide Effekte
  /// unabhängig, heben sich nahezu auf). Schwächster Teil der Schätzung.
  static double estimate({
    required bool smokes,
    required bool oralContraceptive,
  }) {
    final raw =
        CaffeineDefaults.halfLifeHours *
        (smokes ? smokingFactor : 1) *
        (oralContraceptive ? oralContraceptiveFactor : 1);
    return roundAndClamp(raw);
  }

  /// Auf 0,5 h gerundet und auf 1,5–10 h begrenzt. `round()` rundet ,5 von
  /// null weg: x,25 → x,5 und x,75 → x+1.
  static double roundAndClamp(double hours) {
    const step = CaffeineLimits.halfLifeStepHours;
    final rounded = (hours / step).round() * step;
    return rounded.clamp(
      CaffeineLimits.minHalfLifeHours,
      CaffeineLimits.maxHalfLifeHours,
    );
  }
}

/// Quellen der Faktoren für die Anzeige im Assistenten (Autor, Jahr,
/// Zeitschrift).
const caffeineHalfLifeSources = [
  'Parsons & Neims 1978, Clin Pharmacol Ther',
  'May et al. 1982, Clin Pharmacol Ther',
  'Joeres et al. 1988, Hepatology',
  'Brown et al. 1988, Clin Pharmacol Ther',
  'Benowitz et al. 2003, Clin Pharmacol Ther',
  'Tantcheva-Poór et al. 1999, Pharmacogenetics',
  'Abernethy & Todd 1985, Eur J Clin Pharmacol',
  'Patwardhan et al. 1980, J Lab Clin Med',
  'Balogh et al. 1995, Eur J Clin Pharmacol',
  'Gardner et al. 1983, Br J Clin Pharmacol (Theophyllin)',
  'Grzegorzewski et al. 2022, Front Pharmacol',
  'Antonio et al. 2024, J Int Soc Sports Nutr',
];
