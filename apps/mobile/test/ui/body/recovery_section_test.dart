import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/daily_recovery_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/health/daily_recovery.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/body/recovery_section.dart';

import '../core/real_fonts.dart';
import '../training/training_test_support.dart';

/// Gruppe „Erholung“ im Check-in-Tab: Werte von heute gegen den eigenen
/// Schnitt, getrennt von den Messungen des Check-ins.
const _account = '00000000-0000-4000-8000-000000000533';

final _now = DateTime(2026, 12, 3, 7, 30);
final _today = LocalDay.of(_now);

final _sleep = find.byKey(const ValueKey('recovery-sleep'));
final _rate = find.byKey(const ValueKey('recovery-heartRate'));
final _hrv = find.byKey(const ValueKey('recovery-hrv'));

Finder _in(Finder row, String text) =>
    find.descendant(of: row, matching: find.text(text));

DailyRecoveryDay _recovery(int back, {int? sleep, int? rate, int? hrv}) =>
    DailyRecoveryDay(
      localDate: _today.addDays(-back).toIso(),
      sleepMinutes: sleep,
      restingHeartRateBpm: rate,
      hrvSdnnMs: hrv,
    );

/// 14 Tage mit Schnitt 7 h 5 min, 56 bpm und 52 ms, heute 7 h 18 min, 62 bpm
/// und 38 ms.
List<DailyRecoveryDay> _standsOut() => [
  for (var back = 1; back <= 14; back++)
    _recovery(
      back,
      sleep: back.isEven ? 415 : 435,
      rate: back.isEven ? 55 : 57,
      hrv: back.isEven ? 48 : 56,
    ),
  _recovery(0, sleep: 438, rate: 62, hrv: 38),
];

Future<void> _pump(
  WidgetTester tester, {
  List<DailyRecoveryDay> recovery = const [],
  DailyCheckInInput? checkIn,
  double textScale = 1,
  Size size = const Size(393, 1400),
  Future<void> Function(DailyRecoveryRepository repository)? later,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final store = LocalSyncStore(database: database, accountId: _account);
  var id = 900;
  String ids() =>
      '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}';
  final body = BodyRepository(store: store, clock: () => _now, ids: ids);
  final days = DailyRecoveryRepository(
    store: store,
    ids: ids,
    clock: () => _now,
  );
  await tester.runAsync(() async {
    for (final day in recovery) {
      await days.save(day);
    }
    if (checkIn != null) await body.saveCheckIn(checkIn);
  });
  final changes = ValueNotifier(0);
  addTearDown(changes.dispose);
  final model = BodyViewModel(body, recoveryChanges: changes);
  addTearDown(model.dispose);
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      home: BodyScreen(viewModel: model, clock: () => _now),
    ),
  );
  await tester.runAsync(model.load);
  await tester.pumpAndSettle();
  if (later != null) {
    await tester.runAsync(() async {
      await later(days);
      changes.value++;
      await pumpEventQueue();
    });
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(loadGainerFonts);

  testWidgets('je Wert der Vergleich mit dem Schnitt, VoiceOver je Zeile ein '
      'Element', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, recovery: _standsOut());

    expect(_in(_rate, '62 bpm'), findsOneWidget);
    expect(_in(_rate, '6 über deinem Schnitt (56 bpm)'), findsOneWidget);
    expect(_in(_hrv, '38 ms'), findsOneWidget);
    expect(_in(_hrv, '14 ms unter deinem Schnitt (52 ms)'), findsOneWidget);
    expect(_in(_sleep, '7 h 18 min'), findsOneWidget);
    expect(
      _in(_sleep, 'im üblichen Bereich (Schnitt 7 h 5 min)'),
      findsOneWidget,
    );
    final label = tester.getSemantics(_rate).getSemanticsData();
    expect('${label.label} ${label.value}', contains('Ruhepuls'));
    expect('${label.label} ${label.value}', contains('62 bpm'));
    expect('${label.label} ${label.value}', contains('6 über'));
    semantics.dispose();
  });

  testWidgets('Gruppe mit drei Werten', (tester) async {
    await _pump(tester, recovery: _standsOut());
    await expectLater(
      find.byType(RecoverySection),
      matchesGoldenFile('goldens/recovery_section_light.png'),
    );
  }, tags: 'golden');

  testWidgets('zu wenige Tage und kein Wert von heute', (tester) async {
    await _pump(
      tester,
      recovery: [
        for (var back = 1; back <= 5; back++) _recovery(back, rate: 56),
        for (var back = 6; back <= 7; back++) _recovery(back, hrv: 50),
        _recovery(0, rate: 58),
      ],
    );

    expect(_in(_rate, 'Vergleich ab 14 Tagen, bisher 5'), findsOneWidget);
    expect(_in(_hrv, 'heute noch kein Wert'), findsOneWidget);
    expect(_sleep, findsNothing);
  });

  testWidgets('ohne Werte fehlt die Gruppe, nach der Übernahme erscheint sie', (
    tester,
  ) async {
    await _pump(
      tester,
      later: (days) {
        expect(find.text('Erholung'), findsNothing);
        return days.save(_recovery(0, rate: 58));
      },
    );
    expect(_in(_rate, '58 bpm'), findsOneWidget);
  });

  testWidgets('Schlaf steht einmal, Messungen des Check-ins nennen ihre '
      'Herkunft', (tester) async {
    await _pump(
      tester,
      recovery: _standsOut(),
      checkIn: DailyCheckInInput(
        localDate: _today.toIso(),
        weightKg: 82.4,
        sleepMinutes: 420,
        restingHeartRateBpm: 60,
        restingHrvMs: 40,
      ),
    );

    expect(find.text('Schlaf'), findsOneWidget);
    expect(_in(_sleep, '7 h'), findsOneWidget);
    expect(_in(_rate, '62 bpm'), findsOneWidget);
    expect(find.text('60 bpm'), findsOneWidget);
    expect(find.text('40 ms'), findsOneWidget);
    expect(find.text('aus dem Check-in'), findsNWidgets(2));
  });

  testWidgets('die Herkunft steht auch ohne Werte aus Apple Health', (
    tester,
  ) async {
    await _pump(
      tester,
      checkIn: DailyCheckInInput(
        localDate: _today.toIso(),
        weightKg: 82.4,
        sleepMinutes: 420,
        restingHeartRateBpm: 60,
        restingHrvMs: 40,
      ),
    );
    expect(_sleep, findsOneWidget);
    expect(find.text('aus dem Check-in'), findsNWidgets(2));
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('läuft bei Textgröße $scale auf 320 pt nicht über', (
      tester,
    ) async {
      await _pump(
        tester,
        recovery: _standsOut(),
        textScale: scale,
        size: const Size(320, 2600),
      );
      for (final row in [_sleep, _rate, _hrv]) {
        expect(row, findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
