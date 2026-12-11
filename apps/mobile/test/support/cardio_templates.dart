import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_template_repository.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';

/// Feste Vorlagen-ID im UUID-Format; [index] unterscheidet sie.
String templateUuid(int index) =>
    '00000000-0000-4000-8000-${index.toString().padLeft(12, '0')}';

/// Legt eigene Vorlagen synchronisiert an, als wäre die Übernahme der
/// Gerätevorlagen (#837) schon gelaufen, und liefert sie gespeichert.
Future<List<CardioTemplate>> seedCardioTemplates(
  CardioPreferences preferences,
  List<CardioTemplate> templates,
) async {
  await preferences.store.writeSyncMetadata(cardioTemplatesMigratedKey, true);
  return [
    for (final template in templates)
      await preferences.templates.save(template),
  ];
}

/// Speichert eigene Vorlagen roh im alten Gerätespeicher wie vor #837 und
/// lädt neu; [lastTemplateId] wird zur zuletzt genutzten Vorlage.
Future<void> seedLegacyCardioTemplates(
  CardioPreferences preferences,
  List<CardioTemplate> templates, {
  String? lastTemplateId,
}) async {
  final stored = await preferences.store.readSyncMetadata(cardioPreferencesKey);
  final json = stored is Map
      ? Map<String, Object?>.from(stored)
      : <String, Object?>{};
  json['templates'] = [for (final template in templates) template.toJson()];
  if (lastTemplateId != null) json['lastTemplateId'] = lastTemplateId;
  await preferences.store.writeSyncMetadata(cardioPreferencesKey, json);
  await preferences.read();
  await preferences.templates.load();
}
