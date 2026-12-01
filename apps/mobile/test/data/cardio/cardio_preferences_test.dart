import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';

const _account = '00000000-0000-4000-8000-0000000000a1';

void main() {
  test('zwei schnelle Änderungen verwerfen sich nicht gegenseitig', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final preferences = CardioPreferences(
      store: LocalSyncStore(database: database, accountId: _account),
    );

    await Future.wait([
      preferences.update((values) => values.copyWith(warmupSeconds: 240)),
      preferences.update((values) => values.copyWith(alertsEnabled: false)),
    ]);

    final stored = await preferences.read();
    expect(stored.warmupSeconds, 240);
    expect(stored.alertsEnabled, isFalse);
  });

  test('die zuletzt genutzte Sportart bleibt gespeichert', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: _account);
    final preferences = CardioPreferences(store: store);

    expect(
      (await preferences.read()).lastActivityType,
      CardioActivityType.indoorCycling,
    );
    await preferences.update(
      (values) => values.copyWith(lastActivityType: CardioActivityType.rowing),
    );
    expect(
      (await CardioPreferences(store: store).read()).lastActivityType,
      CardioActivityType.rowing,
    );

    // Ein unbekannter Wert (neuere App) fällt auf das Rad-Ergometer zurück
    // und verwirft die übrigen Einstellungen nicht.
    await store.writeSyncMetadata(cardioPreferencesKey, {
      'lastActivityType': 'Swimming',
      'warmupSeconds': 240,
    });
    final fallback = await preferences.read();
    expect(fallback.lastActivityType, CardioActivityType.indoorCycling);
    expect(fallback.warmupSeconds, 240);
  });
}
