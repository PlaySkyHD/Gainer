import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/check_in_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/body/check_in_body_composition.dart';

import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000000004';
final _day = DateTime(2026, 10, 12);
const _fatKey = ValueKey('body-checkin-body-fat');
const _leanKey = ValueKey('body-checkin-lean-mass');

/// Herkunftszeile der Waagenwerte, nicht die von Gewicht oder Schlaf.
final _compositionFromHealth = RegExp('(Körperfett|Masse) aus Apple Health');

class _Harness {
  _Harness(this.model, this.repository, this.health);

  final BodyViewModel model;
  final BodyRepository repository;
  final FakeHealthPlatform health;

  DateTime now() => DateTime(_day.year, _day.month, _day.day, 20);
}

_Harness _harness(WidgetTester tester, FakeHealthPlatform health) {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final repository = BodyRepository(
    store: LocalSyncStore(database: database, accountId: _account),
  );
  final model = BodyViewModel(
    repository,
    health: CheckInHealthCoordinator(
      platform: health,
      authorization: HealthAuthorization(platform: health),
      accountId: _account,
      clock: () => DateTime(_day.year, _day.month, _day.day, 20),
      onError: (_) {},
    ),
  );
  addTearDown(model.dispose);
  return _Harness(model, repository, health);
}

Future<void> _open(
  WidgetTester tester,
  _Harness h, {
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: GainerTheme.forBrightness(Brightness.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: BodyScreen(viewModel: h.model, clock: h.now),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, Key key) =>
    tester.widget<CupertinoTextField>(find.byKey(key)).controller!.text;

/// Klappt „Weitere Messwerte“ auf, falls Körperfett noch nicht sichtbar ist.
Future<void> _showMore(WidgetTester tester) async {
  if (find.byKey(_fatKey).evaluate().isNotEmpty) return;
  await tester.tap(find.byKey(const ValueKey('body-checkin-more')));
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, Key key, String value) async {
  if (key == _fatKey || key == _leanKey) await _showMore(tester);
  await tester.enterText(find.byKey(key), value);
  await tester.pump();
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
  await tester.pumpAndSettle();
}

FakeHealthPlatform _health({double? fat, double? lean, double weight = 80}) {
  BodyCompositionSample sample(double value) => BodyCompositionSample(
    measuredAtUtc: DateTime(_day.year, _day.month, _day.day, 7).toUtc(),
    value: value,
  );
  return FakeHealthPlatform()
    ..bodyMass = [
      BodyMassSample(
        uuid: 'w',
        measuredAtUtc: DateTime(_day.year, _day.month, _day.day, 7).toUtc(),
        weightKilograms: weight,
        sourceName: 'Waage',
      ),
    ]
    ..bodyFat = fat == null ? const [] : [sample(fat)]
    ..leanBodyMass = lean == null ? const [] : [sample(lean)];
}

void main() {
  testWidgets('prefills body fat and lean mass from Apple Health', (
    tester,
  ) async {
    final h = _harness(tester, _health(fat: 15.2, lean: 67.8));
    await _open(tester, h);

    // Mit Werten sind die weiteren Messwerte ohne Antippen aufgeklappt.
    expect(_text(tester, _fatKey), '15,2');
    expect(_text(tester, _leanKey), '67,8');
    expect(
      find.textContaining('Körperfett und fettfreie Masse aus Apple Health'),
      findsOneWidget,
    );
    expect(find.textContaining('nicht die Muskelmasse der Waage.'), findsOne);
    // Vorbelegt, aber noch nichts gespeichert.
    expect((await h.repository.read()).checkIns, isEmpty);
  });

  testWidgets('stays empty without data or access, without an error', (
    tester,
  ) async {
    final denied = _health(fat: 15.2, lean: 67.8)
      ..bodyCompositionReadError = StateError('keine Berechtigung');
    final h = _harness(tester, denied);
    await _open(tester, h);

    // Ohne Werte bleiben die weiteren Messwerte eingeklappt.
    expect(find.byKey(_fatKey), findsNothing);
    expect(find.text('Körperfett, fettfreie Masse'), findsOneWidget);
    await _showMore(tester);
    expect(_text(tester, _fatKey), isEmpty);
    expect(_text(tester, _leanKey), isEmpty);
    expect(find.byKey(const ValueKey('body-sheet-error')), findsNothing);
    expect(find.textContaining(_compositionFromHealth), findsNothing);
  });

  testWidgets('does not prefill invalid probes or a mass above the weight', (
    tester,
  ) async {
    final h = _harness(tester, _health(fat: 1.5, lean: 90));
    await _open(tester, h);

    await _showMore(tester);
    expect(_text(tester, _fatKey), isEmpty);
    expect(_text(tester, _leanKey), isEmpty);
  });

  testWidgets('a late Health answer overwrites neither input nor clearing', (
    tester,
  ) async {
    final gate = Completer<void>();
    final health = _health(fat: 15.2, lean: 67.8)
      ..bodyCompositionGate = gate.future;
    final h = _harness(tester, health);
    await _open(tester, h);

    await _enter(tester, _fatKey, '18');
    await _enter(tester, _leanKey, '60');
    await _enter(tester, _leanKey, '');
    gate.complete();
    await tester.pumpAndSettle();

    expect(_text(tester, _fatKey), '18');
    expect(_text(tester, _leanKey), isEmpty);
    expect(find.textContaining(_compositionFromHealth), findsNothing);
  });

  testWidgets('saves both values, then keeps them and clears on request', (
    tester,
  ) async {
    final h = _harness(tester, FakeHealthPlatform());
    await _open(tester, h);
    await _enter(tester, const ValueKey('body-checkin-weight'), '80');
    await _enter(tester, _fatKey, '15');
    await _enter(tester, _leanKey, '67,5');
    await _save(tester);
    var saved = (await h.repository.read()).checkIns.single.value;
    expect((saved.bodyFatPercent, saved.leanBodyMassKg), (15, 67.5));
    // Eingegebene Werte gehen wie das Gewicht nach Apple Health.
    expect(h.health.bodyMassWrites.single.kg, 80);
    expect(h.health.bodyFatWrites.single.percent, 15);
    expect(h.health.leanBodyMassWrites.single.kg, 67.5);

    // Gespeicherte Werte stehen beim Öffnen im Formular; Leeren speichert null.
    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();
    expect(_text(tester, _fatKey), '15');
    expect(_text(tester, _leanKey), '67,5');
    await _enter(tester, _fatKey, '');
    await _save(tester);
    saved = (await h.repository.read()).checkIns.single.value;
    expect(saved.bodyFatPercent, isNull);
    expect(saved.leanBodyMassKg, 67.5);
  });

  testWidgets('shows field errors for out-of-range values', (tester) async {
    final h = _harness(tester, FakeHealthPlatform());
    await _open(tester, h);
    await _enter(tester, const ValueKey('body-checkin-weight'), '80');
    await _enter(tester, _fatKey, '1,9');
    await _enter(tester, _leanKey, '80');
    await _save(tester);

    expect(find.textContaining('zwischen 2 und 70'), findsOneWidget);
    expect(find.textContaining('kleiner als das Gewicht'), findsOneWidget);
    expect((await h.repository.read()).checkIns, isEmpty);
  });

  testWidgets('Heute shows the lean mass derived as “berechnet”', (
    tester,
  ) async {
    final h = _harness(tester, FakeHealthPlatform());
    await h.repository.saveCheckIn(
      const DailyCheckInInput(
        localDate: '2026-10-12',
        weightKg: 80,
        bodyFatPercent: 15,
      ),
    );
    await h.model.load();
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.forBrightness(Brightness.light),
        home: BodyScreen(viewModel: h.model, clock: h.now),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Körperfett'), findsOneWidget);
    expect(find.text('15 %'), findsOneWidget);
    expect(find.text('Fettfreie Masse'), findsOneWidget);
    expect(find.text('68 kg (berechnet)'), findsOneWidget);
    expect(find.text('80 kg · 15 % KF'), findsOneWidget);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('form does not overflow at text scale $scale', (tester) async {
      final h = _harness(tester, _health(fat: 15.2, lean: 67.8));
      await _open(tester, h, textScale: scale);
      await tester.scrollUntilVisible(
        find.byKey(_leanKey),
        100,
        scrollable: find.byType(Scrollable).last,
      );

      expect(find.byKey(_fatKey), findsOneWidget);
      expect(find.byKey(_leanKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the collapsed row summarises entered values and folds back', (
    tester,
  ) async {
    final h = _harness(tester, FakeHealthPlatform());
    await _open(tester, h);
    await _enter(tester, _fatKey, '15,2');
    await tester.tap(find.byKey(const ValueKey('body-checkin-more')));
    await tester.pumpAndSettle();

    expect(find.byKey(_fatKey), findsNothing);
    expect(find.text('15,2 %'), findsOneWidget);
  });

  test('editableNumber trims zeros and uses a comma', () {
    expect(editableNumber(15), '15');
    expect(editableNumber(15.2), '15,2');
    expect(editableNumber(67.85), '67,85');
  });
}
