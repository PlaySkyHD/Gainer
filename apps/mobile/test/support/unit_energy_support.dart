import 'package:gainer_mobile/data/repositories/training/unit_energy_people.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/training/unit_energy.dart';

/// Feste Körperwerte für die Energie je Einheit (#820).
class FixedEnergyPeople implements UnitEnergyPersonSource {
  FixedEnergyPeople(this.person);

  /// Mann, 35 Jahre, 180 cm, 80 kg wie in der Spec.
  FixedEnergyPeople.man()
    : person = const UnitEnergyPerson(
        weightKg: 80,
        sex: ProfileSex.male,
        ageYears: 35,
        heightCm: 180,
      );

  UnitEnergyPerson person;

  @override
  Future<UnitEnergyPerson> personAt(DateTime startedAtUtc) async => person;
}
