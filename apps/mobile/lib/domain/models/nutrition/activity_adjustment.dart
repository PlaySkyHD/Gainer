import '../training/training_schedule.dart';
import 'nutrition.dart';

/// Version der Regel; Server und Fixture `activity-adjustment.json` nennen
/// dieselbe.
const activityAdjustmentAlgorithm = 'activity-adjustment-v1';

/// Angerechneter Anteil der Abweichung in Prozent (Careau 2021, TEF).
const activityAdjustmentCreditPercent = 75;

/// Tage vor dem Bezugstag, aus denen das Mittel stammt (wie `tdee-observed-v1`).
const activityAdjustmentWindowDays = 28;

/// Mindestens so viele passende Tage braucht das Mittel.
const activityAdjustmentMinimumDays = 7;

/// Grenzen des Ausgleichs in kcal (Pontzer 2016 nach oben, Tragepausen nach
/// unten, Troiano 2008).
const activityAdjustmentMinimumKcal = -250;
const activityAdjustmentMaximumKcal = 1000;

/// Ergebnis der Regel für einen Tag.
enum ActivityAdjustmentStatus {
  /// Schalter der Version aus oder Feld fehlt.
  off,

  /// Für den Vortag gibt es keine aktive Energie.
  noData,

  /// Weniger als [activityAdjustmentMinimumDays] passende Tage im Verlauf.
  insufficientHistory,

  /// Ausgleich berechnet (auch 0).
  applied,
}

/// Bezugstag X (gestern von D aus) als `JJJJ-MM-TT`, seine wirksame
/// Tagesart (null, wenn die Version kein Ruhetag-Ziel hat und alle Tage eine
/// Gruppe bilden) und seine aktive Energie in kcal (null ohne Daten).
typedef ActivityAdjustmentReference = ({
  String date,
  NutritionDayKind? kind,
  int? activeEnergyKcal,
});

/// Verlauf: passende Tage, ihr ungerundetes Mittel und A(X) − Mittel, halb
/// von 0 weg auf ganze kcal gerundet. Mittel und Abweichung nur bei
/// `applied`, bei `insufficientHistory` nur die Anzahl.
typedef ActivityAdjustmentBaseline = ({
  int days,
  double? kcal,
  int? deviationKcal,
});

/// Aktivitätsausgleich eines Tages D nach `activity-adjustment-v1`: Der
/// fertige Vortag X = D − 1 wird mit dem Mittel der 28 Tage davor derselben
/// Tagesart verglichen; 75 % der Abweichung kommen zum Ziel von D.
class ActivityAdjustment {
  const ActivityAdjustment({
    required this.status,
    this.adjustmentKcal = 0,
    this.reference,
    this.baseline,
    this.limited = false,
  });

  static const off = ActivityAdjustment(status: ActivityAdjustmentStatus.off);

  final ActivityAdjustmentStatus status;

  /// Ausgleich in ganzen kcal; 0 außer bei [ActivityAdjustmentStatus.applied].
  final int adjustmentKcal;

  /// Bezugstag; null bei `off`.
  final ActivityAdjustmentReference? reference;

  /// Verlauf; bei `applied` und `insufficientHistory`.
  final ActivityAdjustmentBaseline? baseline;

  /// Bezugstag X, `JJJJ-MM-TT`; null bei `off`.
  String? get referenceDate => reference?.date;

  /// Wirksame Tagesart von X.
  NutritionDayKind? get referenceKind => reference?.kind;

  /// Aktive Energie von X in kcal; null ohne Daten.
  int? get activeEnergyKcal => reference?.activeEnergyKcal;

  /// Ungerundetes Mittel des Verlaufs; nur bei `applied`.
  double? get baselineKcal => baseline?.kcal;

  /// Passende Tage im Verlauf; bei `applied` und `insufficientHistory`.
  int? get baselineDays => baseline?.days;

  /// A(X) − Mittel in ganzen kcal; nur bei `applied`.
  int? get deviationKcal => baseline?.deviationKcal;

  /// Wurde auf −250 oder +1.000 kcal begrenzt?
  final bool limited;

  bool get isOff => status == ActivityAdjustmentStatus.off;
  bool get isApplied => status == ActivityAdjustmentStatus.applied;

