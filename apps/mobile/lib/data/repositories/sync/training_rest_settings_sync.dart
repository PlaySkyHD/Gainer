import 'dart:convert';

import '../../../domain/models/timer/training_rest_settings.dart';
import '../../../domain/models/training/unknown_wire_value_exception.dart';
import '../../services/local/local_database.dart';

/// Nutzlast von `saveTrainingRestSettings`: ID, Basis und nur die Felder, die
/// der Body nennt. Ein fehlendes Feld heißt auf dem Server „unverändert“;
/// beide Standardwerte mitzusenden, wenn nur einer geändert wurde, setzte den
/// anderen auf dem Server zurück.
Map<String, Object?> trainingRestSettingsServerPayload(
  String settingsId,
  Map<String, dynamic> body,
  int baseVersion,
) => {
  'trainingRestSettingsId': settingsId,
  'baseVersion': baseVersion,
  for (final field in TrainingRestSettingsField.values)
    if (body.containsKey(field.name)) field.name: body[field.name],
};

/// Flache Arbeitskopie aus dem Server-Snapshot: alle Werte und die
/// Zeitstempel. Fehlt eine Pause oder liegt sie außerhalb der Grenzen, oder
/// ist ein Schalter kein bool, kennt diese App den Stand nicht und verlangt
/// ein Update; Cursor und Daten bleiben dann unverändert. Ein fehlender
/// Schalter gilt als an.
Map<String, Object?> normalizeTrainingRestSettingsSnapshot(
  Map<String, dynamic> snapshot,
) {
  for (final field in TrainingRestSettingsField.values) {
    final value = snapshot[field.name];
    if (field.isSwitch) {
      // Ein Server vor den Trainingsvorgaben nennt sie nicht: dann gilt an.
      if (value != null && value is! bool) {
        throw UnknownWireValueException('Unknown ${field.name}.', value);
      }
      continue;
    }
    if (value is! num ||
        value != value.toInt() ||
        !TrainingRestSettings.isValidRestSeconds(value.toInt())) {
      throw UnknownWireValueException('Unknown ${field.name}.', value);
    }
  }
  return {
    ...TrainingRestSettings.fromJson(snapshot).toJson(),
    ..._timestampsOf(snapshot),
  };
}

/// Basis von Pausenvorgaben, die dieses Gerät nie gezogen hat: Der Server
/// legt die Ressource bei Basis 0 mit den Standardwerten an und setzt nur die
/// genannten Felder.
Map<String, Object?> get emptyTrainingRestSettingsSnapshot =>
    TrainingRestSettings.defaults.toJson();

/// Body eines Outbox-Eintrags, oder `null`, wenn er keiner ist.
Map<String, dynamic>? _bodyOf(LocalOutboxData row) {
  final payload = jsonDecode(row.payloadJson);
  final body = payload is Map ? payload['body'] : null;
  return body is Map<String, dynamic> ? body : null;
}

/// Felder, die die wartenden Änderungen [rows] nennen.
Set<TrainingRestSettingsField> trainingRestSettingsNamedFields(
  Iterable<LocalOutboxData> rows,
) => {
  for (final row in rows)
    for (final field in TrainingRestSettingsField.values)
      if (_bodyOf(row)?.containsKey(field.name) ?? false) field,
};

/// Der eigene Stand für den Drei-Wege-Merge: [base] mit genau den Feldern,
/// die die wartenden Änderungen [edits] nennen, und deren Werten aus der
/// Arbeitskopie [working]. Ein nicht genanntes Feld ist keine eigene
/// Änderung, auch wenn die Arbeitskopie (etwa Standardwerte vor dem ersten
/// Pull) davon abweicht.
Map<String, Object?> trainingRestSettingsOwnEdits({
  required Map<String, dynamic> base,
  required Map<String, dynamic> working,
  required List<LocalOutboxData> edits,
}) {
  final named = trainingRestSettingsNamedFields(edits);
  final baseSettings = TrainingRestSettings.fromJson(base);
  final workingSettings = TrainingRestSettings.fromJson(working);
  return {
    ..._timestampsOf(working),
    for (final field in TrainingRestSettingsField.values)
      field.name: (named.contains(field) ? workingSettings : baseSettings)
          .valueOf(field),
  };
}

/// Ersatz-Body nach einem Drei-Wege-Merge: genau die Felder der ersetzten
/// Einträge mit ihren zusammengeführten Werten. Felder, die nur die fremde
/// Seite geändert hat, bleiben so auf dem Server.
Map<String, Object?> trainingRestSettingsMergedBody(
  Map<String, Object?> merged,
  List<LocalOutboxData> replaced,
) {
  final named = trainingRestSettingsNamedFields(replaced);
  return {
    for (final field in TrainingRestSettingsField.values)
      if (named.contains(field)) field.name: merged[field.name],
  };
}

Map<String, Object?> _timestampsOf(Map<String, dynamic> state) => {
  for (final key in ['createdAtUtc', 'updatedAtUtc'])
    if (state.containsKey(key)) key: state[key],
};
