import '../body/user_profile.dart';
import '../cardio/cardio_pause.dart';
import '../nutrition/energy_calculator.dart';

/// Herkunft der aktiven Energie einer Einheit (Krafttraining oder Cardio), in
/// der Reihenfolge des Vorrangs. [wireName] steht im Sync-Vertrag.
enum UnitEnergyMethod {
  manual('manual', isEstimate: false),
  watch('watch', isEstimate: false),
  imported('imported', isEstimate: false),
  power('power', isEstimate: true),
  heartRate('heartRate', isEstimate: true),
  speed('speed', isEstimate: true),
  met('met', isEstimate: true);

  const UnitEnergyMethod(this.wireName, {required this.isEstimate});

  final String wireName;

  /// Von [UnitEnergy] geschätzt; die anderen sind gemessen oder eingegeben.
  final bool isEstimate;

  /// Null bei fehlendem oder unbekanntem Wert. [UnitEnergy.resolve] schätzt
  /// eine Einheit ohne bekannte Methode neu; [unitEnergyFromJson] gibt
  /// gespeicherter Energie ohne bekannte Methode die Methode eines Stands vor
  /// #820. Der Server nimmt nur bekannte Methoden an.
  static UnitEnergyMethod? tryFromWireName(Object? value) {
    for (final method in values) {
      if (method.wireName == value) return method;
    }
    return null;
  }
}

/// Energie, Methode und Algorithmus einer Einheit; alle null ohne Energie.
class UnitEnergyValue {
  const UnitEnergyValue({this.energyKcal, this.method, this.algorithm});

  static const none = UnitEnergyValue();

  final double? energyKcal;
  final UnitEnergyMethod? method;
  final String? algorithm;

  bool get isEstimate => method?.isEstimate ?? false;

  @override
  bool operator ==(Object other) =>
      other is UnitEnergyValue &&
      other.energyKcal == energyKcal &&
      other.method == method &&
      other.algorithm == algorithm;

  @override
  int get hashCode => Object.hash(energyKcal, method, algorithm);

  @override
  String toString() =>
      'UnitEnergyValue($energyKcal, ${method?.wireName}, $algorithm)';
}

/// Körperwerte der Schätzung: Gewicht aus dem jüngsten Check-in am oder vor
/// dem Tag, Geschlecht, Alter an diesem Tag und Größe aus dem Profil.
class UnitEnergyPerson {
  const UnitEnergyPerson({
    this.weightKg,
    this.sex,
    this.ageYears,
    this.heightCm,
  });

  final double? weightKg;
  final ProfileSex? sex;
  final int? ageYears;
  final double? heightCm;
}

/// Cardio-Werte der Schätzung; die Pulsreihe beginnt beim Start.
class UnitEnergyCardio {
  const UnitEnergyCardio({
    this.averagePowerWatts,
    this.distanceKm,
    this.inclinePercent,
    required this.sampleIntervalSeconds,
    required this.heartRateBpm,
    this.pauses = const [],
  });

  final double? averagePowerWatts;
  final double? distanceKm;

  /// Ø-Steigung in Prozent; zählt nur beim Laufband (#937).
  final double? inclinePercent;
  final int sampleIntervalSeconds;
  final List<int> heartRateBpm;
  final List<CardioPause> pauses;
}

/// Aktive Energie einer Einheit `unit-energy-v1`, eine reine Funktion. Der
/// Server rechnet dasselbe in `UnitEnergy.cs`; beide prüft
/// `contracts/fixtures/unit-energy.json`. Gerechnet wird in `double` in
/// derselben Reihenfolge wie dort, gerundet nur das Ergebnis (ab ,5 weg von
/// null), höchstens 20 000 kcal. Netto wie im Energierechner:
/// Stunden · max(0, Brutto je Stunde − Grundumsatz je Stunde).
abstract final class UnitEnergy {
  static const algorithmVersion = 'unit-energy-v1';
  static const strengthKind = EnergyActivityKinds.strength;
  static const maximumKcal = 20000;

