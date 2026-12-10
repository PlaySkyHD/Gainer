import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/models/cardio/cardio_template.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../sync/local_conflict_recovery.dart' show cardioTemplateAggregateType;
import '../sync/local_sync_store.dart';

export '../sync/local_conflict_recovery.dart' show cardioTemplateAggregateType;

/// Marker der einmaligen Übernahme der Gerätevorlagen (#837), je Konto.
const cardioTemplatesMigratedKey = 'cardio-templates-migrated';

/// Alter Gerätespeicher der eigenen Vorlagen (Schlüssel `templates` der
/// Cardio-Einstellungen, vor #837). `CardioPreferences` implementiert ihn;
/// Schreiben läuft in deren Warteschlange, damit eine Einstellungsänderung
/// keine Vorlage überschreibt.
abstract interface class LegacyCardioTemplates {
  /// Alte Vorlagen in ihrer Reihenfolge; null, wenn der Schlüssel fehlt.
  Future<List<CardioTemplate>?> read();

  /// Ersetzt die alten Vorlagen durch das Ergebnis von [change]. Wirft
  /// [change], bleibt alles unverändert.
  Future<void> change(
    List<CardioTemplate> Function(List<CardioTemplate> current) change,
  );

  /// Entfernt den alten Speicher, schreibt `lastTemplateId` über [renamed]
  /// um und setzt den Marker [marker], alles in einer Transaktion.
  Future<void> retire({
    required Map<String, String> renamed,
    required String marker,
  });
}

/// Speichern abgelehnt; [message] ist für den Nutzer.
class CardioTemplateSaveException implements Exception {
  const CardioTemplateSaveException.limitReached()
    : message =
          'Höchstens ${CardioTemplateRepository.maxTemplates} eigene '
          'Vorlagen. Lösche eine, um eine neue anzulegen.';

  const CardioTemplateSaveException.deleted()
    : message = 'Die Vorlage wurde inzwischen gelöscht.';

