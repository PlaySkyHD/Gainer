import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';

/// Speichert Cardio-Einstellungen roh wie vor #424, samt Maximalpuls, Alter
/// und Ruhepuls, und liest sie neu. Ohne „Persönliche Daten“ gelten diese
/// alten Werte als Rückfall; `CardioPreferences.write` schreibt sie nicht mehr.
Future<CardioPreferenceValues> seedCardioPreferences(
  CardioPreferences preferences,
  CardioPreferenceValues values,
) async {
  await preferences.store.writeSyncMetadata(
    cardioPreferencesKey,
    values.toJson(),
  );
  return preferences.read();
}

/// Speichert Trainingseinstellungen roh wie vor #424, samt Gewichtseinheit,
/// und liest sie neu. Ohne „Persönliche Daten“ gilt die alte Einheit;
/// `TrainingPreferences.write` schreibt sie nicht mehr.
Future<TrainingPreferenceValues> seedTrainingPreferences(
  TrainingPreferences preferences,
  TrainingPreferenceValues values,
) async {
  await preferences.store.writeSyncMetadata(
    trainingPreferencesKey,
    values.toJson(),
  );
  return preferences.read();
}
