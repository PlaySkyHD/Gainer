import 'dart:convert';

import '../../../domain/models/body/user_profile.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../../services/local/local_database.dart';

/// Schlüssel im Outbox-Body einer Profiländerung. Der Body trägt neben den
/// Werten den Modus; die Arbeitskopie kennt ihn nicht.
const userProfileValuesKey = 'values';
const userProfileExplicitFieldsKey = 'explicitFields';
const userProfileFillMissingOnlyKey = 'fillMissingOnly';

/// Nutzlast von `saveUserProfile`. Nur die sechs Werte, die ausdrücklich
/// geänderten Felder und der Modus gehen hinaus; Initialisierungsmarker setzt
/// nur der Server. Fehlt einer normalen Änderung die Feldliste, sendet die App
/// keine: Der Server lehnt das ab, statt alle Felder zu überschreiben.
Map<String, Object?> userProfileServerPayload(
  String profileId,
  Map<String, dynamic> body,
  int baseVersion,
) {
  final values = body[userProfileValuesKey];
  final fillMissingOnly = body[userProfileFillMissingOnlyKey] == true;
  final explicit = body[userProfileExplicitFieldsKey];
  return {
    'userProfileId': profileId,
    'baseVersion': baseVersion,
    'values': {
      for (final field in UserProfileField.values)
        field.name: values is Map ? values[field.name] : null,
    },
    if (!fillMissingOnly && explicit is List)
      'explicitFields': [
        for (final name in explicit)
          if (name is String) name,
      ],
    'fillMissingOnly': fillMissingOnly,
  };
}

/// Flache Arbeitskopie aus dem Server-Snapshot (`values` eine Ebene höher).
/// Ein unbekanntes Geschlecht oder eine unbekannte Einheit verlangt ein Update.
Map<String, Object?> normalizeUserProfileSnapshot(
  Map<String, dynamic> snapshot,
) {
  final values = snapshot['values'];
  if (values is! Map) {
    throw const FormatException('The user profile snapshot has no values.');
  }
  final profile = UserProfile.fromJson({
    ...Map<String, dynamic>.from(values),
    'initializedFields': snapshot['initializedFields'],
  });
  return {
    ...profile.toJson(),
    for (final key in ['createdAtUtc', 'updatedAtUtc'])
      if (snapshot.containsKey(key)) key: snapshot[key],
  };
}

/// Body eines Outbox-Eintrags, oder `null`, wenn er keiner ist.
Map<String, dynamic>? _bodyOf(LocalOutboxData row) {
  final payload = jsonDecode(row.payloadJson);
  final body = payload is Map ? payload['body'] : null;
  return body is Map<String, dynamic> ? body : null;
}

/// Eine Übernahme vorhandener Gerätewerte (`fillMissingOnly`). Sie nimmt nie
/// an einem Drei-Wege-Merge teil, der sie in eine Vollspeicherung verwandeln
/// würde, und braucht keine Basis: Der Server füllt sie auf seinem aktuellen
/// Stand.
bool isUserProfileFillRow(LocalOutboxData row) =>
    _bodyOf(row)?[userProfileFillMissingOnlyKey] == true;

/// Basis eines Profils, das dieses Gerät nie gezogen hat: Der Server legt das
/// Profil unter der festen ID an, eine Änderung ohne bekannten Stand gilt wie
/// eine Änderung des leeren Profils in Version 0.
Map<String, Object?> get emptyUserProfileSnapshot =>
    const UserProfile().toJson();

/// Felder, die die normalen Profiländerungen [rows] ausdrücklich nennen.
Set<UserProfileField> userProfileNamedFields(Iterable<LocalOutboxData> rows) {
  final byName = UserProfileField.values.asNameMap();
  return {
    for (final row in rows)
      for (final name
          in (_bodyOf(row)?[userProfileExplicitFieldsKey] as List?) ?? const [])
        if (name is String) ?byName[name],
  };
}