  const CardioTemplateSaveException.invalid(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Eigene Intervall-Vorlagen (#837). Synchronisiert als Aggregat
/// [cardioTemplateAggregateType] über die Outbox des Kontos; bis zur
/// einmaligen Übernahme ([migrateDeviceTemplates]) gilt der alte
/// Gerätespeicher unverändert. Schreiben läuft nacheinander, damit ein
/// Doppeltipp die Grenze nicht überschreitet.
class CardioTemplateRepository {
  CardioTemplateRepository({
    required this.store,
    required this.legacy,
    String Function()? ids,
    DateTime Function()? clock,
  }) : ids = ids ?? newUuidV4,
       clock = clock ?? DateTime.now;

  /// Höchstzahl eigener Vorlagen, wie auf dem Server.
  static const maxTemplates = 50;

  final LocalSyncStore store;
  final LegacyCardioTemplates legacy;
  final String Function() ids;
  final DateTime Function() clock;

  final ValueNotifier<List<CardioTemplate>> _own = ValueNotifier(const []);
  Future<void> _queue = Future.value();
  bool _loaded = false;

  /// Alte Geräte-ID → übernommene ID aus der Übernahme dieses App-Laufs. Ein
  /// vorher geöffneter Editor oder eine laufende Einheit hält noch die alte
  /// ID; Speichern, Löschen und Nachschlagen treffen so die übernommene
  /// Vorlage statt einer Kopie oder nichts.
  final Map<String, String> _renamed = {};

  /// Eigene Vorlagen in Anzeige-Reihenfolge: bestätigte nach Anlage, Name und
  /// ID, danach noch nicht bestätigte nach ihrer lokalen Anlage. Folgt
  /// [load], jedem Schreiben und [onSyncFinished].
  ValueListenable<List<CardioTemplate>> get own => _own;

  /// Mitgelieferte Vorlagen zuerst, dann eigene.
  List<CardioTemplate> get allTemplates => [
    ...CardioTemplate.builtIns,
    ..._own.value,
  ];

  /// Eine weitere eigene Vorlage ist möglich.
  bool get canAdd => _own.value.length < maxTemplates;

  /// Neue Vorlagen-ID (UUID v4).
  String newId() => ids();

  /// Die aktuelle ID zu [id]: Nach der Übernahme der Gerätevorlagen trägt
  /// eine alte Geräte-ID die neue, auch bevor die Liste neu geladen ist.
  /// Andere IDs bleiben unverändert.
  String currentId(String id) => _resolve(id);

  CardioTemplate? templateById(String? id) {
    if (id == null) return null;
    final current = _resolve(id);
    for (final template in allTemplates) {
      if (template.id == current) return template;
    }
    return null;
  }

  /// Wie [templateById], lädt aber zuerst, falls noch nie geladen wurde.
  Future<CardioTemplate?> find(String? id) async {
    if (!_loaded) await load();
    return templateById(id);
  }

  /// Liest die eigenen Vorlagen neu.
  Future<List<CardioTemplate>> load() => _serialized(_reload);

  /// Nach einem Sync-Lauf: Nach einem vollständigen Pull übernimmt die App
  /// einmal die Gerätevorlagen; danach liest sie gezogene Änderungen neu.
  /// Ein Fehler der Übernahme bleibt still, der nächste Lauf setzt fort.
  Future<void> onSyncFinished({required bool pullCompleted}) async {
    if (pullCompleted) {
      try {
        await migrateDeviceTemplates();
      } on Object catch (error) {
        // Nur die Art des Fehlers: Vorlagen sind Daten des Nutzers.
        if (kDebugMode) debugPrint('Vorlagen-Übernahme: ${error.runtimeType}');
      }
    }
    await load();
  }

  /// Speichert [template] mit getrimmten Namen. Eine unbekannte ID legt an
  /// und prüft die Grenze. Wirft [CardioTemplateSaveException], wenn der
  /// Inhalt ungültig, die Grenze erreicht oder die Vorlage inzwischen
  /// gelöscht ist.
  Future<CardioTemplate> save(CardioTemplate template) => _serialized(() async {
    if (_isBuiltIn(template.id)) {
      throw ArgumentError.value(template.id, 'id', 'Built-in template.');
    }
    final value = template.normalized().copyWith(id: _resolve(template.id));
    final error = value.validate();
    if (error != null) throw CardioTemplateSaveException.invalid(error);
    final saved = await _usesLegacy()
        ? await _saveLegacy(value)
        : await _saveSynced(value);
    await _reload();
    return saved;
  });

  /// Löscht die eigene Vorlage [id]; eine schon gelöschte bleibt still weg.
  Future<void> delete(String id) => _serialized(() async {
    if (_isBuiltIn(id)) {
      throw ArgumentError.value(id, 'id', 'Built-in template.');
    }
    final target = _resolve(id);
    if (await _usesLegacy()) {
      await legacy.change(
        (current) => [
          for (final entry in current)
            if (entry.id != target) entry,
        ],
      );
    } else {
      await _deleteSynced(target);
    }
    await _reload();
  });

  /// Übernimmt die alten Gerätevorlagen einmal je Konto (Spec `cardio`,
  /// „Übernahme der Gerätevorlagen“): in ihrer Reihenfolge, eine
  /// inhaltsgleiche synchronisierte Vorlage statt einer Kopie, `lastTemplateId`
  /// umgeschrieben. Die Grenze gilt dabei nicht; Überzählige lehnt der Server
  /// ab, sie stehen in der Konfliktliste. Ein abgebrochener Lauf setzt
  /// über die Inhaltsgleichheit ohne Doppel fort.
  Future<void> migrateDeviceTemplates() => _serialized(() async {
    if (await _migrated()) return;
    final old = await legacy.read() ?? const <CardioTemplate>[];
    final stored = await _readSynced();
    final synced = [for (final entry in stored) entry.template];
    final renamed = <String, String>{};
    final start = _nextCreatedAt(stored);
    for (final (index, template) in old.indexed) {
      final match = synced.where(template.hasSameContent).firstOrNull;
      if (match != null) {
        renamed[template.id] = match.id;
        continue;
      }
      final adopted = template.normalized().copyWith(
        id: await _freeUuid(template.id) ?? ids(),
      );
      // Je 1 µs später, damit die alte Reihenfolge bleibt.
      await _create(adopted, start.add(Duration(microseconds: index)));
      synced.add(adopted);
      renamed[template.id] = adopted.id;
    }
    await legacy.retire(renamed: renamed, marker: cardioTemplatesMigratedKey);
    _renamed.addAll(renamed);
    await _reload();
  });

  String _resolve(String id) => _renamed[id] ?? id;

  Future<List<CardioTemplate>> _reload() async {
    final next = await _usesLegacy()
        ? await legacy.read() ?? const <CardioTemplate>[]
        : [for (final entry in await _readSynced()) entry.template];
    _loaded = true;
    if (!listEquals(next, _own.value)) _own.value = List.unmodifiable(next);
    return _own.value;
  }

  Future<bool> _migrated() async =>
      await store.readSyncMetadata(cardioTemplatesMigratedKey) == true;

  /// Vor der Übernahme gilt der alte Speicher, solange es ihn gibt.
  Future<bool> _usesLegacy() async =>
      !await _migrated() && await legacy.read() != null;

  Future<CardioTemplate> _saveLegacy(CardioTemplate value) async {
    await legacy.change((current) {
      final index = current.indexWhere((entry) => entry.id == value.id);
      if (index >= 0) return [...current]..[index] = value;
      if (current.length >= maxTemplates) {
        throw const CardioTemplateSaveException.limitReached();
      }
      return [...current, value];
    });
    return value;
  }

  Future<CardioTemplate> _saveSynced(CardioTemplate value) async {
    final existing = await store.readAggregate(
      cardioTemplateAggregateType,
      value.id,
    );
    if (existing != null) {
      if (_isDeleted(existing)) {
        throw const CardioTemplateSaveException.deleted();
      }
      final working = _map(existing.workingCopy);
      final body = _body(value, working['createdAtUtc'], _now());
      await _commit(
        existing.aggregateId,
        LocalMutationOperation.update,
        body,
        existing,
      );
      return value;
    }
    // Anderswo gelöscht und gezogen: Die Zeile fehlt, die Löschmarke bleibt.
    // Neu anlegen hieße, die Löschung still rückgängig zu machen.
    if (await store.hasTombstone(_serverType, value.id)) {
      throw const CardioTemplateSaveException.deleted();
    }
    final stored = await _readSynced();
    if (stored.length >= maxTemplates) {
      throw const CardioTemplateSaveException.limitReached();
    }
    // Eine alte Geräte-ID (`tpl-…`) ohne Zuordnung aus [_renamed] kennt der
    // Server nicht: neu anlegen.
    final created = _isUuid(value.id) ? value : value.copyWith(id: ids());
    await _create(created, _nextCreatedAt(stored));
    return created;
  }

  /// Jetzt, aber später als jede noch nicht bestätigte Vorlage, damit neue
  /// auch bei gleicher Uhrzeit hinten stehen.
  DateTime _nextCreatedAt(List<_StoredTemplate> stored) {
    var next = clock().toUtc();
    for (final entry in stored) {
      if (!entry.confirmed && !entry.createdAtUtc.isBefore(next)) {
        next = entry.createdAtUtc.add(const Duration(microseconds: 1));
      }
    }
    return next;
  }

  /// [id], wenn sie eine UUID ist und noch keine Vorlage, auch keine
  /// gelöschte, sie trägt; sonst null.
  Future<String?> _freeUuid(String id) async {
    if (!_isUuid(id)) return null;
    final existing = await store.readAggregate(cardioTemplateAggregateType, id);
    return existing == null ? id : null;
  }

  /// Ressourcentyp des Servers, unter dem gezogene Löschmarken stehen.
  static const _serverType = 'CardioTemplate';

  static final _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  static bool _isUuid(String id) => _uuidPattern.hasMatch(id);

  Future<void> _create(CardioTemplate value, DateTime createdAtUtc) {
    final created = createdAtUtc.toIso8601String();
    return _commit(
      value.id,
      LocalMutationOperation.create,
      _body(value, created, created),
      null,
    );
  }

  Future<void> _deleteSynced(String id) async {
    final existing = await store.readAggregate(cardioTemplateAggregateType, id);
    if (existing == null || _isDeleted(existing)) return;
    await _commit(id, LocalMutationOperation.delete, {
      ..._map(existing.workingCopy),
      'deletedAtUtc': _now(),
    }, existing);
  }

  Future<void> _commit(
    String id,
    LocalMutationOperation operation,
    Map<String, Object?> body,
    LocalAggregateEnvelope<Object?>? existing,
  ) {
    return store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: cardioTemplateAggregateType,
        aggregateId: id,
        operation: operation,
        baseVersion: existing?.serverVersion,
        body: body,
        envelope: existing == null
            ? localEnvelope(aggregateId: id, workingCopy: body)
            : LocalAggregateEnvelope(
                aggregateId: existing.aggregateId,
                serverSnapshot: existing.serverSnapshot,
                workingCopy: body,
                serverVersion: existing.serverVersion,
                optimisticVersion: existing.optimisticVersion + 1,
                syncState: LocalSyncState.pending,
              ),
        createdAtUtc: clock().toUtc(),
      ),
    );
  }

  /// Lesbare, nicht gelöschte synchronisierte Vorlagen in Anzeige-Reihenfolge.
  /// Ein unlesbarer Stand fehlt in der Liste, statt sie zu sperren.
  Future<List<_StoredTemplate>> _readSynced() async {
    final result = <_StoredTemplate>[];
    for (final envelope in await store.readAggregates(
      cardioTemplateAggregateType,
    )) {
      final stored = _StoredTemplate.tryRead(envelope);
      if (stored != null) result.add(stored);
    }
    result.sort(_StoredTemplate.compare);
    return result;
  }

  static Map<String, Object?> _body(
    CardioTemplate value,
    Object? createdAtUtc,
    String updatedAtUtc,
  ) => {
    ...value.toSyncJson(),
    'createdAtUtc': createdAtUtc ?? updatedAtUtc,
    'updatedAtUtc': updatedAtUtc,
  };

  String _now() => clock().toUtc().toIso8601String();

  static bool _isBuiltIn(String id) =>
      CardioTemplate.builtIns.any((builtIn) => builtIn.id == id);

  static bool _isDeleted(LocalAggregateEnvelope<Object?> envelope) {
    final working = envelope.workingCopy;
    return working is! Map || working['deletedAtUtc'] != null;
  }

  static Map<String, Object?> _map(Object? value) =>
      value is Map ? Map<String, Object?>.from(value) : <String, Object?>{};

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }
}

