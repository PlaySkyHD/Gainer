import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/models/api/health_consent_api_models.dart';
import 'package:gainer_mobile/data/models/api/sync_api_models.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/body/progress_photo_store.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/onboarding/first_steps.dart';
import 'package:gainer_mobile/data/repositories/profile/profile_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/local/pending_handover_secret_store.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/progress_photo_writer.dart';
import 'package:gainer_mobile/domain/models/body/body_measurement.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/body/progress_photo.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_preferences.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/widget/today_widget_snapshot.dart';
import 'package:gainer_mobile/ui/core/view_models/mobile_shell_view_model.dart';
import 'package:gainer_mobile/ui/features/body/photos/progress_photos_view_model.dart';
import 'package:gainer_mobile/ui/features/sync/sync_view_model.dart';

import '../../support/fake_health_platform.dart';
import 'native/reminder_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('invitation links and admin role', _invitationAndRoleTests);
  group('invitation acceptance errors', _invitationErrorTests);
  group('locked and deleted accounts', _accountRejectionTests);
  group('health consent and deletion requests', _healthConsentTests);
  group('Gewicht aus Apple Health', _healthWeightTests);

  test(
    'a sign-in without a stored session is not restored at startup',
    () async {
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: _FakeApiFactory(),
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        expect(controller.state, MobileAuthState.signedIn);
        expect(controller.restoredAccountAtStartup, isFalse);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    },
  );

  test('ein Start ohne Konto entfernt den Stand der Widgets', () async {
    final native = _FakeNativeFeatures();
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: <String, LocalDatabase>{},
      apiFactory: _FakeApiFactory(),
      native: native,
    );
    await controller.initialize();
    await pumpEventQueue();
    expect(controller.state, MobileAuthState.signedOut);
    expect(native.cleared, hasLength(1));
    expect(native.routePending, isTrue, reason: 'wartet auf die Anmeldung');

    await controller.login('a@example.test', 'password');
    await controller.account!.nativeLifecycle.todayWidget.flush();
    expect(native.todayGenerations.first, greaterThan(native.cleared.single));
    await controller.logout();
    expect(native.routePending, isFalse);
    expect(native.cleared.last, greaterThan(native.todayGenerations.last));
    controller.dispose();
  });

  test('ein nach der ersten Seite abgebrochener Pull erreicht Widget und '
      'offenes Training', () async {
    final native = _FakeNativeFeatures();
    final apiFactory = _FakeApiFactory();
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: <String, LocalDatabase>{},
      apiFactory: apiFactory,
      native: native,
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final account = controller.account!;
      await account.synchronize();
      await account.nativeLifecycle.todayWidget.flush();
      expect(native.todaySnapshots.last.energyEatenKcal, 0);

      apiFactory
        ..firstPullPage = _pageWithMealToday()
        ..pullError = const ApiException(
          statusCode: 503,
          code: 'unavailable',
          message: 'unavailable',
        );
      var planChanges = 0;
      account.training.planChanges.addListener(() => planChanges++);
      var cardioChanges = 0;
      account.cardio.changes.addListener(() => cardioChanges++);
      await expectLater(account.synchronize(), throwsA(isA<ApiException>()));
      await account.nativeLifecycle.todayWidget.flush();
      expect(native.todaySnapshots.last.energyEatenKcal, 450);
      expect(planChanges, 1);
      expect(cardioChanges, 1);

      // Der nächste vollständige Lauf bringt keine neue Seite.
      apiFactory.pullError = null;
      final report = await account.synchronize();
      expect(report.pulledBatches, 0);
      expect(cardioChanges, 2);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('jeder Weg mit übernommenem Serverstand meldet Cardio einmal', () async {
    final apiFactory = _FakeApiFactory();
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: <String, LocalDatabase>{},
      apiFactory: apiFactory,
      handoverSecrets: _NoPendingHandover(),
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final account = controller.account!;
      await account.synchronize();
      var cardioChanges = 0;
      account.cardio.changes.addListener(() => cardioChanges++);

      apiFactory.firstPullPage = _pageWithMealToday();
      final report = await account.synchronize();
      expect(report.pulledBatches, 1);
      expect(cardioChanges, 1, reason: 'vollständiger Sync mit neuer Seite');

      // „Serverstand übernehmen“ meldet auch, wenn es scheitert.
      await expectLater(
        account.sync.acceptConflictServerState('unbekannt'),
        throwsStateError,
      );
      expect(cardioChanges, 2, reason: 'Serverstand übernehmen');

      // Ohne wartenden Gerätewechsel scheitert die Bereinigung und meldet.
      await expectLater(
        account.sync.recoverExpiredTargetHandover(),
        throwsStateError,
      );
      expect(cardioChanges, 3, reason: 'Gerätewechsel');
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  for (final aborts in [false, true]) {
    test('der Sync nach „Lokalen Stand erzwingen“ erreicht Widget und '
        'Erinnerungen${aborts ? ', auch wenn er abbricht' : ''}', () async {
      final native = _FakeNativeFeatures();
      final reminders = FakeReminderPlatform();
      // Bleibt auch nach dem Erzwingen ein Konflikt; der Pull läuft weiter.
      final apiFactory = _FakeApiFactory()
        ..pushError = const ApiException(
          statusCode: 422,
          code: 'validation_failed',
          message: 'invalid',
        );
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: apiFactory,
        native: native,
        reminders: reminders,
        handoverSecrets: _NoPendingHandover(),
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        final account = controller.account!;
        await account.reminders!.change(ReminderKind.checkIn, enabled: true);
        await account.bodyViewModel.repository.saveCheckIn(
          DailyCheckInInput(
            localDate: LocalDay.of(DateTime.now()).toIso(),
            weightKg: 80,
          ),
        );
        await account.synchronize(takeOverWriting: true);
        account.syncScheduler.pause();
        // Alle bisherigen Auslöser sind gesammelt und erledigt.
        await Future<void>.delayed(const Duration(milliseconds: 2500));
        expect(native.todaySnapshots.last.energyEatenKcal, 0);
        final plannedBefore = reminders.replaceCalls;

        // Wie die offene Seite „Sync & Gerät“.
        final page = SyncViewModel(
          sync: account.sync,
          isOnline: true,
          expectedAccountId: account.store.accountId,
          expectedApiOrigin: account.api.configuration.canonicalApiOrigin,
        );
        addTearDown(page.dispose);
        await page.load();
        expect(page.conflicts, hasLength(1));
        apiFactory.firstPullPage = _pageWithMealToday();
        if (aborts) {
          apiFactory.pullError = const ApiException(
            statusCode: 503,
            code: 'unavailable',
            message: 'unavailable',
          );
        }
        await page.forceLocalStates([page.conflicts.single.conflictId]);

        await Future<void>.delayed(const Duration(milliseconds: 2500));
        expect(native.todaySnapshots.last.energyEatenKcal, 450);
        expect(reminders.replaceCalls, greaterThan(plannedBefore));
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });
  }

  test('switching login accounts replaces the active account scope', () async {
    final secure = _MemorySecureSession();
    final databases = <String, LocalDatabase>{};
    final apiFactory = _FakeApiFactory();
    final controller = _controller(
      secure: secure,
      databases: databases,
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      expect(controller.state, MobileAuthState.signedOut);

      await controller.login('a@example.test', 'password');
      expect(controller.state, MobileAuthState.signedIn);
      expect(controller.account?.session.userId, _accountA);
      expect(controller.account?.store.accountId, _accountA);

      await controller.login('b@example.test', 'password');
      expect(controller.state, MobileAuthState.signedIn);
      expect(controller.account?.session.userId, _accountB);
      expect(controller.account?.store.accountId, _accountB);
      expect(databases.keys, {_accountA, _accountB});
      expect(secure.value, isNotNull);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('Kontowechsel: die wartende Übernahme alter Werte bleibt beim alten '
      'Konto und geht nie unter dem neuen hinaus (#424)', () async {
    final secure = _MemorySecureSession();
    final databases = <String, LocalDatabase>{};
    // Werte von Konto A, wie sie vor #424 nur auf dem Gerät lagen.
    final databaseA = LocalDatabase(NativeDatabase.memory());
    databases[_accountA] = databaseA;
    final legacyA = LocalSyncStore(database: databaseA, accountId: _accountA);
    await legacyA.writeSyncMetadata('cardioPreferences', {'maxHeartRate': 190});
    await legacyA.writeSyncMetadata('trainingPreferences', {
      'weightUnit': 'lbs',
    });
    final controller = _controller(
      secure: secure,
      databases: databases,
      apiFactory: _FakeApiFactory(),
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scopeA = controller.account!;
      // Dieses Gerät schreibt nicht: Die Übernahme wartet in der Outbox.
      final fill = await _untilProfileMutation(scopeA.store);
      expect(fill.accountId, _accountA);
      expect((fill.body! as Map)['fillMissingOnly'], isTrue);
      expect(scopeA.personalData.state.value.maxHeartRate, 190);
      expect(scopeA.personalData.state.value.migrated, isFalse);

      await controller.login('b@example.test', 'password');
      final scopeB = controller.account!;
      await scopeB.personalData.ready;
      await scopeB.personalData.settle();

      expect(scopeB.store.accountId, _accountB);
      expect(scopeB.personalData.state.value.legacy.hasFillValues, isFalse);
      expect(scopeB.personalData.state.value.maxHeartRate, isNull);
      expect(
        (await scopeB.store.readOutbox()).where(
          (m) => m.aggregateType == userProfileAggregateType,
        ),
        isEmpty,
      );
      // Die Sitzung von A ist beendet; ihre Seite kann nichts mehr speichern.
      await expectLater(
        scopeA.personalData.save(const UserProfile(heightCm: 180), {
          UserProfileField.heightCm,
        }),
        throwsStateError,
      );
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('erst ein vollständiger Pull über das Konto meldet fehlende '
      'persönliche Daten (#424)', () async {
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: {},
      apiFactory: _FakeApiFactory(),
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;

      final report = await scope.synchronize();

      expect(report.pullCompleted, isTrue);
      final state = scope.personalData.state.value;
      expect(state.serverKnown, isTrue);
      expect(state.missingRequired, requiredProfileFields);
      expect(state.promptDue, isTrue);
      // Ohne alte Werte ist die Übernahme damit abgeschlossen.
      expect(state.migrated, isTrue);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('scheitert der Pull, meldet die App keine fehlenden persönlichen '
      'Daten (#424)', () async {
    final apiFactory = _FakeApiFactory()
      ..pullError = const ApiException(
        statusCode: 503,
        code: 'unavailable',
        message: 'unavailable',
      );
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: {},
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;

      await expectLater(scope.synchronize(), throwsA(isA<ApiException>()));
      await scope.personalData.ready;

      final state = scope.personalData.state.value;
      expect(state.serverKnown, isFalse);
      expect(state.missingRequired, isEmpty);
      expect(state.promptDue, isFalse);
      expect(state.migrated, isFalse);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('stoppt der Push und scheitert der Pull danach still, bleibt der '
      'Profilstand unbestätigt (#424)', () async {
    const unavailable = ApiException(
      statusCode: 503,
      code: 'unavailable',
      message: 'unavailable',
    );
    // Schon der Login-Sync zieht nie vollständig.
    final apiFactory = _FakeApiFactory()
      ..pushError = const ApiException(
        statusCode: 409,
        code: 'inactive_client',
        message: 'inactive',
      )
      ..pullError = unavailable;
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: {},
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      // Eine lokale Profiländerung, die dieses Gerät senden will.
      await scope.personalData.save(const UserProfile(heightCm: 180), {
        UserProfileField.heightCm,
      });

      final report = await scope.synchronize(takeOverWriting: true);

      expect(report.state, SyncRunState.inactiveClient);
      expect(report.pullCompleted, isFalse);
      final state = scope.personalData.state.value;
      expect(state.serverKnown, isFalse);
      expect(state.missingRequired, isEmpty);
      expect(state.promptDue, isFalse);
      expect(state.migrated, isFalse);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('nach „Sync & Gerät“ liest die App das Profil neu (#424)', () async {
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: {},
      apiFactory: _FakeApiFactory(),
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      await scope.personalData.ready;
      // Den Sync des Logins abwarten, damit nur refreshSyncStatus neu liest.
      await scope.synchronize();
      // Wie ein Pull, den „Sync & Gerät“ am Konto vorbei anwendet.
      final database = scope.database;
      await database
          .into(database.localResources)
          .insertOnConflictUpdate(
            LocalResourcesCompanion.insert(
              aggregateType: userProfileAggregateType,
              aggregateId: userProfileId(_accountA),
              envelopeJson: LocalAggregateEnvelope<Object?>(
                aggregateId: userProfileId(_accountA),
                serverSnapshot: const {'heightCm': 180.0},
                workingCopy: const {'heightCm': 180.0},
                serverVersion: 1,
                optimisticVersion: 1,
                syncState: LocalSyncState.clean,
              ).encode(),
              updatedAtEpochMs: 0,
            ),
          );
      expect(scope.personalData.state.value.values.heightCm, isNull);

      await scope.refreshSyncStatus();

      final state = scope.personalData.state.value;
      expect(state.values.heightCm, 180);
      expect(state.serverKnown, isTrue);
      expect(state.missingRequired, [
        UserProfileField.birthDate,
        UserProfileField.sex,
      ]);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('logout everywhere signs out only after the server agreed', () async {
    final secure = _MemorySecureSession();
    final apiFactory = _FakeApiFactory()..rejectLogoutAll = true;
    final controller = _controller(
      secure: secure,
      databases: {},
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');

      await expectLater(
        controller.logoutEverywhere(),
        throwsA(isA<ApiException>()),
      );
      expect(controller.state, MobileAuthState.signedIn);
      expect(secure.value, isNotNull);

      apiFactory.rejectLogoutAll = false;
      await controller.logoutEverywhere();
      expect(apiFactory.logoutAllCalls, 2);
      expect(controller.state, MobileAuthState.signedOut);
      expect(secure.value, isNull);
    } finally {
      controller.dispose();
    }
  });

  test('a takeover tap during a running sync takes over writing', () async {
    final apiFactory = _FakeApiFactory();
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: {},
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final account = controller.account!;
      // Ein Lauf, den die Anmeldung angestoßen hat, ist danach vorbei.
      await account.synchronize();
      apiFactory.syncRegistrations.clear();
      final gate = apiFactory.registrationGate = Completer<void>();
      final entered = apiFactory.registrationEntered = Completer<void>();

      final background = account.synchronize();
      await entered.future;
      final takeOver = account.synchronize(takeOverWriting: true);
      apiFactory.registrationGate = null;
      gate.complete();

      expect((await background).state, SyncRunState.inactiveClient);
      expect((await takeOver).state, isNot(SyncRunState.inactiveClient));
      expect(apiFactory.syncRegistrations, [false, true]);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test(
    'passkey sign-in opens the account and cancelling changes nothing',
    () async {
      final secure = _MemorySecureSession();
      final databases = <String, LocalDatabase>{};
      final apiFactory = _FakeApiFactory();
      final passkeys = _FakePasskeys()..cancel = true;
      final controller = _controller(
        secure: secure,
        databases: databases,
        apiFactory: apiFactory,
        passkeys: passkeys,
      );
      try {
        await controller.initialize();
        await controller.loginWithPasskey();
        expect(passkeys.assertions, 1);
        expect(controller.state, MobileAuthState.signedOut);
        expect(controller.errorMessage, isNull);
        expect(secure.value, isNull);

        passkeys.cancel = false;
        await controller.loginWithPasskey();
        expect(controller.state, MobileAuthState.signedIn);
        expect(controller.account?.session.userId, _accountB);
        expect(apiFactory.loginDeviceNames, ['Gainer iPhone']);
        expect(secure.value, isNotNull);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    },
  );

  test('passkey sign-in reports unknown passkeys and offline state', () async {
    final apiFactory = _FakeApiFactory(rejectPassword: true);
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: <String, LocalDatabase>{},
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      await controller.loginWithPasskey();
      expect(controller.state, MobileAuthState.signedOut);
      expect(controller.errorMessage, contains('keinem aktiven Konto'));

      apiFactory.offline = true;
      await controller.loginWithPasskey();
      expect(controller.errorMessage, contains('Prüfe die Verbindung'));
      expect(() => controller.listPasskeys(), throwsStateError);
    } finally {
      controller.dispose();
    }
  });

  test('a rejected session closes the UI before the account scope', () async {
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: <String, LocalDatabase>{},
      apiFactory: _FakeApiFactory(),
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      var calls = 0;
      var accountStillOpen = false;
      controller.beforeAccountClose = () async {
        calls++;
        accountStillOpen =
            identical(controller.account, scope) && scope.isSessionActive();
      };

      scope.api.onSessionRejected!(SessionRejection.expired);
      await pumpEventQueue();

      expect(calls, 1);
      expect(accountStillOpen, isTrue);
      expect(controller.account, isNull);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test(
    'a rejected device session signs out with a hint to sign in again',
    () async {
      final secure = _MemorySecureSession();
      final databases = <String, LocalDatabase>{};
      final apiFactory = _FakeApiFactory();
      final controller = _controller(
        secure: secure,
        databases: databases,
        apiFactory: apiFactory,
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        expect(controller.state, MobileAuthState.signedIn);
        expect(apiFactory.loginDeviceNames, ['Gainer iPhone']);
        expect(secure.value, isNotNull);

        controller.account!.api.onSessionRejected!(SessionRejection.expired);
        await pumpEventQueue();

        expect(controller.state, MobileAuthState.signedOut);
        expect(controller.account, isNull);
        expect(secure.value, isNull);
        expect(controller.errorMessage, contains('Anmeldung ist abgelaufen'));
        expect(databases.keys, {_accountA});
      } finally {
        await controller.logout();
        controller.dispose();
      }
    },
  );

  test(
    '401 shows a safe login error and never opens an account scope',
    () async {
      final secure = _MemorySecureSession();
      final databases = <String, LocalDatabase>{};
      final apiFactory = _FakeApiFactory(rejectPassword: true);
      final controller = _controller(
        secure: secure,
        databases: databases,
        apiFactory: apiFactory,
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'wrong');
        expect(controller.state, MobileAuthState.signedOut);
        expect(controller.account, isNull);
        expect(
          controller.errorMessage,
          'E-Mail-Adresse oder Passwort stimmen nicht.',
        );
        expect(databases, isEmpty);
        expect(secure.value, isNull);
      } finally {
        controller.dispose();
      }
    },
  );

  test(
    'restored online session notifies the app after scope creation',
    () async {
      final secure = _MemorySecureSession()
        ..value = Uint8List.fromList(_accountA.codeUnits);
      final databases = <String, LocalDatabase>{};
      final controller = _controller(
        secure: secure,
        databases: databases,
        apiFactory: _FakeApiFactory(),
      );
      var notifications = 0;
      controller.addListener(() => notifications++);
      try {
        await controller.initialize();
        expect(controller.state, MobileAuthState.signedIn);
        expect(controller.account?.session.userId, _accountA);
        expect(notifications, greaterThan(0));
      } finally {
        await controller.logout();
        controller.dispose();
      }
    },
  );

  test(
    'a valid secure checkpoint restores only a known account offline',
    () async {
      final secure = _MemorySecureSession();
      final firstDatabases = <String, LocalDatabase>{};
      final apiFactory = _FakeApiFactory();
      final first = _controller(
        secure: secure,
        databases: firstDatabases,
        apiFactory: apiFactory,
      );
      await first.initialize();
      await first.login('a@example.test', 'password');
      expect(first.account?.session.userId, _accountA);
      final checkpoint = secure.value;
      await first.logout();
      secure.value = checkpoint;
      first.dispose();
      apiFactory.offline = true;

      final offlineDatabases = <String, LocalDatabase>{};
      final offline = _controller(
        secure: secure,
        databases: offlineDatabases,
        apiFactory: apiFactory,
      );
      try {
        await offline.initialize();
        expect(offline.state, MobileAuthState.offlineKnownUser);
        expect(offline.account?.session.userId, _accountA);
        expect(offline.account?.online, isFalse);
        expect(offlineDatabases.keys, {_accountA});
      } finally {
        await offline.logout();
        offline.dispose();
      }
    },
  );

  group('cold start with a stored session', () {
    Future<MobileAuthController> start(
      _MemorySecureSession secure,
      _FakeApiFactory apiFactory,
    ) async {
      final first = _controller(
        secure: secure,
        databases: <String, LocalDatabase>{},
        apiFactory: apiFactory,
      );
      await first.initialize();
      await first.login('a@example.test', 'password');
      final checkpoint = secure.value;
      await first.logout();
      secure.value = checkpoint;
      first.dispose();
      return _controller(
        secure: secure,
        databases: <String, LocalDatabase>{},
        apiFactory: apiFactory,
      );
    }

    final transient = <String, Object>{
      '503 on refresh': const ApiException(
        statusCode: 503,
        code: 'http_503',
        message: 'unavailable',
      ),
      // A rate limit is its own branch, not part of the 5xx range.
      '429 on refresh': const ApiException(
        statusCode: 429,
        code: 'http_429',
        message: 'rate limited',
      ),
      'non-JSON body': const FormatException('Expected a JSON object.'),
    };
    for (final entry in transient.entries) {
      test('${entry.key} opens the offline profile', () async {
        final secure = _MemorySecureSession();
        final apiFactory = _FakeApiFactory();
        final controller = await start(secure, apiFactory);
        apiFactory.sessionError = entry.value;
        try {
          await controller.initialize();
          expect(controller.state, MobileAuthState.offlineKnownUser);
          expect(controller.account?.session.userId, _accountA);
          expect(controller.account?.online, isFalse);
          expect(controller.errorMessage, isNull);
          expect(secure.value, isNotNull);
          // Ohne diese Quelle fragt das Training nie nach (#1334).
          final account = controller.account!;
          expect(
            account.activeWorkout.setConfirmations,
            same(account.yearReview),
          );
        } finally {
          await controller.logout();
          controller.dispose();
        }
      });
    }

    test('a restored account counts as restored at startup until the next '
        'sign-in', () async {
      final secure = _MemorySecureSession();
      final apiFactory = _FakeApiFactory();
      final controller = await start(secure, apiFactory);
      try {
        expect(controller.restoredAccountAtStartup, isFalse);
        await controller.initialize();
        expect(controller.state, MobileAuthState.signedIn);
        expect(controller.restoredAccountAtStartup, isTrue);
        expect(controller.releaseNotesSeen, isNotNull);

        await controller.login('a@example.test', 'password');
        expect(controller.restoredAccountAtStartup, isFalse);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });

    test('an offline restore also counts as restored at startup', () async {
      final secure = _MemorySecureSession();
      final apiFactory = _FakeApiFactory();
      final controller = await start(secure, apiFactory);
      apiFactory.sessionError = const ApiException(
        statusCode: 503,
        code: 'http_503',
        message: 'unavailable',
      );
      try {
        await controller.initialize();
        expect(controller.state, MobileAuthState.offlineKnownUser);
        expect(controller.restoredAccountAtStartup, isTrue);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });

    for (final status in [400, 401, 403]) {
      test('a rejected session ($status) still signs out', () async {
        final secure = _MemorySecureSession();
        final apiFactory = _FakeApiFactory();
        final controller = await start(secure, apiFactory);
        apiFactory.sessionError = ApiException(
          statusCode: status,
          code: 'http_$status',
          message: 'rejected',
        );
        try {
          await controller.initialize();
          expect(controller.state, MobileAuthState.signedOut);
          expect(controller.account, isNull);
        } finally {
          controller.dispose();
        }
      });
    }
  });

  group('native training route', () {
    NativeAppRouteRequest route({
      NativeRouteSource source = NativeRouteSource.liveActivity,
    }) => NativeAppRouteRequest(
      destination: NativeAppRoute.training,
      source: source,
      createdAtUtc: DateTime.now().toUtc(),
    );

    test(
      'Live Activity opens the active workout of the current account',
      () async {
        final secure = _MemorySecureSession();
        final controller = _controller(
          secure: secure,
          databases: <String, LocalDatabase>{},
          apiFactory: _FakeApiFactory(),
        );
        try {
          await controller.initialize();
          await controller.login('a@example.test', 'password');
          final account = controller.account!;
          final workout = await account.training.startEmpty(title: 'Push');
          await account.activeWorkout.load();

          await controller.onRouteRequested(route());

          expect(controller.shell.selectedArea, MobileArea.training);
          expect(controller.shell.takeRequestedWorkout(), workout.workoutId);
          // Das offene Training bleibt; es wird nur nach vorn geholt.
          expect(controller.shell.takeRequestedCloseOverlays(), isFalse);
        } finally {
          await controller.logout();
          controller.dispose();
        }
      },
    );

    test(
      'Live Activity opens the running cardio session before a workout',
      () async {
        final controller = _controller(
          secure: _MemorySecureSession(),
          databases: <String, LocalDatabase>{},
          apiFactory: _FakeApiFactory(),
        );
        try {
          await controller.initialize();
          await controller.login('a@example.test', 'password');
          final account = controller.account!;
          await account.training.startEmpty(title: 'Push');
          await account.activeWorkout.load();
          await account.cardioSession.start();

          await controller.onRouteRequested(route());

          expect(controller.shell.selectedArea, MobileArea.training);
          expect(controller.shell.takeRequestedCardio(), isTrue);
          expect(controller.shell.takeRequestedWorkout(), isNull);
        } finally {
          await controller.logout();
          controller.dispose();
        }
      },
    );

    test('without an active workout only the training tab opens', () async {
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: _FakeApiFactory(),
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');

        await controller.onRouteRequested(route());

        expect(controller.shell.selectedArea, MobileArea.training);
        expect(controller.shell.takeRequestedWorkout(), isNull);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });

    test('a widget route never opens a workout, only the tab', () async {
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: _FakeApiFactory(),
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        final account = controller.account!;
        await account.training.startEmpty(title: 'Push');
        await account.activeWorkout.load();

        await controller.onRouteRequested(
          route(source: NativeRouteSource.widget),
        );

        expect(controller.shell.selectedArea, MobileArea.training);
        expect(controller.shell.takeRequestedWorkout(), isNull);
        // Offene Vollbilder schließen, sonst bliebe der Tab verdeckt.
        expect(controller.shell.takeRequestedCloseOverlays(), isTrue);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });

    test('a signed-out app rejects the route and mutates nothing', () async {
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: _FakeApiFactory(),
      );
      try {
        await controller.initialize();
        expect(() => controller.onRouteRequested(route()), throwsStateError);

        expect(controller.shell.selectedArea, MobileArea.calendar);
        expect(controller.shell.takeRequestedWorkout(), isNull);
      } finally {
        controller.dispose();
      }
    });

    test(
      'another account never receives the previous account workout',
      () async {
        final databases = <String, LocalDatabase>{};
        final controller = _controller(
          secure: _MemorySecureSession(),
          databases: databases,
          apiFactory: _FakeApiFactory(),
        );
        try {
          await controller.initialize();
          await controller.login('a@example.test', 'password');
          await controller.account!.training.startEmpty(title: 'Push');
          await controller.account!.activeWorkout.load();
          await controller.logout();

          await controller.login('b@example.test', 'password');
          await controller.onRouteRequested(route());

          expect(controller.account?.session.userId, _accountB);
          expect(controller.shell.takeRequestedWorkout(), isNull);
        } finally {
          await controller.logout();
          controller.dispose();
        }
      },
    );
  });

  group('reminders', () {
    /// Wartet, bis [done] gilt; der Planer arbeitet ohne `await` weiter.
    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 1000 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(done(), isTrue);
    }

    for (final destination in [
      NativeAppRoute.overview,
      NativeAppRoute.yearReview,
    ]) {
      test('a tapped ${destination.name} reminder opens today and keeps the '
          'workout', () async {
        final controller = _controller(
          secure: _MemorySecureSession(),
          databases: <String, LocalDatabase>{},
          apiFactory: _FakeApiFactory(),
        );
        try {
          await controller.initialize();
          await controller.login('a@example.test', 'password');
          final account = controller.account!;
          final workout = await account.training.startEmpty(title: 'Push');
          await account.activeWorkout.load();
          controller.shell.selectTab(MobileArea.nutrition.index);

          await controller.onRouteRequested(
            NativeAppRouteRequest(
              destination: destination,
              source: NativeRouteSource.notification,
              createdAtUtc: DateTime.now().toUtc(),
            ),
          );

          expect(controller.shell.selectedArea, MobileArea.calendar);
          expect(
            controller.shell.takeRequestedCalendarDay(),
            LocalDay.of(DateTime.now()),
          );
          expect(controller.shell.takeRequestedCloseOverlays(), isTrue);
          expect(
            controller.shell.takeRequestedYearReview(),
            destination == NativeAppRoute.yearReview,
          );
          expect(controller.shell.takeRequestedWorkout(), isNull);
          expect(account.activeWorkout.active?.workoutId, workout.workoutId);
        } finally {
          await controller.logout();
          controller.dispose();
        }
      });
    }

    test('switching accounts removes the reminders of the first one and '
        'plans those of the second', () async {
      final platform = FakeReminderPlatform();
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: _FakeApiFactory(),
        reminders: platform,
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        await controller.account!.reminders!.change(
          ReminderKind.checkIn,
          enabled: true,
        );
        await until(() => platform.pending.length >= 13);
        platform.delivered = {'check-in.2026-01-01'};

        await controller.logout();
        expect(platform.pending, isEmpty);
        expect(platform.delivered, isEmpty);

        await controller.login('b@example.test', 'password');
        final reminders = controller.account!.reminders!;
        await reminders.refreshState();
        expect(reminders.state.value.preferences, ReminderPreferences.defaults);
        expect(platform.pending, isEmpty);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });

    test('a pull that fails halfway still plans again', () async {
      final platform = FakeReminderPlatform();
      final apiFactory = _FakeApiFactory();
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: apiFactory,
        reminders: platform,
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        final account = controller.account!;
        await account.reminders!.change(ReminderKind.checkIn, enabled: true);
        await until(() => platform.pending.length >= 13);
        await account.synchronize();
        // Alle bisherigen Auslöser sind gesammelt und erledigt.
        await Future<void>.delayed(const Duration(milliseconds: 2500));
        final before = platform.replaceCalls;

        apiFactory.pullError = const ApiException(
          statusCode: 503,
          code: 'unavailable',
          message: 'unavailable',
        );
        await expectLater(account.synchronize(), throwsA(isA<ApiException>()));
        await until(() => platform.replaceCalls > before);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });

    test('a start without an account removes left-over reminders', () async {
      final platform = FakeReminderPlatform()
        ..pending = {'check-in.2026-01-01'};
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: _FakeApiFactory(),
        reminders: platform,
      );
      await controller.initialize();
      await until(() => platform.pending.isEmpty);
      controller.dispose();
    });
  });

  group('native check-in route', () {
    NativeAppRouteRequest route(NativeRouteSource source) =>
        NativeAppRouteRequest(
          destination: NativeAppRoute.checkIn,
          source: source,
          createdAtUtc: DateTime.now().toUtc(),
        );

    for (final source in [
      NativeRouteSource.widget,
      NativeRouteSource.shortcut,
      NativeRouteSource.notification,
    ]) {
      test('${source.name} asks the check-in tab for today\'s form', () async {
        final controller = _controller(
          secure: _MemorySecureSession(),
          databases: <String, LocalDatabase>{},
          apiFactory: _FakeApiFactory(),
        );
        try {
          await controller.initialize();
          await controller.login('a@example.test', 'password');

          await controller.onRouteRequested(route(source));

          expect(controller.shell.selectedArea, MobileArea.body);
          // Erst „Sichern“ im Formular speichert; die Route öffnet nur.
          expect(
            controller.account!.bodyViewModel.todayCheckInRequested,
            isTrue,
          );
          expect(controller.shell.takeRequestedCloseOverlays(), isTrue);
        } finally {
          await controller.logout();
          controller.dispose();
        }
      });
    }

    test('a Live Activity route never asks for the form', () async {
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: _FakeApiFactory(),
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');

        await controller.onRouteRequested(
          route(NativeRouteSource.liveActivity),
        );

        expect(controller.shell.selectedArea, MobileArea.body);
        expect(
          controller.account!.bodyViewModel.todayCheckInRequested,
          isFalse,
        );
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });

    test('the request reaches only the current account', () async {
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: <String, LocalDatabase>{},
        apiFactory: _FakeApiFactory(),
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        final previous = controller.account!.bodyViewModel;
        await controller.logout();
        await controller.login('b@example.test', 'password');

        await controller.onRouteRequested(route(NativeRouteSource.widget));

        expect(controller.account?.session.userId, _accountB);
        expect(controller.account!.bodyViewModel.todayCheckInRequested, isTrue);
        expect(previous.todayCheckInRequested, isFalse);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    });
  });
}

const _accountA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _accountB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

/// Wartet, bis die Outbox eine Profiländerung enthält (höchstens 5 s).
Future<LocalMutation> _untilProfileMutation(LocalSyncStore store) async {
  for (var i = 0; i < 100; i++) {
    final found = (await store.readOutbox()).where(
      (m) => m.aggregateType == userProfileAggregateType,
    );
    if (found.isNotEmpty) return found.single;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  throw StateError('Keine Übernahme in der Outbox.');
}

const _passwordInvalidMessage =
    'Das Passwort erfüllt die Anforderungen nicht. Mindestens 6 Zeichen, ein Großbuchstabe (A–Z), ein Kleinbuchstabe (a–z), eine Ziffer (0–9) und ein Sonderzeichen.';
const _invalidInvitationMessage =
    'Diese Einladung ist ungültig, abgelaufen oder wurde bereits benutzt. Bitte die einladende Person um eine neue Einladung. Falls dein Konto bereits aktiviert ist, melde dich an.';
const _rateLimitedMessage =
    'Zu viele Versuche. Bitte warte etwas und versuche es erneut.';
const _networkMessage =
    'Die Verbindung zum Server ist fehlgeschlagen. Prüfe deine Internetverbindung und versuche es erneut. Falls dein Konto bereits aktiviert wurde, melde dich an.';
const _genericInvitationMessage =
    'Die Einladung konnte derzeit nicht bestätigt werden. Versuche es später erneut. Falls dein Konto bereits aktiviert wurde, melde dich an.';

void _invitationErrorTests() {
  Future<(MobileAuthController, _FakeApiFactory)> signedOut() async {
    final apiFactory = _FakeApiFactory();
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: {},
      apiFactory: apiFactory,
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    return (controller, apiFactory);
  }

  final cases = <(String, Object, AuthErrorTarget, String)>[
    (
      '400 password_invalid targets the password field',
      const ApiException(
        statusCode: 400,
        code: 'password_invalid',
        message: 'Server says something else',
      ),
      AuthErrorTarget.password,
      _passwordInvalidMessage,
    ),
    (
      '400 invalid_invitation explains the link',
      const ApiException(
        statusCode: 400,
        code: 'invalid_invitation',
        message: 'Server detail',
      ),
      AuthErrorTarget.form,
      _invalidInvitationMessage,
    ),
    (
      '429 wins even without a problem body',
      const ApiException(statusCode: 429, code: 'http_429', message: ''),
      AuthErrorTarget.form,
      _rateLimitedMessage,
    ),
    (
      '429 wins over another code',
      const ApiException(
        statusCode: 429,
        code: 'password_invalid',
        message: 'x',
      ),
      AuthErrorTarget.form,
      _rateLimitedMessage,
    ),
    (
      'network errors suggest checking the connection',
      const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'Die API ist derzeit nicht erreichbar.',
      ),
      AuthErrorTarget.form,
      _networkMessage,
    ),
    (
      'server errors never show the server text',
      const ApiException(
        statusCode: 500,
        code: 'internal_error',
        message: 'NullReferenceException at Foo',
      ),
      AuthErrorTarget.form,
      _genericInvitationMessage,
    ),
    (
      'an unknown 400 code falls back to the generic text',
      const ApiException(
        statusCode: 400,
        code: 'validation_failed',
        message: 'Password too long',
      ),
      AuthErrorTarget.form,
      _genericInvitationMessage,
    ),
    (
      'an unreadable response falls back to the generic text',
      const FormatException('Expected a JSON object from the API.'),
      AuthErrorTarget.form,
      _genericInvitationMessage,
    ),
  ];
  for (final (name, error, target, message) in cases) {
    test(name, () async {
      final (controller, apiFactory) = await signedOut();
      apiFactory.acceptError = error;

      await controller.acceptInvitation('invite-token', 'abcdef');

      expect(controller.errorMessage, message);
      expect(controller.errorTarget, target);
      expect(controller.statusMessage, isNull);
      expect(controller.account, isNull);
    });
  }

  test('a corrected password succeeds after a password error', () async {
    final (controller, apiFactory) = await signedOut();
    apiFactory.acceptError = const ApiException(
      statusCode: 400,
      code: 'password_invalid',
      message: 'x',
    );
    await controller.acceptInvitation('invite-token', 'abcdef');
    expect(controller.errorTarget, AuthErrorTarget.password);

    try {
      await controller.acceptInvitation('invite-token', 'Abc1!x');

      expect(controller.errorMessage, isNull);
      expect(controller.errorTarget, AuthErrorTarget.form);
      expect(controller.state, MobileAuthState.signedIn);
      expect(apiFactory.acceptRequests.map((r) => r.password), [
        'abcdef',
        'Abc1!x',
      ]);
    } finally {
      await controller.logout();
    }
  });

  test('clearPasswordError removes only a password field error', () async {
    final (controller, apiFactory) = await signedOut();
    apiFactory.acceptError = const ApiException(
      statusCode: 400,
      code: 'invalid_invitation',
      message: 'x',
    );
    await controller.acceptInvitation('invite-token', 'Abc1!x');
    controller.clearPasswordError();
    expect(controller.errorMessage, _invalidInvitationMessage);

    apiFactory.acceptError = const ApiException(
      statusCode: 400,
      code: 'password_invalid',
      message: 'x',
    );
    await controller.acceptInvitation('invite-token', 'abcdef');
    var notifications = 0;
    controller.addListener(() => notifications++);
    controller.clearPasswordError();
    expect(controller.errorMessage, isNull);
    expect(controller.errorTarget, AuthErrorTarget.form);
    expect(notifications, 1);
  });

  test('clearError resets a password error and its target', () async {
    final (controller, apiFactory) = await signedOut();
    apiFactory.acceptError = const ApiException(
      statusCode: 400,
      code: 'password_invalid',
      message: 'x',
    );
    await controller.acceptInvitation('invite-token', 'abcdef');

    controller.clearError();

    expect(controller.errorMessage, isNull);
    expect(controller.errorTarget, AuthErrorTarget.form);
  });

  test('a sign-in error after a password error targets the form', () async {
    final (controller, apiFactory) = await signedOut();
    apiFactory.acceptError = const ApiException(
      statusCode: 400,
      code: 'password_invalid',
      message: 'x',
    );
    await controller.acceptInvitation('invite-token', 'abcdef');

    await controller.login('a@example.test', 'wrong');

    expect(
      controller.errorMessage,
      'E-Mail-Adresse oder Passwort stimmen nicht.',
    );
    expect(controller.errorTarget, AuthErrorTarget.form);
  });
}

void _invitationAndRoleTests() {
  test('a link waits as pending token until taken or discarded', () {
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: {},
      apiFactory: _FakeApiFactory(),
    );
    addTearDown(controller.dispose);
    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.receiveInvitation('token-1');
    expect(controller.pendingInvitationToken, 'token-1');
    expect(notifications, 1);
    expect(controller.takePendingInvitation(), 'token-1');
    expect(controller.takePendingInvitation(), isNull);

    controller.receiveInvitation('token-2');
    controller.discardPendingInvitation();
    expect(controller.pendingInvitationToken, isNull);
    expect(notifications, 3);
  });

  test('accepting an invitation signs the new account in directly', () async {
    final secure = _MemorySecureSession();
    final apiFactory = _FakeApiFactory();
    final controller = _controller(
      secure: secure,
      databases: {},
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      await controller.acceptInvitation('invite-token', 'new-password');

      expect(controller.state, MobileAuthState.signedIn);
      expect(controller.account?.session.userId, _accountB);
      expect(controller.statusMessage, isNull);
      expect(controller.errorMessage, isNull);
      expect(secure.value, isNotNull);
      final request = apiFactory.acceptRequests.single;
      expect(request.token, 'invite-token');
      expect(request.toJson(), {
        'token': 'invite-token',
        'password': 'new-password',
        'startSession': true,
        'deviceName': 'Gainer iPhone',
      });
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('an accepted invitation whose session fails asks to sign in', () async {
    final secure = _MemorySecureSession();
    final apiFactory = _FakeApiFactory()
      ..sessionError = const ApiException(
        statusCode: 503,
        code: 'unavailable',
        message: 'unavailable',
      );
    final controller = _controller(
      secure: secure,
      databases: {},
      apiFactory: apiFactory,
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    apiFactory.sessionError = null;

    // The server accepts and starts a session, then the confirmation fails.
    apiFactory.failSessionAfterAccept = true;
    await controller.acceptInvitation('invite-token', 'new-password');

    expect(controller.state, MobileAuthState.signedOut);
    expect(controller.errorMessage, isNull);
    expect(
      controller.statusMessage,
      'Einladung angenommen. Melde dich jetzt mit deinem neuen Konto an.',
    );
    expect(secure.value, isNull);
  });

  test(
    'an accepted invitation whose account cannot open asks to sign in',
    () async {
      final controller = MobileAuthController(
        configuration: MobileAppConfiguration(
          api: Uri.parse('https://api.example.test'),
        ),
        apiFactory: _FakeApiFactory().call,
        secureSessions: _MemorySecureSession(),
        nativeFeatures: _FakeNativeFeatures(),
        accountDatabaseFactory: (_) async =>
            throw StateError('local database unavailable'),
        installationDatabaseFactory: () async =>
            LocalDatabase(NativeDatabase.memory()),
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      await controller.acceptInvitation('invite-token', 'new-password');

      expect(controller.account, isNull);
      expect(controller.errorMessage, isNull);
      expect(
        controller.statusMessage,
        'Einladung angenommen. Melde dich jetzt mit deinem neuen Konto an.',
      );
    },
  );

  test('an older server without session asks to sign in instead', () async {
    final secure = _MemorySecureSession();
    final apiFactory = _FakeApiFactory()..acceptStartsSession = false;
    final controller = _controller(
      secure: secure,
      databases: {},
      apiFactory: apiFactory,
    );
    addTearDown(controller.dispose);
    await controller.initialize();

    await controller.acceptInvitation('invite-token', 'new-password');

    expect(controller.state, MobileAuthState.signedOut);
    expect(controller.account, isNull);
    expect(
      controller.statusMessage,
      'Einladung angenommen. Melde dich jetzt mit deinem neuen Konto an.',
    );
    expect(secure.value, isNull);
  });

  test(
    'a new admin role arrives in place without reopening the account',
    () async {
      final apiFactory = _FakeApiFactory();
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: {},
        apiFactory: apiFactory,
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        final scope = controller.account!;
        expect(scope.accountOperator.value, isFalse);

        apiFactory.activeSession = const ApiSession(
          userId: _accountA,
          email: 'a@example.test',
          isAccountOperator: true,
        );
        await controller.refreshAccountRole();

        expect(identical(controller.account, scope), isTrue);
        expect(scope.accountOperator.value, isTrue);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    },
  );

  test('a 403 from the account management drops the admin role', () async {
    final apiFactory = _FakeApiFactory();
    apiFactory.sessions[_accountA] = const ApiSession(
      userId: _accountA,
      email: 'a@example.test',
      isAccountOperator: true,
    );
    final controller = _controller(
      secure: _MemorySecureSession(),
      databases: {},
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      expect(scope.accountOperator.value, isTrue);

      // Another admin revoked the role meanwhile.
      apiFactory.activeSession = const ApiSession(
        userId: _accountA,
        email: 'a@example.test',
        isAccountOperator: false,
      );
      await expectLater(
        controller.listOperatorAccounts(),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
      );

      expect(scope.accountOperator.value, isFalse);
      expect(controller.listOperatorAccounts, throwsA(isA<StateError>()));
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });
}

/// Seite mit einer Mahlzeit von heute, auf die weitere Seiten folgen.
SyncPullResponse _pageWithMealToday() {
  const dayId = '00000000-0000-4000-8000-000000000a00';
  return SyncPullResponse.fromJson({
    'protocolVersion': nativeSyncProtocolVersion,
    'nextCursor': 1,
    'hasMore': true,
    'batches': [
      {
        'batchId': '00000000-0000-4000-8000-000000000901',
        'revision': 1,
        'originMutationId': '00000000-0000-4000-8000-000000000c01',
        'changes': [
          {
            'resourceType': 'NutritionDay',
            'resourceId': dayId,
            'version': 1,
            'isTombstone': false,
            'snapshot': {
              'nutritionDayId': dayId,
              'localDate': LocalDay.of(DateTime.now()).toIso(),
              'entries': [
                {
                  'entryId': '00000000-0000-4000-8000-000000000a02',
                  'meal': 'Lunch',
                  'position': 0,
                  'productName': 'Mittagessen',
                  'brand': null,
                  'amountGrams': 100,
                  'totals': {'kilocalories': 450},
                  'per100Grams': {'kilocalories': 450},
                  'source': null,
                },
              ],
              'createdAtUtc': '2026-10-12T06:00:00Z',
              'updatedAtUtc': '2026-10-12T06:00:00Z',
              'version': 1,
            },
          },
        ],
      },
    ],
  });
}

MobileAuthController _controller({
  required _MemorySecureSession secure,
  required Map<String, LocalDatabase> databases,
  required _FakeApiFactory apiFactory,
  PasskeyPlatform? passkeys,
  Future<LocalDatabase> Function()? installation,
  Future<void> Function(String accountId)? deleter,
  HealthPlatform? health,
  _FakeNativeFeatures? native,
  ReminderPlatform? reminders,
  PendingHandoverSecretStore? handoverSecrets,
  ProgressPhotoFolders? photos,
  CapturePlatform? capture,
  PendingRemovalPlatform? removals,
}) =>
    MobileAuthController(
        capture: capture,
        handoverSecrets: handoverSecrets,
        passkeys: passkeys ?? _FakePasskeys(),
        health: health,
        configuration: MobileAppConfiguration(
          api: Uri.parse('https://api.example.test'),
        ),
        apiFactory: apiFactory.call,
        secureSessions: secure,
        nativeFeatures: native ?? _FakeNativeFeatures(),
        accountDatabaseFactory: (accountId) async => databases.putIfAbsent(
          accountId,
          () => LocalDatabase(NativeDatabase.memory()),
        ),
        installationDatabaseFactory:
            installation ?? () async => LocalDatabase(NativeDatabase.memory()),
        // Wie auf dem Gerät: nur die Datenbank dieses Kontos verschwindet.
        accountDatabaseDeleter:
            deleter ?? (accountId) async => databases.remove(accountId),
      )
      ..reminderPlatform = reminders ?? FakeReminderPlatform()
      ..pendingRemovalPlatform = removals ?? _MemoryPendingRemovals()
      // Ohne Angabe ein Ordner, den es nicht gibt: keine Fotos.
      ..photoFolders =
          photos ??
          ProgressPhotoFolders(
            writer: _PhotoWriter(),
            root: () async => Directory('/gainer-test-without-photos'),
          );

class _PhotoWriter implements ProgressPhotoWriter {
  @override
  Future<void> write(Uint8List bytes, String path) =>
      File(path).writeAsBytes(bytes);
}

/// Kamera, die erst auslöst, wenn der Test es will.
class _PendingCapture implements CapturePlatform {
  final shot = Completer<CapturedImage?>();

  @override
  Future<CapturedImage?> capturePhoto() => shot.future;

  @override
  Future<CapturedImage?> chooseImage() async => null;

  @override
  Future<String?> scanBarcode() async => null;
}

/// Kein offener Gerätewechsel; ohne ihn lädt „Sync & Gerät“ nicht.
class _NoPendingHandover implements PendingHandoverSecretStore {
  @override
  Future<Uint8List?> read({
    required String apiOrigin,
    required String accountId,
  }) async => null;

  @override
  Future<void> write({
    required String apiOrigin,
    required String accountId,
    required Uint8List record,
  }) async {}

  @override
  Future<void> clear({
    required String apiOrigin,
    required String accountId,
  }) async {}
}

/// Löschaufträge im Schlüsselbund; [broken] lehnt Schreiben ab.
class _MemoryPendingRemovals implements PendingRemovalPlatform {
  final ids = <String>{};
  bool broken = false;
  bool unreadable = false;

  @override
  Future<List<String>> readPendingRemovals() async =>
      unreadable ? throw StateError('Schlüsselbund gesperrt') : ids.toList();

  @override
  Future<void> addPendingRemoval(String accountId) async {
    if (broken) throw StateError('Schlüsselbund gesperrt');
    ids.add(accountId);
  }

  @override
  Future<void> removePendingRemoval(String accountId) async {
    if (broken) throw StateError('Schlüsselbund gesperrt');
    ids.remove(accountId);
  }
}

class _MemorySecureSession implements SecureSessionPlatform {
  Uint8List? value;
  bool unreadable = false;

  @override
  Future<void> clearCheckpoint(String apiOrigin) async => value = null;

  @override
  Future<Uint8List?> readCheckpoint(String apiOrigin) async =>
      unreadable ? throw StateError('Schlüsselbund gesperrt') : value;

  @override
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint) async =>
      value = Uint8List.fromList(checkpoint);
}

class _FakeNativeFeatures extends PigeonNativeFeaturesPlatform {
  final cleared = <int>[];

  /// Vorgemerkter Einstieg aus Widget oder Kurzbefehl.
  bool routePending = true;
  final todayGenerations = <int>[];
  final todaySnapshots = <TodayWidgetSnapshot>[];
  String? _monitoring;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<HeartRateStatus> readStatus(int afterSequence) async =>
      HeartRateStatus(monitoringSessionId: _monitoring);

  @override
  Future<void> startMonitoring(HeartRateMonitoringConfig config) async =>
      _monitoring = config.sessionId;

  @override
  Future<void> stopMonitoring(String sessionId) async => _monitoring = null;

  @override
  Future<void> publishToday(
    TodayWidgetSnapshot snapshot, {
    required int generation,
    required DateTime updatedAtUtc,
  }) async {
    todayGenerations.add(generation);
    todaySnapshots.add(snapshot);
  }

  @override
  Future<void> publish(NeutralExtensionSnapshot snapshot) async {}

  @override
  Future<void> clear({required int minimumGeneration}) async {
    cleared.add(minimumGeneration);
    routePending = false;
  }

  @override
  Future<void> clearWithoutSession({required int minimumGeneration}) async =>
      cleared.add(minimumGeneration);

  @override
  Future<void> endAll() async {}
}

class _FakeApiFactory {
  _FakeApiFactory({this.rejectPassword = false});

  final bool rejectPassword;
  bool offline = false;

  /// Thrown by `getSession` when set, e.g. a 503 or a captive-portal body.
  Object? sessionError;

  /// Grund, mit dem der Server den Refresh ablehnt; `getSession` liefert
  /// dann null wie nach einem abgelehnten Refresh.
  SessionRejection? refreshRejection;
  int sessionRequests = 0;

  /// Thrown by `pullChanges` when set: the pull never completes.
  Object? pullError;

  /// Erste Seite eines Pulls; danach gilt [pullError].
  SyncPullResponse? firstPullPage;

  /// Hält `pullChanges` an, bis der Test die Antwort freigibt.
  Future<void>? pullGate;

  /// Thrown by `pushMutation` when set; without it no test pushes.
  Object? pushError;
  final Map<String, ApiSession> sessions = {
    _accountA: const ApiSession(
      userId: _accountA,
      email: 'a@example.test',
      isAccountOperator: false,
    ),
    _accountB: const ApiSession(
      userId: _accountB,
      email: 'b@example.test',
      isAccountOperator: false,
    ),
  };
  ApiSession? activeSession;
  final loginDeviceNames = <String?>[];

  /// Ein älterer Server antwortet auf die Annahme nur mit 204.
  bool acceptStartsSession = true;

  /// Nach der Annahme scheitert die Bestätigung der neuen Session.
  bool failSessionAfterAccept = false;

  /// Fehler, mit dem der Server die Annahme ablehnt; danach null.
  Object? acceptError;
  final acceptRequests = <ApiAcceptInvitationRequest>[];
  bool rejectLogoutAll = false;
  int logoutAllCalls = 0;

  /// `takeOverWriting` jeder Sync-Registrierung; nur eine Übernahme macht
  /// das Gerät zum Schreibgerät.
  final syncRegistrations = <bool>[];
  Completer<void>? registrationGate;
  Completer<void>? registrationEntered;

  /// Gesundheits-Einwilligung am Server; ohne sie lehnt er Fach-Anfragen
  /// mit `health_consent_required` ab.
  bool healthConsentGranted = true;
  int healthConsentGets = 0;
  final healthConsentGrants = <int>[];

  /// Fehler für Widerruf bzw. Löschanfrage; sonst sperrt der Server das
  /// Konto und lehnt jeden Refresh mit `account_deactivated` ab.
  Object? lockError;
  final lockRequests = <String>[];
  int deletionCount = 0;
  int deletionCountRequests = 0;

  ApiClient call(ApiConfiguration configuration) =>
      _FakeApiClient(configuration: configuration, factory: this);
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient({required super.configuration, required this.factory});

  final _FakeApiFactory factory;

  @override
  void clearTokens() => factory.activeSession = null;

  @override
  Future<ApiTokenResponse> login(ApiLoginRequest request) async {
    if (factory.rejectPassword || request.password != 'password') {
      throw const ApiException(
        statusCode: 401,
        code: 'invalid_credentials',
        message: 'invalid credentials',
      );
    }
    final id = request.email == 'b@example.test' ? _accountB : _accountA;
    factory.activeSession = factory.sessions[id];
    factory.loginDeviceNames.add(request.deviceName);
    return const ApiTokenResponse(
      accessToken: 'access',
      expiresIn: 900,
      refreshToken: 'refresh',
    );
  }

  /// Die Einladung gilt für Konto B.
  @override
  Future<ApiTokenResponse?> acceptInvitation(
    ApiAcceptInvitationRequest request,
  ) async {
    factory.acceptRequests.add(request);
    if (factory.acceptError case final error?) {
      factory.acceptError = null;
      throw error;
    }
    if (!factory.acceptStartsSession || !request.startSession) return null;
    factory.activeSession = factory.sessions[_accountB];
    if (factory.failSessionAfterAccept) {
      factory.sessionError = const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'offline',
      );
    }
    return const ApiTokenResponse(
      accessToken: 'access',
      expiresIn: 900,
      refreshToken: 'refresh',
    );
  }

  /// Wie der Server: Ohne Admin-Rolle antwortet die Kontoverwaltung mit 403.
  @override
  Future<List<ApiAccountSummary>> listAccounts() async {
    if (factory.activeSession?.isAccountOperator != true) {
      throw const ApiException(
        statusCode: 403,
        code: 'forbidden',
        message: 'forbidden',
      );
    }
    return const [];
  }

  @override
  Future<ApiSession?> getSession() async {
    factory.sessionRequests++;
    final error = factory.sessionError;
    if (error != null) throw error;
    if (factory.offline) {
      throw const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'offline',
      );
    }
    if (factory.refreshRejection != null) return null;
    return factory.activeSession;
  }

  @override
  SessionRejection? get sessionRejection => factory.refreshRejection;

  @override
  Future<SyncClientRegistrationResponse> registerSyncClient(
    SyncClientRegistrationRequest request, {
    required String expectedAccountId,
  }) async {
    factory.syncRegistrations.add(request.takeOverWriting);
    final gate = factory.registrationGate;
    if (gate != null) {
      final entered = factory.registrationEntered;
      if (entered != null && !entered.isCompleted) entered.complete();
      await gate.future;
    }
    final now = DateTime.utc(2026, 10, 12, 10);
    return SyncClientRegistrationResponse(
      clientId: request.clientId,
      displayName: request.displayName,
      protocolVersion: request.protocolVersion,
      isActiveWriter: request.takeOverWriting,
      registeredAtUtc: now,
      lastSeenAtUtc: now,
    );
  }

  @override
  Future<ApiHealthConsent> getHealthConsent() async {
    factory.healthConsentGets++;
    return _healthConsent;
  }

  @override
  Future<ApiHealthConsent> grantHealthConsent(int version) async {
    factory.healthConsentGrants.add(version);
    factory.healthConsentGranted = true;
    return _healthConsent;
  }

  ApiHealthConsent get _healthConsent => ApiHealthConsent(
    granted: factory.healthConsentGranted,
    currentVersion: 1,
    version: factory.healthConsentGranted ? 1 : null,
  );

  @override
  Future<void> revokeHealthConsent() => _lock('revoke');

  @override
  Future<void> requestAccountDeletion() => _lock('deletion');

  Future<void> _lock(String kind) async {
    factory.lockRequests.add(kind);
    if (factory.lockError case final error?) throw error;
    factory.refreshRejection = SessionRejection.accountDeactivated;
  }

  @override
  Future<int> countDeletionRequests() async {
    factory.deletionCountRequests++;
    if (factory.activeSession?.isAccountOperator != true) {
      throw const ApiException(
        statusCode: 403,
        code: 'forbidden',
        message: 'forbidden',
      );
    }
    return factory.deletionCount;
  }

  @override
  Future<SyncPullResponse> pullChanges({
    required int after,
    required String expectedAccountId,
    int limit = 200,
    int? protocolVersion,
  }) async {
    await factory.pullGate;
    if (factory.firstPullPage case final page? when after < page.nextCursor) {
      return page;
    }
    return switch (factory.pullError) {
      final error? => throw error,
      null => _emptyPull(after, protocolVersion),
    };
  }

  @override
  Future<SyncMutationResponse> pushMutation({
    required String mutationId,
    required SyncMutationRequest mutation,
    required String expectedAccountId,
  }) async => throw factory.pushError ?? StateError('No push expected.');

  SyncPullResponse _emptyPull(int after, int? protocolVersion) =>
      SyncPullResponse(
        protocolVersion: protocolVersion ?? nativeSyncProtocolVersion,
        nextCursor: after,
        hasMore: false,
        batches: const [],
      );

  @override
  Uint8List createSecureCheckpoint(ApiSession session) =>
      Uint8List.fromList(session.userId.codeUnits);

  @override
  ApiSessionCheckpoint restoreSecureCheckpoint(Uint8List bytes) {
    final userId = String.fromCharCodes(bytes);
    final session = factory.sessions[userId];
    if (session == null) throw const FormatException('unknown user');
    factory.activeSession = session;
    return ApiSessionCheckpoint(userId: userId, email: session.email);
  }

  @override
  Future<void> logout() async => factory.activeSession = null;

  @override
  Future<void> logoutAll() async {
    factory.logoutAllCalls++;
    if (factory.rejectLogoutAll) {
      throw const ApiException(
        statusCode: 503,
        code: 'unavailable',
        message: 'unavailable',
      );
    }
    factory.activeSession = null;
  }

  @override
  Future<ApiPasskeyOptions> passkeyRequestOptions() async {
    if (factory.offline) {
      throw const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'offline',
      );
    }
    return const ApiPasskeyOptions(
      optionsJson: '{"challenge":"AQID","rpId":"gainer.markfort.xyz"}',
      state: 'state',
    );
  }

  @override
  Future<ApiTokenResponse> loginWithPasskey({
    required String credentialJson,
    required String state,
    String? deviceName,
  }) async {
    if (factory.rejectPassword) {
      throw const ApiException(
        statusCode: 401,
        code: 'invalid_passkey',
        message: 'invalid passkey',
      );
    }
    factory.activeSession = factory.sessions[_accountB];
    factory.loginDeviceNames.add(deviceName);
    return const ApiTokenResponse(
      accessToken: 'access',
      expiresIn: 900,
      refreshToken: 'refresh',
    );
  }
}

class _FakePasskeys implements PasskeyPlatform {
  bool cancel = false;
  int assertions = 0;

  @override
  Future<PlatformPasskeyRegistration?> createPasskey({
    required String relyingPartyId,
    required Uint8List challenge,
    required Uint8List userId,
    required String userName,
  }) async => null;

  @override
  Future<PlatformPasskeyAssertion?> assertPasskey({
    required String relyingPartyId,
    required Uint8List challenge,
  }) async {
    assertions++;
    if (cancel) return null;
    return PlatformPasskeyAssertion(
      credentialId: Uint8List.fromList([1]),
      clientDataJson: Uint8List.fromList([2]),
      authenticatorData: Uint8List.fromList([3]),
      signature: Uint8List.fromList([4]),
      userHandle: Uint8List.fromList([5]),
    );
  }
}

const _lockedMessage = 'Dieses Konto ist gesperrt.';
const _deletedMessage =
    'Dieses Konto wurde gelöscht. Die Daten auf diesem Gerät wurden entfernt.';

/// Wartet auf Arbeit mit echten Dateien.
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(done(), isTrue);
}

void _accountRejectionTests() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('gainer-auth-'));
  tearDown(() => temp.deleteSync(recursive: true));

  /// Installationsdatenbank, die wie auf dem Gerät einen Neustart übersteht.
  Future<LocalDatabase> Function() installation() =>
      () async => LocalDatabase(
        NativeDatabase(File('${temp.path}/installation.sqlite')),
      );

  /// Wie [installation]; [trigger] lehnt bis zum nächsten Start ohne ihn die
  /// genannten Schreibzugriffe auf die Merker ab.
  Future<LocalDatabase> Function() installationWith([String? trigger]) =>
      () async {
        final database = await installation()();
        await database.customStatement('DROP TRIGGER IF EXISTS broken');
        if (trigger != null) {
          await database.customStatement(
            'CREATE TRIGGER broken $trigger '
            "BEGIN SELECT RAISE(ABORT, 'voll'); END",
          );
        }
        return database;
      };

  /// Meldet B und danach A an und beendet die App mit dem Checkpoint von A.
  /// Beide Konten haben danach lokale Daten auf dem Gerät.
  Future<void> leaveTwoAccounts(
    _MemorySecureSession secure,
    Map<String, LocalDatabase> databases,
    _FakeApiFactory apiFactory,
  ) async {
    final first = _controller(
      secure: secure,
      databases: databases,
      apiFactory: apiFactory,
    );
    await first.initialize();
    await first.login('b@example.test', 'password');
    await first.login('a@example.test', 'password');
    final checkpoint = secure.value;
    await first.logout();
    secure.value = checkpoint;
    first.dispose();
  }

  test('account_deleted during use removes only this account\'s data', () async {
    final secure = _MemorySecureSession();
    final databases = <String, LocalDatabase>{};
    final controller = _controller(
      secure: secure,
      databases: databases,
      apiFactory: _FakeApiFactory(),
    );
    try {
      await controller.initialize();
      await controller.login('b@example.test', 'password');
      await controller.login('a@example.test', 'password');
      expect(databases.keys, {_accountA, _accountB});

      controller.account!.api.onSessionRejected!(
        SessionRejection.accountDeleted,
      );
      // Das Schließen wartet auf den Fotoordner, also auf echte Dateizugriffe.
      await _until(() => controller.errorMessage != null);

      expect(controller.state, MobileAuthState.signedOut);
      expect(controller.account, isNull);
      expect(controller.errorMessage, _deletedMessage);
      expect(secure.value, isNull);
      expect(databases.keys, {_accountB});
    } finally {
      controller.dispose();
    }
  });

  test(
    'account_deleted at startup removes only this account\'s data',
    () async {
      final secure = _MemorySecureSession();
      final databases = <String, LocalDatabase>{};
      final apiFactory = _FakeApiFactory();
      await leaveTwoAccounts(secure, databases, apiFactory);
      apiFactory.refreshRejection = SessionRejection.accountDeleted;
      final controller = _controller(
        secure: secure,
        databases: databases,
        apiFactory: apiFactory,
      );
      try {
        await controller.initialize();

        expect(controller.state, MobileAuthState.signedOut);
        expect(controller.account, isNull);
        expect(controller.errorMessage, _deletedMessage);
        expect(secure.value, isNull);
        expect(databases.keys, {_accountB});
      } finally {
        controller.dispose();
      }
    },
  );

  test(
    'a failed removal keeps the checkpoint so the next start retries',
    () async {
      final secure = _MemorySecureSession();
      final apiFactory = _FakeApiFactory()
        ..refreshRejection = SessionRejection.accountDeleted;
      secure.value = Uint8List.fromList(_accountA.codeUnits);
      final controller = MobileAuthController(
        configuration: MobileAppConfiguration(
          api: Uri.parse('https://api.example.test'),
        ),
        apiFactory: apiFactory.call,
        secureSessions: secure,
        nativeFeatures: _FakeNativeFeatures(),
        passkeys: _FakePasskeys(),
        accountDatabaseFactory: (_) async =>
            LocalDatabase(NativeDatabase.memory()),
        installationDatabaseFactory: () async =>
            LocalDatabase(NativeDatabase.memory()),
        accountDatabaseDeleter: (_) async =>
            throw const FileSystemException('busy'),
      )..photoFolders = ProgressPhotoFolders(root: () async => temp);
      try {
        await controller.initialize();

        expect(controller.state, MobileAuthState.signedOut);
        expect(controller.errorMessage, 'Dieses Konto wurde gelöscht.');
        expect(secure.value, isNotNull);
      } finally {
        controller.dispose();
      }
    },
  );

  group('Fortschrittsfotos', () {
    ProgressPhotoFolders folders([Future<Directory> Function()? root]) =>
        ProgressPhotoFolders(
          writer: _PhotoWriter(),
          root: root ?? () async => temp,
        );
    Future<int> count(String accountId) async =>
        (await folders().storeFor(accountId).list()).length;
    Future<void> put(String accountId) => folders()
        .storeFor(accountId)
        .save('2026-12-12', ProgressPhotoPose.front, Uint8List(1));

    test('gehören dem Konto, und nur die Löschung entfernt sie', () async {
      final databases = <String, LocalDatabase>{};
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: databases,
        apiFactory: _FakeApiFactory(),
        photos: folders(),
      );
      try {
        await put(_accountA);
        await controller.initialize();
        await controller.login('b@example.test', 'password');
        final photosOfB = controller.account!.bodyViewModel.photos!;
        await photosOfB.load();
        expect(photosOfB.photos, isEmpty);
        await put(_accountB);
        await controller.logout();
        expect(await count(_accountB), 1);

        await controller.login('a@example.test', 'password');
        final photosOfA = controller.account!.bodyViewModel.photos!;
        await photosOfA.load();
        expect(photosOfA.photos, hasLength(1));

        controller.account!.api.onSessionRejected!(
          SessionRejection.accountDeleted,
        );
        await _until(() => controller.errorMessage == _deletedMessage);
        expect(await count(_accountA), 0);
        expect(await count(_accountB), 1);
      } finally {
        controller.dispose();
      }
    });

    test('scheitert ihre Löschung, bleibt der Checkpoint für den nächsten '
        'Start', () async {
      final secure = _MemorySecureSession();
      final databases = <String, LocalDatabase>{};
      final apiFactory = _FakeApiFactory();
      await leaveTwoAccounts(secure, databases, apiFactory);
      await put(_accountA);
      apiFactory.refreshRejection = SessionRejection.accountDeleted;
      for (final busy in [true, false]) {
        final controller = _controller(
          secure: secure,
          databases: databases,
          apiFactory: apiFactory,
          photos: folders(
            () async => busy ? throw const FileSystemException('busy') : temp,
          ),
        );
        await controller.initialize();
        expect(controller.state, MobileAuthState.signedOut);
        expect(secure.value, busy ? isNotNull : isNull);
        expect(await count(_accountA), busy ? 1 : 0);
        controller.dispose();
      }
    });

    // Eine Anmeldung ersetzt den Checkpoint, auch eine gescheiterte.
    for (final (name, email, password) in [
      ('gescheiterter Anmeldung', 'a@example.test', 'falsch'),
      ('Anmeldung mit einem anderen Konto', 'b@example.test', 'password'),
    ]) {
      test('scheitert ihre Löschung, holt der nächste Start sie auch nach '
          '$name nach', () async {
        final secure = _MemorySecureSession();
        final databases = <String, LocalDatabase>{};
        await leaveTwoAccounts(secure, databases, _FakeApiFactory());
        await put(_accountA);
        await put(_accountB);

        final apiFactory = _FakeApiFactory(rejectPassword: password == 'falsch')
          ..refreshRejection = SessionRejection.accountDeleted;
        final first = _controller(
          secure: secure,
          databases: databases,
          apiFactory: apiFactory,
          installation: installation(),
          photos: folders(() async => throw const FileSystemException('busy')),
        );
        await first.initialize();
        expect(databases.keys, contains(_accountA));
        apiFactory.refreshRejection = null;
        // Die Attrappe von B ist seit dem Abmelden geschlossen.
        databases.remove(_accountB);
        await first.login(email, password);
        expect(
          first.account?.session.userId,
          password == 'falsch' ? null : _accountB,
        );
        first.dispose();

        final next = _controller(
          secure: secure,
          databases: databases,
          apiFactory: _FakeApiFactory(),
          installation: installation(),
          photos: folders(),
        );
        await next.initialize();
        expect(await count(_accountA), 0);
        expect(databases.keys, isNot(contains(_accountA)));
        expect(await count(_accountB), 1);
        next.dispose();
      });
    }

    group('Löschauftrag', () {
      const noMarker =
          'BEFORE INSERT ON installation_metadata '
          "WHEN NEW.key LIKE 'remove-account:%'";
      const markerStays =
          'BEFORE DELETE ON installation_metadata '
          "WHEN OLD.key LIKE 'remove-account:%'";
      const noLock =
          'BEFORE INSERT ON installation_metadata '
          "WHEN NEW.key = 'locked-account-id'";
      const cleanupPending = 'Dieses Konto wurde gelöscht.';

      final ways =
          <String, (String?, Future<void> Function(MobileAuthController))>{
            'gescheiterter Anmeldung': (
              null,
              (controller) => controller.login('a@example.test', 'falsch'),
            ),
            'Kontowechsel': (
              _accountB,
              (controller) => controller.login('b@example.test', 'password'),
            ),
            'Passkey-Anmeldung': (
              _accountB,
              (controller) => controller.loginWithPasskey(),
            ),
            'angenommener Einladung': (
              _accountB,
              (controller) =>
                  controller.acceptInvitation('invite-token', 'new-password'),
            ),
          };

      late _MemorySecureSession secure;
      late _MemoryPendingRemovals removals;
      late Map<String, LocalDatabase> databases;
      late _FakeApiFactory apiFactory;

      /// Startet die App; [busy] sperrt den Fotoordner.
      Future<MobileAuthController> start({
        String? trigger,
        bool busy = false,
      }) async {
        // Die Attrappe von B ist seit dem Beenden geschlossen.
        databases.remove(_accountB);
        final controller = _controller(
          secure: secure,
          databases: databases,
          apiFactory: apiFactory,
          installation: installationWith(trigger),
          removals: removals,
          photos: folders(
            () async => busy ? throw const FileSystemException('busy') : temp,
          ),
        );
        await controller.initialize();
        return controller;
      }

      /// Startet mit gelöschtem A, dessen Daten sich nicht entfernen lassen.
      Future<MobileAuthController> startWithFailedRemoval([
        String? trigger,
      ]) async {
        apiFactory.refreshRejection = SessionRejection.accountDeleted;
        final controller = await start(trigger: trigger, busy: true);
        expect(controller.errorMessage, cleanupPending);
        expect(await count(_accountA), 1);
        return controller;
      }

      setUp(() async {
        secure = _MemorySecureSession();
        removals = _MemoryPendingRemovals();
        databases = {};
        apiFactory = _FakeApiFactory();
        await leaveTwoAccounts(secure, databases, apiFactory);
        await put(_accountA);
        await put(_accountB);
      });

      for (final MapEntry(key: name, value: (accountId, signIn))
          in ways.entries) {
        test('übersteht ohne Merker in der Datenbank einen Neustart nach '
            '$name', () async {
          final first = await startWithFailedRemoval(noMarker);
          apiFactory.refreshRejection = null;
          databases.remove(_accountB);
          await signIn(first);
          expect(first.account?.session.userId, accountId);
          first.dispose();

          final next = await start();
          expect(await count(_accountA), 0);
          expect(databases.keys, isNot(contains(_accountA)));
          expect(await count(_accountB), 1);
          expect(removals.ids, isEmpty);
          next.dispose();
        });

        test('nirgends vermerkt, hält den Checkpoint bei $name', () async {
          removals.broken = true;
          final first = await startWithFailedRemoval(noMarker);
          apiFactory.refreshRejection = null;
          await signIn(first);
          expect(first.account, isNull);
          expect(first.errorMessage, isNotNull);
          expect(secure.value, _accountA.codeUnits);
          expect(apiFactory.acceptRequests, isEmpty);

          // Nimmt der Schlüsselbund den Auftrag an, geht die Anmeldung.
          removals.broken = false;
          databases.remove(_accountB);
          await signIn(first);
          expect(first.account?.session.userId, accountId);
          first.dispose();

          (await start()).dispose();
          expect(await count(_accountA), 0);
          expect(await count(_accountB), 1);
        });
      }

      test('eines wieder bestätigten Kontos entfernt nichts', () async {
        (await startWithFailedRemoval()).dispose();
        apiFactory.refreshRejection = null;
        // Der Merker bleibt trotz Bestätigung stehen, auch beim Neustart.
        for (final trigger in [markerStays, markerStays, null]) {
          databases.remove(_accountA);
          final controller = await start(trigger: trigger);
          await controller.login('a@example.test', 'password');
          expect(await count(_accountA), 1);
          controller.dispose();
        }
        databases.remove(_accountA);
        final confirmed = await start();
        expect(confirmed.account?.session.userId, _accountA);
        expect(await count(_accountA), 1);
        confirmed.dispose();
      });

      test('hält das Konto ohne Verbindung geschlossen, auch ohne '
          'Sperrmerker', () async {
        (await startWithFailedRemoval(noLock)).dispose();
        apiFactory
          ..refreshRejection = null
          ..offline = true;
        final offline = await start();
        expect(offline.account, isNull);
        expect(offline.state, MobileAuthState.signedOut);
        expect(offline.errorMessage, cleanupPending);
        expect(await count(_accountA), 1);
        offline.dispose();

        apiFactory
          ..offline = false
          ..refreshRejection = SessionRejection.accountDeleted;
        final online = await start();
        expect(online.errorMessage, _deletedMessage);
        expect(await count(_accountA), 0);
        expect(await count(_accountB), 1);
        online.dispose();
      });

      test('hält das Konto ohne Verbindung geschlossen, wenn sein Ort nicht '
          'lesbar ist', () async {
        // Weder Sperrmerker noch Auftrag stehen in der Datenbank.
        (await startWithFailedRemoval('$noMarker OR NEW.key NOT NULL'))
            .dispose();
        expect(removals.ids, {_accountA});
        apiFactory
          ..refreshRejection = null
          ..offline = true;
        removals.unreadable = true;
        // Eine offene Datenbank, damit nur der Auftrag das Öffnen verhindert.
        databases.remove(_accountA);
        final offline = await start();
        expect(offline.account, isNull);
        expect(offline.state, MobileAuthState.signedOut);
        expect(secure.value, _accountA.codeUnits);
        offline.dispose();
      });

      test('läuft im selben Start, wenn der Server das Konto nicht mehr '
          'kennt', () async {
        (await startWithFailedRemoval()).dispose();
        // Das Löschsignal ist abgelaufen; der Server lehnt nur das Token ab.
        apiFactory.refreshRejection = SessionRejection.expired;
        (await start()).dispose();
        expect(secure.value, isNull);
        expect(await count(_accountA), 0);
        expect(await count(_accountB), 1);
      });

      test('wartet, solange der Checkpoint nicht lesbar ist', () async {
        (await startWithFailedRemoval()).dispose();
        secure.unreadable = true;
        (await start()).dispose();
        expect(await count(_accountA), 1);

        // Ohne Checkpoint gilt keine Ausnahme.
        secure
          ..unreadable = false
          ..value = null;
        (await start()).dispose();
        expect(await count(_accountA), 0);
      });
    });

    test('löst die Kamera erst nach der Löschung aus, entsteht kein '
        'Foto', () async {
      final capture = _PendingCapture();
      final controller = _controller(
        secure: _MemorySecureSession(),
        databases: {},
        apiFactory: _FakeApiFactory(),
        photos: folders(),
        capture: capture,
      );
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        final photos = controller.account!.bodyViewModel.photos!;
        final picking = photos.pick(ProgressPhotoSource.camera);
        controller.account!.api.onSessionRejected!(
          SessionRejection.accountDeleted,
        );
        await _until(() => controller.errorMessage == _deletedMessage);
        capture.shot.complete(
          CapturedImage(bytes: Uint8List(1), mimeType: 'image/jpeg'),
        );
        final problem = await photos.save(
          (await picking).bytes!,
          localDate: '2026-12-12',
          pose: ProgressPhotoPose.front,
        );
        expect(problem, isNotNull);
        expect(await count(_accountA), 0);
      } finally {
        controller.dispose();
      }
    });
  });

  test('account_deactivated during use keeps checkpoint and local data', () async {
    final secure = _MemorySecureSession();
    final databases = <String, LocalDatabase>{};
    final controller = _controller(
      secure: secure,
      databases: databases,
      apiFactory: _FakeApiFactory(),
    );
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');

      controller.account!.api.onSessionRejected!(
        SessionRejection.accountDeactivated,
      );
      // Das Schließen wartet auf den Fotoordner, also auf echte Dateizugriffe.
      await _until(() => controller.errorMessage != null);

      expect(controller.state, MobileAuthState.signedOut);
      expect(controller.account, isNull);
      expect(controller.errorMessage, _lockedMessage);
      expect(secure.value, isNotNull);
      expect(databases.keys, {_accountA});
    } finally {
      controller.dispose();
    }
  });

  test('a locked account retries on every start, stays closed offline and '
      'is cleaned up once deleted', () async {
    final secure = _MemorySecureSession();
    final databases = <String, LocalDatabase>{};
    final apiFactory = _FakeApiFactory();
    await leaveTwoAccounts(secure, databases, apiFactory);
    apiFactory.refreshRejection = SessionRejection.accountDeactivated;

    Future<MobileAuthController> start() async {
      final controller = _controller(
        secure: secure,
        databases: databases,
        apiFactory: apiFactory,
        installation: installation(),
      );
      await controller.initialize();
      return controller;
    }

    final locked = await start();
    expect(locked.state, MobileAuthState.signedOut);
    expect(locked.account, isNull);
    expect(locked.errorMessage, _lockedMessage);
    expect(secure.value, isNotNull);
    locked.dispose();

    final requestsBefore = apiFactory.sessionRequests;
    final again = await start();
    expect(apiFactory.sessionRequests, requestsBefore + 1);
    expect(again.errorMessage, _lockedMessage);
    again.dispose();

    // Ohne Verbindung öffnet das gesperrte Konto nicht offline.
    apiFactory
      ..refreshRejection = null
      ..offline = true;
    final offline = await start();
    expect(offline.state, MobileAuthState.signedOut);
    expect(offline.account, isNull);
    expect(offline.errorMessage, _lockedMessage);
    expect(secure.value, isNotNull);
    offline.dispose();

    apiFactory
      ..offline = false
      ..refreshRejection = SessionRejection.accountDeleted;
    final deleted = await start();
    expect(deleted.errorMessage, _deletedMessage);
    expect(secure.value, isNull);
    expect(databases.keys, {_accountB});
    deleted.dispose();
  });

  test('a deleted account whose removal failed stays closed offline', () async {
    final secure = _MemorySecureSession();
    final apiFactory = _FakeApiFactory();
    await leaveTwoAccounts(secure, <String, LocalDatabase>{}, apiFactory);
    final installationFactory = installation();
    // Ein normaler Start macht das Konto in dieser Installation bekannt.
    final known = _controller(
      secure: secure,
      databases: <String, LocalDatabase>{},
      apiFactory: apiFactory,
      installation: installationFactory,
    );
    await known.initialize();
    expect(known.state, MobileAuthState.signedIn);
    final checkpoint = secure.value;
    await known.logout();
    secure.value = checkpoint;
    known.dispose();
    apiFactory.refreshRejection = SessionRejection.accountDeleted;

    final failed = _controller(
      secure: secure,
      databases: <String, LocalDatabase>{},
      apiFactory: apiFactory,
      installation: installationFactory,
      deleter: (_) async => throw const FileSystemException('busy'),
    );
    await failed.initialize();
    expect(failed.errorMessage, 'Dieses Konto wurde gelöscht.');
    expect(secure.value, isNotNull);
    failed.dispose();

    apiFactory
      ..refreshRejection = null
      ..offline = true;
    final offline = _controller(
      secure: secure,
      databases: <String, LocalDatabase>{},
      apiFactory: apiFactory,
      installation: installationFactory,
    );
    await offline.initialize();
    expect(offline.state, MobileAuthState.signedOut);
    expect(offline.account, isNull);
    offline.dispose();
  });

  test('a reactivated account opens again, also offline later', () async {
    final secure = _MemorySecureSession();
    final apiFactory = _FakeApiFactory();
    await leaveTwoAccounts(secure, <String, LocalDatabase>{}, apiFactory);
    apiFactory.refreshRejection = SessionRejection.accountDeactivated;

    Future<MobileAuthController> start() async {
      final controller = _controller(
        secure: secure,
        databases: <String, LocalDatabase>{},
        apiFactory: apiFactory,
        installation: installation(),
      );
      await controller.initialize();
      return controller;
    }

    final locked = await start();
    expect(locked.errorMessage, _lockedMessage);
    locked.dispose();

    apiFactory.refreshRejection = null;
    final online = await start();
    expect(online.state, MobileAuthState.signedIn);
    final checkpoint = secure.value;
    await online.logout();
    secure.value = checkpoint;
    online.dispose();

    apiFactory.offline = true;
    final offline = await start();
    try {
      expect(offline.state, MobileAuthState.offlineKnownUser);
      expect(offline.errorMessage, isNull);
    } finally {
      await offline.logout();
      offline.dispose();
    }
  });

  test('a plain rejected refresh at startup still clears the checkpoint '
      'without a hint', () async {
    final secure = _MemorySecureSession();
    final databases = <String, LocalDatabase>{};
    final apiFactory = _FakeApiFactory();
    await leaveTwoAccounts(secure, databases, apiFactory);
    apiFactory.refreshRejection = SessionRejection.expired;
    final controller = _controller(
      secure: secure,
      databases: databases,
      apiFactory: apiFactory,
    );
    try {
      await controller.initialize();
      expect(controller.state, MobileAuthState.signedOut);
      expect(controller.errorMessage, isNull);
      expect(secure.value, isNull);
      expect(databases.keys, {_accountA, _accountB});
    } finally {
      controller.dispose();
    }
  });
}

void _healthConsentTests() {
  const lastAdmin = ApiException(
    statusCode: 409,
    code: 'last_account_operator',
    message: 'last admin',
  );

  Future<
    (MobileAuthController, _MemorySecureSession, Map<String, LocalDatabase>)
  >
  signedIn(_FakeApiFactory apiFactory) async {
    final secure = _MemorySecureSession();
    final databases = <String, LocalDatabase>{};
    final controller = _controller(
      secure: secure,
      databases: databases,
      apiFactory: apiFactory,
    );
    await controller.initialize();
    await controller.login('a@example.test', 'password');
    await pumpEventQueue();
    return (controller, secure, databases);
  }

  test('opening an account loads the consent state', () async {
    final apiFactory = _FakeApiFactory()..healthConsentGranted = false;
    final (controller, _, _) = await signedIn(apiFactory);
    try {
      expect(apiFactory.healthConsentGets, 1);
      expect(controller.account!.healthConsent.granted.value, isFalse);
    } finally {
      controller.dispose();
    }
  });

  test(
    'health_consent_required from any request marks consent missing',
    () async {
      final apiFactory = _FakeApiFactory();
      final (controller, _, _) = await signedIn(apiFactory);
      try {
        final consent = controller.account!.healthConsent;
        expect(consent.granted.value, isTrue);

        controller.account!.api.onHealthConsentRequired!();

        expect(consent.granted.value, isFalse);
      } finally {
        controller.dispose();
      }
    },
  );

  test('„Ablehnen“ signs out, keeps local data and explains why', () async {
    final apiFactory = _FakeApiFactory()..healthConsentGranted = false;
    final (controller, secure, databases) = await signedIn(apiFactory);
    try {
      await controller.declineHealthConsent();

      expect(controller.state, MobileAuthState.signedOut);
      expect(controller.account, isNull);
      expect(controller.errorMessage, healthConsentDeclinedMessage);
      expect(secure.value, isNull);
      expect(databases.keys, {_accountA});
    } finally {
      controller.dispose();
    }
  });

  for (final kind in ['revoke', 'deletion']) {
    Future<void> lock(MobileAuthController controller) => kind == 'revoke'
        ? controller.revokeHealthConsent()
        : controller.requestAccountDeletion();

    test('$kind closes the account like account_deactivated', () async {
      final apiFactory = _FakeApiFactory();
      final (controller, secure, databases) = await signedIn(apiFactory);
      try {
        await lock(controller);

        expect(apiFactory.lockRequests, [kind]);
        expect(controller.state, MobileAuthState.signedOut);
        expect(controller.account, isNull);
        expect(controller.errorMessage, _lockedMessage);
        // Der Checkpoint bleibt: Jeder Start fragt erneut, eine spätere
        // Löschung (`account_deleted`) entfernt die lokale Kopie.
        expect(secure.value, isNotNull);
        expect(databases.keys, {_accountA});
      } finally {
        controller.dispose();
      }
    });

    test('$kind as the only admin keeps the account open', () async {
      final apiFactory = _FakeApiFactory()..lockError = lastAdmin;
      final (controller, secure, _) = await signedIn(apiFactory);
      try {
        await expectLater(lock(controller), throwsA(lastAdmin));

        expect(controller.state, MobileAuthState.signedIn);
        expect(controller.account, isNotNull);
        expect(secure.value, isNotNull);
      } finally {
        controller.dispose();
      }
    });
  }

  test('only admins ask for waiting deletions', () async {
    final apiFactory = _FakeApiFactory()..deletionCount = 2;
    final (member, _, _) = await signedIn(apiFactory);
    try {
      await member.refreshDeletionRequests();
      expect(apiFactory.deletionCountRequests, 0);
      expect(member.account!.pendingDeletionRequests.value, 0);
    } finally {
      member.dispose();
    }

    apiFactory.sessions[_accountA] = const ApiSession(
      userId: _accountA,
      email: 'a@example.test',
      isAccountOperator: true,
    );
    final (admin, _, _) = await signedIn(apiFactory);
    try {
      // Das Öffnen des Kontos fragt bereits.
      expect(apiFactory.deletionCountRequests, 1);
      expect(admin.account!.pendingDeletionRequests.value, 2);

      apiFactory.deletionCount = 0;
      await admin.refreshDeletionRequests();
      expect(admin.account!.pendingDeletionRequests.value, 0);
    } finally {
      admin.dispose();
    }
  });
}

/// Die automatische Gewichtsübernahme hängt am Konto: erst nach einem
/// vollständigen Pull, nie nach der Abmeldung (#786).
void _healthWeightTests() {
  late FakeHealthPlatform health;
  late Map<String, LocalDatabase> databases;

  Future<LocalDatabase> installationWithWeightAccess() async {
    final database = LocalDatabase(NativeDatabase.memory());
    await database
        .into(database.installationMetadata)
        .insertOnConflictUpdate(
          InstallationMetadataCompanion.insert(
            key: 'health-weight-read-authorization-requested',
            value: 'true',
          ),
        );
    return database;
  }

  setUp(() {
    databases = {};
    health = FakeHealthPlatform()
      ..bodyMass = [
        BodyMassSample(
          uuid: 'scale-1',
          measuredAtUtc: DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          ),
          weightKilograms: 80.4,
          sourceName: 'Waage',
        ),
      ];
  });

  MobileAuthController controllerWith(_FakeApiFactory apiFactory) {
    final installation = installationWithWeightAccess();
    return _controller(
      secure: _MemorySecureSession(),
      databases: databases,
      apiFactory: apiFactory,
      installation: () => installation,
      health: health,
    );
  }

  Future<List<double>> weights(AccountScope scope) async => [
    for (final item in (await scope.bodyViewModel.repository.read()).checkIns)
      item.value.weightKg,
  ];

  test('alle Health-Funktionen des Kontos teilen eine Anfrage', () async {
    final controller = controllerWith(_FakeApiFactory());
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      final shared = scope.healthAuthorization;

      expect(scope.bodyViewModel.health!.authorization, same(shared));
      expect(scope.healthViewModel.coordinator.authorization, same(shared));
      expect(scope.healthWeight!.authorization, same(shared));
      expect(scope.cardioHealth.authorization, same(shared));
      if (scope.healthImport case final importer?) {
        expect(importer.authorization, same(shared));
      }
      if (scope.watchSession case final watch?) {
        expect(watch.authorization, same(shared));
      }
      // Der Merker einer früheren Gewichtsanfrage zählt als frühere Anfrage.
      expect(await shared.status(), HealthConnectionStatus.newTypes);
      expect(health.healthAuthorizationRequests, 0);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test(
    'Uhr und Live-Aktivität des Kontos teilen die Befehle (#1188)',
    () async {
      final controller = controllerWith(_FakeApiFactory());
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        final scope = controller.account!;
        final commands = scope.liveSetCommands!.commands;

        expect(commands.activeWorkout, same(scope.activeWorkout));
        expect(commands.training, same(scope.training));
        expect(scope.trainingLiveActivity.setCommands, same(commands));
        expect(
          scope.liveSetCommands!.liveActivity,
          same(scope.trainingLiveActivity),
        );
        if (scope.watchSession case final watch?) {
          expect(watch.setCommands, same(commands));
        }
      } finally {
        await controller.logout();
        controller.dispose();
      }
    },
  );

  test('die Auslöser eines Kontos stellen zusammen genau eine Anfrage', () async {
    final controller = controllerWith(_FakeApiFactory());
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      final gate = Completer<void>();
      health.healthAuthorizationGate = gate.future;
      const day = '2026-12-09';

      // Gleichzeitig: Check-in, Gewichtsschalter und manueller Gewichtsimport.
      final concurrent = Future.wait<Object?>([
        scope.bodyViewModel.health!.load(day),
        scope.healthWeight!.setEnabled(true),
        scope.healthViewModel.coordinator.prepareWeightReview(
          fromLocalDate: day,
          toLocalDate: day,
        ),
      ]);
      await pumpEventQueue();
      expect(health.healthAuthorizationRequests, 1);
      gate.complete();
      await concurrent;

      // Nach dem Dialog fragt kein weiterer Auslöser erneut.
      await scope.bodyViewModel.health!.load(day);
      await scope.healthWeight!.setEnabled(true);
      expect(health.healthAuthorizationRequests, 1);
      expect(
        await scope.healthAuthorization.status(),
        HealthConnectionStatus.connected,
      );
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test(
    'ohne vollständigen Pull liest und übernimmt die App kein Gewicht',
    () async {
      final apiFactory = _FakeApiFactory()
        ..pullError = const ApiException(
          statusCode: 503,
          code: 'unavailable',
          message: 'unavailable',
        );
      final controller = controllerWith(apiFactory);
      try {
        await controller.initialize();
        await controller.login('a@example.test', 'password');
        final scope = controller.account!;

        await expectLater(scope.synchronize(), throwsA(isA<ApiException>()));
        expect(await scope.healthWeight!.run(), 0);

        expect(health.bodyMassReads, isEmpty);
        expect(await weights(scope), isEmpty);
      } finally {
        await controller.logout();
        controller.dispose();
      }
    },
  );

  test('nach dem Pull übernimmt die App das Gewicht', () async {
    final controller = controllerWith(_FakeApiFactory());
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;

      final report = await scope.synchronize();
      expect(report.pullCompleted, isTrue);
      for (var i = 0; i < 50 && (await weights(scope)).isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(await weights(scope), [80.4]);
      // „Erste Schritte“ entscheidet davor: Ein neues Konto mit Waage bleibt
      // neu (#1153).
      expect(scope.firstSteps.phase.value, FirstStepsPhase.active);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('nach dem Pull übernimmt die App die Taille und lädt die Körpermaße '
      'neu', () async {
    health.waist = [
      WaistSample(
        uuid: 'tape-1',
        measuredAtUtc: DateTime.now().toUtc().subtract(
          const Duration(minutes: 1),
        ),
        centimeters: 83.4,
        sourceName: 'Maßband',
      ),
    ];
    final controller = controllerWith(_FakeApiFactory());
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      final imports = scope.measurementImports!;
      final measurements = scope.bodyViewModel.measurements;
      // Eine Warteschlange und eine Anfrage für Übernahme und Formular.
      expect(measurements.repository, same(imports.waist!.measurements));
      expect(measurements.waistHealth, same(imports.waistHealth));
      expect(imports.waist!.authorization, same(scope.healthAuthorization));
      expect(
        imports.waistHealth!.authorization,
        same(scope.healthAuthorization),
      );

      await scope.synchronize();
      for (var i = 0; i < 50 && (measurements.days ?? const []).isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(measurements.days!.single.values, {BodyMeasure.waist: 83.4});
      expect(health.healthAuthorizationRequests, 0);
      // Übernommenes schreibt die App nie nach Apple Health.
      expect(health.waistWrites, isEmpty);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('weitere Syncs derselben Vordergrundphase lesen Apple Health nicht '
      'erneut', () async {
    final controller = controllerWith(_FakeApiFactory());
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      await scope.synchronize();
      for (var i = 0; i < 50 && (await weights(scope)).isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await scope.bodyViewModel.weightImport;
      final reads = health.bodyMassReads.length;
      expect(reads, greaterThan(0));

      // Jeder Sync lädt danach den Körper-Tab neu.
      await scope.synchronize();
      await scope.synchronize();
      await scope.bodyViewModel.weightImport;

      expect(health.bodyMassReads, hasLength(reads));
      expect(await weights(scope), [80.4]);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('ein Sync, der vor dem Verlassen der App begann, zählt auch '
      'mitgenutzt nicht', () async {
    final binding = TestWidgetsFlutterBinding.instance
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final scale = health.bodyMass;
    health.bodyMass = [];
    final apiFactory = _FakeApiFactory();
    final controller = controllerWith(apiFactory);
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      await scope.synchronize();
      await pumpEventQueue();
      health.bodyMass = scale;
      final reads = health.bodyMassReads.length;

      // Der Sync-Bildschirm startet einen Lauf direkt im Repository; sein
      // Pull hängt, während der Nutzer die App verlässt.
      final gate = Completer<void>();
      apiFactory.pullGate = gate.future;
      final early = scope.sync.synchronize();
      await pumpEventQueue();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      // Nach der Rückkehr schließt sich der Konto-Sync dem alten Lauf an.
      final joined = scope.synchronize();
      await pumpEventQueue();
      apiFactory.pullGate = null;
      gate.complete();
      expect((await joined).pullCompleted, isTrue);
      await early;
      await pumpEventQueue();

      expect(health.bodyMassReads, hasLength(reads));
      expect(await weights(scope), isEmpty);

      // Erst ein Pull, der in der neuen Phase beginnt, übernimmt.
      await scope.synchronize();
      for (var i = 0; i < 50 && (await weights(scope)).isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await weights(scope), [80.4]);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('ein erster Pull, während dessen der Nutzer die App verlässt, gibt '
      'die Übernahme nicht frei', () async {
    final binding = TestWidgetsFlutterBinding.instance
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final gate = Completer<void>();
    final apiFactory = _FakeApiFactory()..pullGate = gate.future;
    final controller = controllerWith(apiFactory);
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final scope = controller.account!;
      // Der erste Sync nach dem Öffnen des Kontos hängt im Pull.
      final first = scope.synchronize();
      await pumpEventQueue();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      apiFactory.pullGate = null;
      gate.complete();
      expect((await first).pullCompleted, isTrue);
      await pumpEventQueue();

      expect(health.bodyMassReads, isEmpty);
      expect(await weights(scope), isEmpty);

      // Erst ein Pull, der nach der Rückkehr beginnt, übernimmt.
      await scope.synchronize();
      for (var i = 0; i < 50 && (await weights(scope)).isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await weights(scope), [80.4]);
    } finally {
      await controller.logout();
      controller.dispose();
    }
  });

  test('nach der Abmeldung läuft keine Gewichtsübernahme mehr', () async {
    final controller = controllerWith(_FakeApiFactory());
    try {
      await controller.initialize();
      await controller.login('a@example.test', 'password');
      final weight = controller.account!.healthWeight!;
      await controller.account!.synchronize();
      await weight.run();
      final reads = health.bodyMassReads.length;

      await controller.logout();

      expect(await weight.onPullCompleted(weight.foregroundPhase), 0);
      expect(await weight.run(), 0);
      expect(health.bodyMassReads, hasLength(reads));
    } finally {
      if (controller.state != MobileAuthState.signedOut) {
        await controller.logout();
      }
      controller.dispose();
    }
  });
}