  /// Begrenzt an der Untergrenze, meist eine Tragepause der Uhr.
  bool get limitedAtMinimum =>
      limited && adjustmentKcal == activityAdjustmentMinimumKcal;

  /// Gramm Kohlenhydrate, um die sich das Ziel ändert: `floor(ausgleich / 4)`
  /// (zu −∞), damit die Makro-kcal nie über dem Ziel liegen.
  int get carbohydrateGrams => _floorDiv(adjustmentKcal, 4);

  /// Ziel [base] mit Ausgleich: kcal plus Ausgleich, Kohlenhydrate plus
  /// [carbohydrateGrams], beides nie unter 0; Protein und Fett bleiben. Ohne
  /// Ausgleich bleibt [base] unverändert.
  NutritionDayTarget applyTo(NutritionDayTarget base) {
    if (adjustmentKcal == 0) return base;
    final kcal = base.kilocalories + adjustmentKcal;
    final carbs = base.carbohydrateGrams + carbohydrateGrams;
    return NutritionDayTarget(
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: kcal < 0 ? 0 : kcal,
      proteinGrams: base.proteinGrams,
      carbohydrateGrams: carbs < 0 ? 0 : carbs,
      fatGrams: base.fatGrams,
    );
  }
}

/// Rechnet den Ausgleich für [localDate] (D). [activeEnergyKcal] liefert die
/// aktive Energie eines Tages (null = keine Daten), [dayKind] die wirksame
/// Tagesart eines Tages (null bei einer Version ohne Ruhetag-Ziel). Beide
/// werden nur für D − 29 bis D − 1 gefragt; D selbst zählt nie.
ActivityAdjustment computeActivityAdjustment({
  required bool enabled,
  required String localDate,
  required int? Function(String localDate) activeEnergyKcal,
  required NutritionDayKind? Function(String localDate) dayKind,
}) {
  if (!enabled) return ActivityAdjustment.off;
  final reference = LocalDay.parse(localDate).addDays(-1);
  final referenceDate = reference.toIso();
  final kind = dayKind(referenceDate);
  final energy = activeEnergyKcal(referenceDate);
  if (energy == null) {
    return ActivityAdjustment(
      status: ActivityAdjustmentStatus.noData,
      reference: (date: referenceDate, kind: kind, activeEnergyKcal: null),
    );
  }
  var count = 0;
  var sum = 0;
  for (var offset = activityAdjustmentWindowDays; offset >= 1; offset--) {
    final date = reference.addDays(-offset).toIso();
    final value = activeEnergyKcal(date);
    if (value == null) continue;
    if (kind != null && dayKind(date) != kind) continue;
    count++;
    sum += value;
  }
  if (count < activityAdjustmentMinimumDays) {
    return ActivityAdjustment(
      status: ActivityAdjustmentStatus.insufficientHistory,
      reference: (date: referenceDate, kind: kind, activeEnergyKcal: energy),
      baseline: (days: count, kcal: null, deviationKcal: null),
    );
  }
  // Ganzzahlig: 0,75 · (A − S/n) = 3·(n·A − S) / (4·n); so kippt kein
  // x,5 durch double, und der Server (decimal) rundet gleich.
  final difference = count * energy - sum;
  final raw = _roundHalfAwayFromZero(3 * difference, 4 * count);
  final adjustment = raw.clamp(
    activityAdjustmentMinimumKcal,
    activityAdjustmentMaximumKcal,
  );
  return ActivityAdjustment(
    status: ActivityAdjustmentStatus.applied,
    adjustmentKcal: adjustment,
    reference: (date: referenceDate, kind: kind, activeEnergyKcal: energy),
    baseline: (
      days: count,
      kcal: sum / count,
      deviationKcal: _roundHalfAwayFromZero(difference, count),
    ),
    limited: adjustment != raw,
  );
}

/// [numerator] / [denominator] (> 0) auf eine ganze Zahl, halbe Werte von 0
/// weg.
int _roundHalfAwayFromZero(int numerator, int denominator) {
  final magnitude = (2 * numerator.abs() + denominator) ~/ (2 * denominator);
  return numerator < 0 ? -magnitude : magnitude;
}

/// Ganzzahlige Division, abgerundet zu −∞.
int _floorDiv(int value, int divisor) => (value - value % divisor) ~/ divisor;