/// Eine synchronisierte Vorlage mit den Werten ihrer Reihenfolge.
final class _StoredTemplate {
  const _StoredTemplate({
    required this.template,
    required this.confirmed,
    required this.createdAtUtc,
  });

  final CardioTemplate template;

  /// Der Server kennt die Vorlage (Version > 0).
  final bool confirmed;
  final DateTime createdAtUtc;

  static _StoredTemplate? tryRead(LocalAggregateEnvelope<Object?> envelope) {
    final working = envelope.workingCopy;
    if (working is! Map<String, dynamic> || working['deletedAtUtc'] != null) {
      return null;
    }
    try {
      final created = working['createdAtUtc'];
      return _StoredTemplate(
        template: CardioTemplate.fromSyncJson(working),
        confirmed: (envelope.serverVersion ?? 0) > 0,
        createdAtUtc: created is String
            ? DateTime.parse(created).toUtc()
            : DateTime.utc(1970),
      );
    } on FormatException {
      return null;
    }
  }

  static int compare(_StoredTemplate a, _StoredTemplate b) {
    if (a.confirmed != b.confirmed) return a.confirmed ? -1 : 1;
    final created = a.createdAtUtc.compareTo(b.createdAtUtc);
    if (created != 0) return created;
    final name = a.template.name.compareTo(b.template.name);
    if (name != 0) return name;
    return a.template.id.compareTo(b.template.id);
  }
}
