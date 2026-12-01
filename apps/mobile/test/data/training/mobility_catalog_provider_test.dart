import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/mobility_catalog_provider.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/training/mobility_exercise.dart';

const _accountA = 'a1234567-1234-4234-8234-123456789abc';
const _accountB = 'b1234567-1234-4234-8234-123456789abc';

class _MobilityApi extends ApiClient {
  _MobilityApi()
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('http://127.0.0.1:5099'),
          allowInsecureLoopbackForDevelopment: true,
        ),
      );

  bool fail = false;
  int calls = 0;

  @override
  Future<List<MobilityExercise>> getMobilityExercises() async {
    calls++;
    if (fail) {
      throw const ApiException(
        statusCode: null,
        code: 'offline',
        message: 'offline',
      );
    }
    return const [
      MobilityExercise(
        id: '0c4bab96-a5c1-58e1-bd9f-dc86e83e1a50',
        name: 'Beinbeuger-Dehnung',
        englishName: 'Hamstring Stretch',
        instructions: 'Beuge dich nach vorn.',
        kind: MobilityKind.stretch,
        regions: ['legs'],
        equipment: 'none',
        perSide: true,
        defaultDurationSeconds: 30,
        catalogVersion: '2026.12.1-mobility',
      ),
    ];
  }
}

void main() {
  late LocalDatabase database;
  late _MobilityApi api;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    api = _MobilityApi();
  });
  tearDown(() async {
    api.close();
    await database.close();
  });

  LocalSyncStore store(String account) =>
      LocalSyncStore(database: database, accountId: account);

  test('lädt frisch und liefert den Katalog danach aus dem Cache', () async {
    final provider = ApiMobilityCatalogProvider(api, store: store(_accountA));
    expect(await provider.readCachedCatalog(), isNull);

    final fresh = await provider.loadCatalog();

    expect(fresh.single.englishName, 'Hamstring Stretch');
    expect(provider.lastLoadWasStale, isFalse);
    expect(await provider.readCachedCatalog(), fresh);
  });

  test('ohne Netz dient der gespeicherte Katalog auch nach Neustart', () async {
    await ApiMobilityCatalogProvider(
      api,
      store: store(_accountA),
    ).loadCatalog();
    api.fail = true;
    final offline = ApiMobilityCatalogProvider(api, store: store(_accountA));

    final cached = await offline.loadCatalog();

    expect(cached.single.name, 'Beinbeuger-Dehnung');
    expect(offline.lastLoadWasStale, isTrue);
    expect((await offline.readCachedCatalog())?.length, 1);
  });

  test('ohne Netz und ohne Cache bleibt der Fehler', () async {
    api.fail = true;
    final provider = ApiMobilityCatalogProvider(api, store: store(_accountB));

    await expectLater(provider.loadCatalog(), throwsA(isA<ApiException>()));
  });
}