/// Der eigene Stand für den Drei-Wege-Merge: [base] mit genau den Feldern,
/// die die normalen Änderungen [edits] nennen, und deren Werten aus der
/// Arbeitskopie [working]. Was die Arbeitskopie für wartende Übernahmen
/// vorhersagt, gehört nicht dazu: Eine Übernahme ersetzt nie einen Wert und
/// darf deshalb auch keinen Konflikt auslösen.
Map<String, Object?> userProfileOwnEdits({
  required Map<String, dynamic> base,
  required Map<String, dynamic> working,
  required List<LocalOutboxData> edits,
}) {
  final named = userProfileNamedFields(edits);
  final own = UserProfile.fromJson(base)
      .withFieldsFrom(UserProfile.fromJson(working), named)
      .marking(named);
  return {..._timestampsOf(working), ...own.toJson()};
}

/// Ersatz-Body nach einem Drei-Wege-Merge: die zusammengeführten Werte und
/// als ausdrücklich geändert genau die Felder der ersetzten Einträge. Felder,
/// die nur die fremde Seite geändert hat, bleiben so auf dem Server.
Map<String, Object?> userProfileMergedBody(
  Map<String, Object?> merged,
  List<LocalOutboxData> replaced,
) {
  final named = userProfileNamedFields(replaced);
  return {
    userProfileValuesKey: {
      for (final field in UserProfileField.values)
        field.name: merged[field.name],
    },
    userProfileExplicitFieldsKey: [
      for (final field in UserProfileField.values)
        if (named.contains(field)) field.name,
    ],
    userProfileFillMissingOnlyKey: false,
  };
}

/// True, wenn die ersetzten Profiländerungen ein Feld nennen, das der fremde
/// Stand [theirs] noch nicht als gesetzt markiert. Auch bei gleichen Werten
/// (z. B. ein leeres Feld bewusst geleert) muss die Änderung dann hinaus,
/// sonst setzte der Server den Marker nie und eine Übernahme füllte das Feld.
bool userProfileNeedsMarkers(List<LocalOutboxData> replaced, Object? theirs) {
  final marked = theirs is Map<String, dynamic>
      ? UserProfile.fromJson(theirs).initializedFields
      : const <UserProfileField>{};
  return !marked.containsAll(userProfileNamedFields(replaced));
}

/// True, wenn alle wartenden Einträge des Profils Übernahmen sind und keiner
/// im Konflikt steht. Der Server wendet sie auf seinen aktuellen Stand an,
/// unabhängig von der Basis: Eine fremde Änderung ist dann kein Konflikt.
bool onlyUserProfileFills(List<LocalOutboxData> pending) =>
    pending.isNotEmpty &&
    pending.every(
      (row) =>
          row.status != LocalMutationStatus.conflict.name &&
          isUserProfileFillRow(row),
    );

/// Hülle nach einer fremden Änderung, während Übernahmen warten: Der
/// Serverstand rückt auf [snapshot] vor, die Übernahmen [pending] warten
/// unverändert weiter, und die Arbeitskopie ist [state] (ohne Angabe der
/// fremde Stand, nach einem Merge der zusammengeführte) plus die Werte, die
/// die Übernahmen dort noch füllen dürfen (leer und nie ausdrücklich gesetzt
/// oder geleert).
LocalAggregateEnvelope<Object?> rebaseUserProfileFills({
  required LocalAggregateEnvelope<Object?> local,
  required Map<String, dynamic> snapshot,
  required int version,
  required List<LocalOutboxData> pending,
  Map<String, dynamic>? state,
}) {
  final start = state ?? snapshot;
  var working = UserProfile.fromJson(start);
  final rows = [...pending]..sort((a, b) => a.sequence.compareTo(b.sequence));
  for (final row in rows) {
    final values = _bodyOf(row)?[userProfileValuesKey];
    if (values is! Map) continue;
    final source = UserProfile.fromJson(Map<String, dynamic>.from(values));
    final fillable = working.fillableFrom(source);
    working = working.withFieldsFrom(source, fillable).marking(fillable);
  }
  return LocalAggregateEnvelope(
    aggregateId: local.aggregateId,
    serverSnapshot: snapshot,
    workingCopy: {...working.toJson(), ..._timestampsOf(start)},
    serverVersion: version,
    optimisticVersion: local.optimisticVersion + 1,
    syncState: LocalSyncState.pending,
  );
}

Map<String, Object?> _timestampsOf(Map<String, dynamic> state) => {
  for (final key in ['createdAtUtc', 'updatedAtUtc'])
    if (state.containsKey(key)) key: state[key],
};