  /// Die gespeicherte Energie [current], wenn sie eingegeben, gemessen oder
  /// importiert ist; sonst die erste passende Schätzung oder keine ohne
  /// Gewicht oder aktive Zeit. [kind] ist [strengthKind] oder eine
  /// Cardio-Sportart (`wireName`), [activeSeconds] die Zeit ohne Pausen.
  static UnitEnergyValue resolve({
    required String kind,
    required double activeSeconds,
    required UnitEnergyPerson person,
    UnitEnergyCardio? cardio,
    UnitEnergyValue? current,
  }) {
    final kcal = current?.energyKcal;
    final method = current?.method;
    if (kcal != null && method != null && !method.isEstimate) {
      return UnitEnergyValue(energyKcal: kcal, method: method);
    }
    return _estimate(kind, activeSeconds, person, cardio);
  }

  static UnitEnergyValue _estimate(
    String kind,
    double activeSeconds,
    UnitEnergyPerson person,
    UnitEnergyCardio? cardio,
  ) {
    final weightKg = person.weightKg;
    if (weightKg == null || !(weightKg > 0) || !(activeSeconds > 0)) {
      return UnitEnergyValue.none;
    }
    final hours = activeSeconds / 3600;
    final basalPerHour = _basalPerHour(person, weightKg);
    final (grossPerHour, method) = _gross(
      kind,
      activeSeconds,
      person,
      cardio,
      weightKg,
    );
    final difference = grossPerHour - basalPerHour;
    final net = hours * (difference > 0 ? difference : 0.0);
    final rounded = net.round();
    return UnitEnergyValue(
      energyKcal: (rounded < maximumKcal ? rounded : maximumKcal).toDouble(),
      method: method,
      algorithm: algorithmVersion,
    );
  }

  /// Mifflin-St Jeor (Mifflin 1990) je Stunde; ohne Geschlecht, Alter oder
  /// Größe 1 kcal je kg und Stunde (1 MET).
  static double _basalPerHour(UnitEnergyPerson person, double weightKg) {
    final sex = person.sex;
    final age = person.ageYears;
    final height = person.heightCm;
    if (sex == null || age == null || height == null) return weightKg;
    final basal =
        (10 * weightKg) +
        (6.25 * height) -
        (5 * age) +
        (sex == ProfileSex.male ? 5 : -161);
    return basal / 24;
  }

  static (double, UnitEnergyMethod) _gross(
    String kind,
    double activeSeconds,
    UnitEnergyPerson person,
    UnitEnergyCardio? cardio,
    double weightKg,
  ) {
    if (kind != strengthKind && cardio != null) {
      final power = _powerPerHour(kind, cardio, weightKg);
      if (power != null) return (power, UnitEnergyMethod.power);
      final heartRate = _heartRatePerHour(
        activeSeconds,
        person,
        cardio,
        weightKg,
      );
      if (heartRate != null) return (heartRate, UnitEnergyMethod.heartRate);
      final speed = _speedPerHour(kind, activeSeconds, cardio, weightKg);
      if (speed != null) return (speed, UnitEnergyMethod.speed);
    }
    return (_metFor(kind) * weightKg, UnitEnergyMethod.met);
  }

  /// ACSM Beinergometer (ACSM's Guidelines for Exercise Testing and
  /// Prescription, 11. Aufl. 2021): VO2 = 1,8 · Arbeit (kg·m·min⁻¹) / kg + 7,
  /// gültig von 300 bis 1 200 kg·m·min⁻¹, also 50 bis 200 W. Nur Rad-Ergometer.
  static double? _powerPerHour(
    String kind,
    UnitEnergyCardio cardio,
    double weightKg,
  ) {
    final watts = cardio.averagePowerWatts;
    if (kind != EnergyActivityKinds.indoorCycling ||
        watts == null ||
        watts < 50 ||
        watts > 200) {
      return null;
    }
    final vo2 = (1.8 * (watts * 6.12) / weightKg) + 7;
    return _oxygenPerHour(vo2, weightKg);
  }

