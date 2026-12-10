import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/unit_energy.dart';
import '../body/body_repository.dart';
import '../profile/personal_data.dart';

/// Körperwerte für die Energieschätzung einer Einheit (#820).
abstract interface class UnitEnergyPersonSource {
  /// Geschlecht, Größe und Alter am lokalen Starttag aus „Persönliche Daten“
  /// und das jüngste Check-in-Gewicht am oder vor diesem Tag.
  Future<UnitEnergyPerson> personAt(DateTime startedAtUtc);
}

/// Liest die Körperwerte aus „Persönliche Daten“ und den Check-ins des Kontos;
/// das Gewicht nach derselben Regel wie [bodyweightForWorkout].
class UnitEnergyPeople implements UnitEnergyPersonSource {
  UnitEnergyPeople({
    required this.personalData,
    required this.body,
    this.localDayOf = deviceLocalDay,
  });

  final PersonalData personalData;
  final BodyRepository body;
  final LocalDayOf localDayOf;

  @override
  Future<UnitEnergyPerson> personAt(DateTime startedAtUtc) async {
    await personalData.ensureLoaded();
    final state = personalData.state.value;
    final snapshot = await body.read();
    return UnitEnergyPerson(
      weightKg: bodyweightOn(startedAtUtc, [
        for (final checkIn in snapshot.checkIns) checkIn.value,
      ], localDayOf: localDayOf),
      sex: state.values.sex,
      ageYears: state.ageOn(startedAtUtc.toLocal()),
      heightCm: state.values.heightCm,
    );
  }
}
