import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_measurement_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/waist_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_measurement.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/measurements/body_measurements_screen.dart';
import 'package:gainer_mobile/ui/features/body/measurements/body_measurements_view_model.dart';

import '../../../support/fake_health_platform.dart';
import '../../core/real_fonts.dart';
import '../../training/training_test_support.dart';

const _account = '00000000-0000-4000-8000-000000001217';
const _today = '2026-12-12';
const _own = 'gainer-checkin-$_account-$_today-waist';
const _waist = BodyMeasure.waist;
const _both = 'Auch in Apple Health löschen';
const _onlyGainer = 'Nur in Gainer löschen';
const _question =
    'Alle Maße vom 12. Dezember werden entfernt. Die Taille steht '
    'auch in Apple Health.';
final _now = DateTime(2026, 12, 12, 12);

class _Repository extends BodyMeasurementRepository {
  _Repository({required super.store, required super.ids, required super.clock});

  bool failing = false;

  @override
  Future<bool> change(String localDate, Map<BodyMeasure, double?> changes) =>
      failing
      // Wie auf dem Gerät erst nach einigen Frames.
      ? Future.delayed(
          const Duration(milliseconds: 100),
          () => throw StateError('database is locked'),
        )
      : super.change(localDate, changes);
}

void main() {
  setUpAll(loadGainerFonts);

  late FakeHealthPlatform health;
  late MemoryHealthWaistDeleteSetting setting;
  late _Repository repository;
  late BodyMeasurementsViewModel model;

  setUp(() {
    health = FakeHealthPlatform()
      ..waist = [
        WaistSample(
          uuid: 'own',
          measuredAtUtc: DateTime(2026, 12, 12, 8).toUtc(),
          centimeters: 82.5,
          sourceName: 'Gainer',
          syncIdentifier: _own,
        ),
      ];
    setting = MemoryHealthWaistDeleteSetting();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    Size size = const Size(393, 1100),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var id = 900;
    repository = _Repository(
      store: LocalSyncStore(database: database, accountId: _account),
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      clock: () => _now,
    );
    model = BodyMeasurementsViewModel(
      repository,
      waistHealth: WaistHealthCoordinator(
        platform: health,
        accountId: _account,
        authorization: HealthAuthorization(platform: health),
        measurements: repository,
        deleteSetting: setting,
        clock: () => _now,
      ),
    );
    addTearDown(model.dispose);
    await tester.runAsync(() async {
      await repository.change(_today, {_waist: 82.5, BodyMeasure.hip: 98});
      await model.load();
    });
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: BodyMeasurementsScreen(measurements: model, clock: () => _now),
      ),
    );
    await tester.pumpAndSettle();
  }

  final row = find.byKey(const ValueKey('measurement-$_today'));
  final save = find.byKey(const ValueKey('measurements-save'));
  final waistField = find.byKey(const ValueKey('measurements-waist'));
  final remember = find.byKey(const ValueKey('waist-delete-remember'));

  Future<void> swipe(WidgetTester tester) async {
    await tester.drag(row, const Offset(-350, 0));
    await settle(tester);
  }

  Future<void> clearWaist(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('measurements-add')));
    await tester.pumpAndSettle();
    await tester.enterText(waistField, '');
    await tester.pump();
    await tester.tap(save);
    await settle(tester);
  }

  Future<void> choose(
    WidgetTester tester,
    String label, {
    bool remembering = false,
  }) async {
    if (remembering) {
      await tester.tap(
        find.descendant(of: remember, matching: find.byType(GainerSwitch)),
      );
      await tester.pump();
    }
    await tester.tap(find.text(label).last);
    await settle(tester);
  }

  group('Messung löschen', () {
    testWidgets('„Abbrechen“ ändert und merkt nichts, danach beides löschen', (
      tester,
    ) async {
      await pump(tester);
      await swipe(tester);
      expect(find.text('Messung löschen?'), findsOneWidget);
      expect(find.text(_question), findsOneWidget);
      await choose(tester, 'Abbrechen', remembering: true);
      expect(row, findsOneWidget);
      expect(setting.choice, HealthWaistDelete.ask);
      expect(health.waistDeletes, isEmpty);

      await swipe(tester);
      expect(
        tester
            .widget<GainerSwitch>(
              find.descendant(
                of: remember,
                matching: find.byType(GainerSwitch),
              ),
            )
            .value,
        isFalse,
      );
      await choose(tester, _both);
      expect(row, findsNothing);
      expect(health.waistDeletes, [_own]);
      expect(setting.choice, HealthWaistDelete.ask);
      expect(find.text('Messung gelöscht'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('„Nur in Gainer“ gemerkt: kein Zugriff, danach wie bisher', (
      tester,
    ) async {
      await pump(tester);
      await swipe(tester);
      await choose(tester, _onlyGainer, remembering: true);

      expect(row, findsNothing);
      expect(health.waistDeletes, isEmpty);
      expect(setting.choice, HealthWaistDelete.keep);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('gemerktes „Auch in Apple Health“ zeigt den bisherigen Dialog '
        'im Kontext-Sheet', (tester) async {
      setting.choice = HealthWaistDelete.delete;
      await pump(tester);
      await tester.longPress(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Löschen').last);
      await settle(tester);

      expect(
        find.text('Alle Maße vom 12. Dez. werden entfernt.'),
        findsOneWidget,
      );
      expect(remember, findsNothing);
      await choose(tester, 'Löschen');
      expect(row, findsNothing);
      expect(health.waistDeletes, [_own]);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('VoiceOver-Aktion fragt genauso, nur einmal', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      final action = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Löschen'),
      );
      final node = tester.getSemantics(
        find.ancestor(of: row, matching: find.byType(GainerSwipeToDelete)),
      );
      for (var i = 0; i < 2; i++) {
        tester.binding.performSemanticsAction(
          SemanticsActionEvent(
            type: SemanticsAction.customAction,
            viewId: tester.view.viewId,
            nodeId: node.id,
            arguments: action,
          ),
        );
      }
      await settle(tester);
      expect(find.text(_question), findsOneWidget);
      expect(
        tester.getSemantics(remember),
        isSemantics(
          label: 'Auswahl merken und nicht mehr fragen',
          hasToggledState: true,
          isToggled: false,
        ),
      );
      await choose(tester, 'Abbrechen');
      semantics.dispose();
    });

    testWidgets('ohne Antwort nach einer Sekunde der bisherige Dialog', (
      tester,
    ) async {
      await pump(tester);
      health.waistGate = Completer<void>().future;
      await tester.drag(row, const Offset(-350, 0));
      // Bis die Zeile ganz gewischt ist und die Prüfung beginnt.
      while (health.waistReads == 0) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('Messung löschen?'), findsNothing);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      expect(
        find.text('Alle Maße vom 12. Dez. werden entfernt.'),
        findsOneWidget,
      );
      await choose(tester, 'Löschen');
      expect(row, findsNothing);
      expect(health.waistDeletes, isEmpty);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('scheitert nur Apple Health, steht es da; scheitert Gainer, '
        'bleibt Apple Health unberührt', (tester) async {
      await pump(tester);
      repository.failing = true;
      await swipe(tester);
      await choose(tester, _both);
      expect(health.waistDeletes, isEmpty);
      expect(find.text('Löschen fehlgeschlagen'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      repository.failing = false;
      health.waistDeleteError = StateError('denied');
      await swipe(tester);
      await choose(tester, _both);
      expect(row, findsNothing);
      expect(
        find.text('In Gainer gelöscht, in Apple Health nicht'),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  group('Taille geleert', () {
    testWidgets('„Abbrechen“ führt mit der Eingabe zurück ins Formular', (
      tester,
    ) async {
      await pump(tester);
      await clearWaist(tester);
      expect(find.text('Taille löschen?'), findsOneWidget);
      expect(
        find.text('Die Taille vom 12. Dezember steht auch in Apple Health.'),
        findsOneWidget,
      );
      await choose(tester, 'Abbrechen');

      expect(
        tester.widget<CupertinoTextField>(waistField).controller!.text,
        isEmpty,
      );
      expect(tester.widget<GainerPillButton>(save).onPressed, isNotNull);
      expect(model.dayOf(_today)![_waist], 82.5);

      await tester.tap(save);
      await settle(tester);
      await choose(tester, _both, remembering: true);
      expect(save, findsNothing);
      expect(model.dayOf(_today)!.values, {BodyMeasure.hip: 98});
      expect(health.waistDeletes, [_own]);
      expect(setting.choice, HealthWaistDelete.delete);
      expect(find.text('Maße gesichert'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('gemerkt: ohne Dialog, ein Fehler in Apple Health steht da', (
      tester,
    ) async {
      setting.choice = HealthWaistDelete.delete;
      health.waistDeleteError = StateError('denied');
      await pump(tester);
      await clearWaist(tester);

      expect(save, findsNothing);
      expect(model.dayOf(_today)!.values, {BodyMeasure.hip: 98});
      expect(
        find.text('In Gainer gelöscht, in Apple Health nicht'),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    for (final text in const ['81', '39']) {
      testWidgets('während der Prüfung $text eingetragen: nichts gesichert', (
        tester,
      ) async {
        setting.choice = HealthWaistDelete.delete;
        await pump(tester);
        final gate = Completer<void>();
        health.waistGate = gate.future;
        await tester.tap(find.byKey(const ValueKey('measurements-add')));
        await tester.pumpAndSettle();
        await tester.enterText(waistField, '');
        await tester.pump();
        await tester.tap(save);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(waistField, text);
        gate.complete();
        await settle(tester);

        expect(find.text('Taille löschen?'), findsNothing);
        expect(tester.widget<GainerPillButton>(save).onPressed, isNotNull);
        expect(model.dayOf(_today)![_waist], 82.5);
        expect(health.waistDeletes, isEmpty);
      });
    }
  });

  testWidgets('Sichern schreibt nur eine geänderte Taille und wartet nicht', (
    tester,
  ) async {
    await pump(tester);
    health.healthAuthorizationGate = Completer<void>().future;
    await tester.tap(find.byKey(const ValueKey('measurements-add')));
    await tester.pumpAndSettle();
    await tester.enterText(waistField, '81');
    await tester.pump();
    await tester.tap(save);
    await settle(tester);
    expect(save, findsNothing);
    expect(health.healthAuthorizationRequests, 1);
    expect(health.waistWrites, isEmpty);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('eine geänderte Hüfte schreibt nichts, die Taille ersetzt', (
    tester,
  ) async {
    await pump(tester);
    for (final (field, text) in const [('hip', '97'), ('waist', '81')]) {
      await tester.tap(find.byKey(const ValueKey('measurements-add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(ValueKey('measurements-$field')), text);
      await tester.pump();
      await tester.tap(save);
      await settle(tester);
      expect(health.waistWrites.map((write) => write.cm), [
        if (field == 'waist') 81,
      ]);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    }
    expect(health.waist.single.centimeters, 81);
  });

  for (final (scale, size) in const [
    (1.3, Size(375, 667)),
    (2.0, Size(375, 667)),
    (2.0, Size(320, 568)),
  ]) {
    testWidgets('Dialoge ohne Überlauf, Tasten erreichbar '
        '(Textgröße $scale, ${size.width.toInt()} breit)', (tester) async {
      await pump(tester, textScale: scale, size: size);
      await tester.scrollUntilVisible(row, 100);
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pumpAndSettle();
      await swipe(tester);
      for (final label in const [_both, _onlyGainer, 'Abbrechen']) {
        expect(find.text(label).hitTestable(), findsOneWidget);
      }
      await tester.ensureVisible(remember);
      await tester.pumpAndSettle();
      await choose(tester, 'Abbrechen', remembering: true);
      expect(tester.takeException(), isNull);
      expect(row, findsOneWidget);
    });
  }
}
