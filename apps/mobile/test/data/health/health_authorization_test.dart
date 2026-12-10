import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/health_activity_importer.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

/// Ein Merker, dessen Speichern scheitert.
class _BrokenFlag implements HealthImportAuthorizationFlag {
  @override
  Future<bool> wasRequested() async => false;

  @override
  Future<void> markRequested() => Future.error(StateError('db'));
}

void main() {
  late FakeHealthPlatform platform;
  late MemoryHealthImportAuthorizationFlag activity;
  late MemoryHealthImportAuthorizationFlag weight;
  late List<Object> errors;
  late HealthAuthorization authorization;

  setUp(() {
    platform = FakeHealthPlatform();
    activity = MemoryHealthImportAuthorizationFlag();
    weight = MemoryHealthImportAuthorizationFlag();
    errors = [];
    authorization = HealthAuthorization(
      platform: platform,
      activityImportRequested: activity,
      weightReadRequested: weight,
      onError: errors.add,
    );
  });

  group('request', () {
    test('fragt offene Typen einmal und setzt beide Merker', () async {
      expect(await authorization.request(), isTrue);

      expect(platform.healthAuthorizationRequests, 1);
      expect(activity.requested, isTrue);
      expect(weight.requested, isTrue);

      // Danach ist nichts mehr offen: kein zweiter Dialog.
      expect(await authorization.request(), isTrue);
      expect(platform.healthAuthorizationRequests, 1);
    });

    test('ohne offene Typen fragt es nicht, setzt die Merker aber', () async {
      platform.authorizationPending = false;

      expect(await authorization.request(), isTrue);

      expect(platform.healthAuthorizationRequests, 0);
      expect(activity.requested, isTrue);
      expect(weight.requested, isTrue);
    });

    test('ohne Apple Health fragt es nicht und setzt nichts', () async {
      platform.available = false;

      expect(await authorization.request(), isFalse);

      expect(platform.healthAuthorizationRequests, 0);
      expect(activity.requested, isFalse);
      expect(weight.requested, isFalse);
    });

    test('gleichzeitige Auslöser teilen sich einen Dialog', () async {
      final gate = Completer<void>();
      platform.healthAuthorizationGate = gate.future;

      final first = authorization.request();
      final second = authorization.request();
      await pumpEventQueue();
      gate.complete();

      expect(await Future.wait([first, second]), [isTrue, isTrue]);
      expect(platform.healthAuthorizationRequests, 1);
    });

    test('ein Fehler der Plattform geht an den Aufrufer und gibt nichts '
        'frei', () async {
      platform.healthAuthorizationError = StateError('sheet');

      await expectLater(authorization.request(), throwsStateError);

      expect(activity.requested, isFalse);
      expect(weight.requested, isFalse);
      // Der nächste Versuch fragt erneut.
      platform.healthAuthorizationError = null;
      expect(await authorization.request(), isTrue);
      expect(platform.healthAuthorizationRequests, 2);
    });

    test('ein Fehler beim Merken wird gemeldet und hält die übrigen Merker '
        'nicht auf', () async {
      authorization = HealthAuthorization(
        platform: platform,
        activityImportRequested: _BrokenFlag(),
        weightReadRequested: weight,
        onError: errors.add,
      );

      expect(await authorization.request(), isTrue);

      expect(errors.single, isStateError);
      expect(weight.requested, isTrue);
    });

    test('meldet sich nach jeder Anfrage, auch nach einem Fehler', () async {
      var notified = 0;
      authorization.addListener(() => notified++);

      await authorization.request();
      expect(notified, 1);

      platform
        ..authorizationPending = true
        ..healthAuthorizationError = StateError('sheet');
      await expectLater(authorization.request(), throwsStateError);
      expect(notified, 2);
    });
  });

  group('status', () {
    test('ohne Apple Health', () async {
      platform.available = false;
      expect(await authorization.status(), HealthConnectionStatus.unavailable);
    });

    test('noch nie gefragt', () async {
      expect(await authorization.status(), HealthConnectionStatus.notConnected);
    });

    test('nichts mehr offen heißt verbunden, auch ohne Merker', () async {
      platform.authorizationPending = false;
      expect(await authorization.status(), HealthConnectionStatus.connected);
    });

    test('ein Merker einer älteren Version und offene Typen heißen neue '
        'Daten', () async {
      weight.requested = true;
      expect(await authorization.status(), HealthConnectionStatus.newTypes);
    });

    test('liest ohne Dialog', () async {
      await authorization.status();
      expect(await authorization.pending(), isTrue);
      expect(platform.healthAuthorizationRequests, 0);
    });
  });
}