  /// Keytel et al. 2005 (J Sports Sci 23(3):289–297), Gleichung ohne VO2max in
  /// kJ/min; negative Werte zählen als 0, fehlende mit dem Mittel der
  /// gültigen. Braucht Geschlecht, Alter und Puls in mindestens 80 % der
  /// aktiven Zeit; nie beim Krafttraining.
  static double? _heartRatePerHour(
    double activeSeconds,
    UnitEnergyPerson person,
    UnitEnergyCardio cardio,
    double weightKg,
  ) {
    final sex = person.sex;
    final age = person.ageYears;
    final interval = cardio.sampleIntervalSeconds;
    if (sex == null || age == null || interval <= 0) return null;

    var sum = 0.0;
    var valid = 0;
    for (var i = 0; i < cardio.heartRateBpm.length; i++) {
      final bpm = cardio.heartRateBpm[i];
      if (bpm <= 0 || CardioPause.isPaused(cardio.pauses, i * interval)) {
        continue;
      }
      final kilojoulesPerMinute = sex == ProfileSex.male
          ? -55.0969 + (0.6309 * bpm) + (0.1988 * weightKg) + (0.2017 * age)
          : -20.4022 + (0.4472 * bpm) - (0.1263 * weightKg) + (0.074 * age);
      sum += kilojoulesPerMinute > 0 ? kilojoulesPerMinute : 0.0;
      valid++;
    }

    // Mindestens 80 % der aktiven Zeit, ohne Division: gültig · Intervall · 5
    // ≥ aktiv · 4.
    if (valid == 0 || valid.toDouble() * interval * 5 < activeSeconds * 4) {
      return null;
    }
    return sum / valid / 4.184 * 60;
  }

  /// ACSM Gehen (50 bis 100 m/min, VO2 = 0,1 · v + 1,8 · v · G + 3,5) und
  /// Laufen (ab 134 m/min, VO2 = 0,2 · v + 0,9 · v · G + 3,5) für Gehen,
  /// Laufen und Laufband; die Steigung G = inclinePercent / 100 zählt nur beim
  /// Laufband (#937), sonst 0. Tempo aus Distanz und aktiver Zeit, dazwischen
  /// und außerhalb keine Schätzung.
  static double? _speedPerHour(
    String kind,
    double activeSeconds,
    UnitEnergyCardio cardio,
    double weightKg,
  ) {
    final distanceKm = cardio.distanceKm;
    if (!_speedKinds.contains(kind) ||
        distanceKm == null ||
        !(distanceKm > 0)) {
      return null;
    }
    final incline = cardio.inclinePercent;
    final grade = kind == EnergyActivityKinds.treadmill && incline != null
        ? incline / 100
        : 0.0;
    final metersPerMinute = distanceKm * 1000 / (activeSeconds / 60);
    final double vo2;
    if (metersPerMinute >= 50 && metersPerMinute <= 100) {
      vo2 = (0.1 * metersPerMinute) + (1.8 * metersPerMinute * grade) + 3.5;
    } else if (metersPerMinute >= 134) {
      vo2 = (0.2 * metersPerMinute) + (0.9 * metersPerMinute * grade) + 3.5;
    } else {
      return null;
    }
    return _oxygenPerHour(vo2, weightKg);
  }

  static const _speedKinds = {
    EnergyActivityKinds.walking,
    EnergyActivityKinds.running,
    EnergyActivityKinds.treadmill,
  };

  /// Brutto-kcal je Stunde einer Sauerstoffaufnahme in ml·kg⁻¹·min⁻¹ bei
  /// 5 kcal je Liter.
  static double _oxygenPerHour(double vo2, double weightKg) =>
      vo2 * weightKg / 1000 * 5 * 60;

  /// Krafttraining 3,5 MET (Compendium 2024, 02054); Cardio die mittlere MET
  /// des Energierechners.
  static double _metFor(String kind) {
    final met = EnergyActivityKinds.met[kind];
    if (kind == strengthKind || met == null) {
      return EnergyActivityKinds.met[EnergyActivityKinds.strength]!.light;
    }
    return met.moderate;
  }
}

/// Liest die Energiefelder einer Einheit aus ihrer Arbeitskopie. Energie ohne
/// Methode stammt aus einem Stand vor #820 und bekommt [implied], wie die
/// Migration auf dem Server.
UnitEnergyValue unitEnergyFromJson(
  Map<String, Object?> json,
  UnitEnergyMethod implied,
) {
  final kcal = (json['energyKcal'] as num?)?.toDouble();
  if (kcal == null) return UnitEnergyValue.none;
  final method =
      UnitEnergyMethod.tryFromWireName(json['energyMethod']) ?? implied;
  return UnitEnergyValue(
    energyKcal: kcal,
    method: method,
    algorithm: method.isEstimate ? json['energyAlgorithm'] as String? : null,
  );
}
