import 'dart:async';

import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/profile/profile_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';

/// „Persönliche Daten“ über dem Speicher [store] mit fester Uhr [now].
PersonalData personalDataFor(LocalSyncStore store, {DateTime? now}) {
  final clock = now == null ? DateTime.now : () => now;
  return PersonalData(
    store: store,
    profiles: ProfileRepository(store: store, ids: newUuidV4, clock: clock),
    clock: clock,
  );
}

/// Wartet, bis der Stand [done] erfüllt (höchstens fünf Sekunden).
Future<void> untilPersonalData(
  PersonalData personalData,
  bool Function(PersonalDataState state) done,
) async {
  if (done(personalData.state.value)) return;
  final reached = Completer<void>();
  void check() {
    if (done(personalData.state.value) && !reached.isCompleted) {
      reached.complete();
    }
  }

  personalData.state.addListener(check);
  try {
    await reached.future.timeout(const Duration(seconds: 5));
  } finally {
    personalData.state.removeListener(check);
  }
}

/// Speichert genau die gesetzten Felder von [values] im Profil und wartet,
/// bis der Stand sie zeigt.
Future<void> saveProfileValues(
  PersonalData personalData,
  UserProfile values,
) async {
  await personalData.ready;
  final fields = {
    for (final field in UserProfileField.values)
      if (values.valueOf(field) != null) field,
  };
  await personalData.save(values, fields);
  await untilPersonalData(
    personalData,
    (state) => fields.every(
      (field) => state.values.valueOf(field) == values.valueOf(field),
    ),
  );
}
