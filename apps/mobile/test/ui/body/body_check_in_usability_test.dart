import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/check_in_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';

import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000000003';

/// Feste Uhr (morgens, fern von Mitternacht und Zeitumstellung).
final _now = DateTime(2026, 10, 14, 7, 30);

String _day(int back) {
  final date = DateTime(_now.year, _now.month, _now.day - back);
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class _Setup {
  _Setup(this.model, this.repository);

  final BodyViewModel model;
  final BodyRepository repository;
}

/// Check-in-Tab mit festen Daten; [health] hängt Apple Health an.
Future<_Setup> _pump(
  WidgetTester tester, {
  Map<int, double> checkIns = const {},
  FakeHealthPlatform? health,
}) async {
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var id = 900;
  final repository = BodyRepository(
    store: LocalSyncStore(database: database, accountId: _account),
    clock: () => _now,
    ids: () => '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
  );
  for (final MapEntry(key: back, value: kg) in checkIns.entries) {
    await repository.saveCheckIn(
      DailyCheckInInput(localDate: _day(back), weightKg: kg),
    );
  }
  final model = BodyViewModel(
    repository,
    health: switch (health) {
      final platform? => CheckInHealthCoordinator(
        platform: platform,
        accountId: _account,
        clock: () => _now,
        onError: (_) {},
      ),
      null => null,
    },
  );
  addTearDown(model.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.forBrightness(Brightness.light),
      home: BodyScreen(viewModel: model, clock: () => _now),
    ),
  );
  await tester.pumpAndSettle();
  return _Setup(model, repository);
}

Finder get _weightField => find.byKey(const ValueKey('body-checkin-weight'));

bool _weightFocused(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(of: _weightField, matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

Future<void> _openNew(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
  await tester.pumpAndSettle();
}

void main() {
  group('Gewichtsfeld beim Öffnen', () {
    testWidgets('neuer Check-in ohne Health-Gewicht: Feld hat den Fokus', (
      tester,
    ) async {
      await _pump(tester);
      await _openNew(tester);

      expect(_weightFocused(tester), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('neuer Check-in aus der Übersicht (Kalender) fokussiert auch', (
      tester,
    ) async {
      final setup = await _pump(tester);
      setup.model.requestCheckIn(_day(0));
      await tester.pumpAndSettle();

      expect(_weightFocused(tester), isTrue);
    });

    testWidgets('mit Gewicht aus Apple Health bleibt die Tastatur zu', (
      tester,
    ) async {
      await _pump(
        tester,
        health: FakeHealthPlatform()
          ..bodyMass = [
            BodyMassSample(
              uuid: 'w1',
              measuredAtUtc: DateTime(2026, 10, 14, 7).toUtc(),
              weightKilograms: 81.4,
              sourceName: 'Waage',
            ),
          ],
      );
      await _openNew(tester);

      expect(find.text('81,4'), findsOneWidget);
      expect(_weightFocused(tester), isFalse);
    });

    testWidgets('ohne Health-Gewicht fokussiert das Feld nach der Antwort', (
      tester,
    ) async {
      final gate = Completer<void>();
      await _pump(
        tester,
        health: FakeHealthPlatform()..bodyCompositionGate = gate.future,
      );
      await _openNew(tester);
      // Health antwortet noch nicht: kein Fokus.
      expect(_weightFocused(tester), isFalse);

      gate.complete();
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isTrue);
    });

    testWidgets('ein Tipp ins Sheet vor der Health-Antwort bricht ab', (
      tester,
    ) async {
      final gate = Completer<void>();
      await _pump(
        tester,
        health: FakeHealthPlatform()..bodyCompositionGate = gate.future,
      );
      await _openNew(tester);
      await tester.tap(find.byKey(const ValueKey('body-checkin-steps')));
      await tester.pump();

      gate.complete();
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isFalse);
    });

    testWidgets('Datumswechsel im Sheet fokussiert nicht', (tester) async {
      final gate = Completer<void>();
      await _pump(
        tester,
        health: FakeHealthPlatform()..bodyCompositionGate = gate.future,
      );
      await _openNew(tester);
      await tester.tap(find.byKey(const ValueKey('body-checkin-date')));
      await tester.pumpAndSettle();
      // Im aufgeklappten Kalender gestern wählen.
      await tester.tap(find.text('13').last);
      await tester.pumpAndSettle();

      gate.complete();
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isFalse);
    });

    testWidgets('Verlaufszeile und „Check-in bearbeiten“ fokussieren nicht', (
      tester,
    ) async {
      await _pump(tester, checkIns: {0: 82.4, 2: 82.9});
      await tester.tap(find.byKey(ValueKey('body-history-${_day(2)}')));
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isFalse);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('body-today-edit')));
      await tester.pumpAndSettle();
      expect(_weightFocused(tester), isFalse);
    });

    testWidgets('mit VoiceOver springt der Fokus nicht von selbst', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester);
      await _openNew(tester);

      expect(_weightFocused(tester), isFalse);
    });
  });
}
