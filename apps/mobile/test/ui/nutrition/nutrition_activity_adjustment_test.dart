// Aktivitätsausgleich (#819): Zeile unter der Tageskarte, Herleitungs-Sheet,
// Schalter im Ziel-Editor und die Tageskarte mit dem Ziel inklusive Ausgleich.
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/daily_activity_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/health/daily_activity.dart';
import 'package:gainer_mobile/domain/models/nutrition/activity_adjustment.dart';
import 'package:gainer_mobile/domain/models/nutrition/day_target.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/activity_adjustment_view.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_targets_editor.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../training/training_test_support.dart';

const _accountId = '00000000-0000-4000-8000-000000000819';

const _rest = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 2730,
  proteinGrams: 180,
  carbohydrateGrams: 350,
  fatGrams: 85,
);

const _training = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 3000,
  proteinGrams: 180,
  carbohydrateGrams: 400,
  fatGrams: 85,
);

NutritionTargetVersion _version({bool activityAdjustment = false}) =>
    NutritionTargetVersion(
      targetVersionId: '00000000-0000-4000-8000-000000000061',
      name: 'Ziele',
      category: NutritionTargetCategory.custom,
      effectiveFrom: '2026-10-01',
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 3000,
      proteinGrams: 180,
      carbohydrateGrams: 400,
      fatGrams: 85,
      proteinPercent: null,
      carbohydratePercent: null,
      fatPercent: null,
      restDay: _rest,
      activityAdjustment: activityAdjustment,
    );

/// +390 kcal: gestern 1.150 kcal gegen das Mittel von 630 kcal aus 12
/// Ruhetagen (Arbeitsbeispiel des Issues).
const _plus = ActivityAdjustment(
  status: ActivityAdjustmentStatus.applied,
  adjustmentKcal: 390,
  reference: (
    date: '2026-10-11',
    kind: NutritionDayKind.rest,
    activeEnergyKcal: 1150,
  ),
  baseline: (days: 12, kcal: 630, deviationKcal: 520),
);

const _minus = ActivityAdjustment(
  status: ActivityAdjustmentStatus.applied,
  adjustmentKcal: -135,
  reference: (
    date: '2026-10-11',
    kind: NutritionDayKind.rest,
    activeEnergyKcal: 450,
  ),
  baseline: (days: 12, kcal: 630, deviationKcal: -180),
);

const _limitedDown = ActivityAdjustment(
  status: ActivityAdjustmentStatus.applied,
  adjustmentKcal: -250,
  reference: (
    date: '2026-10-11',
    kind: NutritionDayKind.rest,
    activeEnergyKcal: 20,
  ),
  baseline: (days: 12, kcal: 530, deviationKcal: -510),
  limited: true,
);

const _limitedUp = ActivityAdjustment(
  status: ActivityAdjustmentStatus.applied,
  adjustmentKcal: 1000,
  reference: (
    date: '2026-10-11',
    kind: NutritionDayKind.rest,
    activeEnergyKcal: 2400,
  ),
  baseline: (days: 12, kcal: 630, deviationKcal: 1770),
  limited: true,
);

const _usual = ActivityAdjustment(
  status: ActivityAdjustmentStatus.applied,
  reference: (
    date: '2026-10-11',
    kind: NutritionDayKind.rest,
    activeEnergyKcal: 630,
  ),
  baseline: (days: 12, kcal: 630, deviationKcal: 0),
);

const _fewDays = ActivityAdjustment(
  status: ActivityAdjustmentStatus.insufficientHistory,
  reference: (
    date: '2026-10-11',
    kind: NutritionDayKind.rest,
    activeEnergyKcal: 900,
  ),
  baseline: (days: 4, kcal: null, deviationKcal: null),
);

const _noData = ActivityAdjustment(
  status: ActivityAdjustmentStatus.noData,
  reference: (
    date: '2026-10-11',
    kind: NutritionDayKind.rest,
    activeEnergyKcal: null,
  ),
);

NutritionDayTargetResult _result(ActivityAdjustment adjustment) =>
    NutritionDayTargetResult(
      version: _version(activityAdjustment: true),
      target: adjustment.applyTo(_rest),
      baseTarget: _rest,
      kind: NutritionDayKind.rest,
      manual: false,
      activityAdjustment: adjustment,
    );

void _size(WidgetTester tester, {double height = 852}) {
  tester.view.physicalSize = Size(393, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpRow(
  WidgetTester tester,
  ActivityAdjustment adjustment, {
  double scale = 1,
  VoidCallback? onTap,
}) async {
  _size(tester);
  await tester.pumpWidget(
    trainingTestApp(
      textScale: scale,
      home: CupertinoPageScaffold(
        child: ListView(
          padding: const EdgeInsets.all(GainerSpacing.m),
          children: [
            NutritionActivityAdjustmentRow(
              adjustment: adjustment,
              onTap: onTap ?? () {},
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpSheet(
  WidgetTester tester,
  ActivityAdjustment adjustment, {
  double scale = 1,
  bool isToday = true,
  int? today,
  VoidCallback? onOpenTargets,
}) async {
  _size(tester, height: scale > 1.5 ? 2400 : 1200);
  await tester.pumpWidget(
    trainingTestApp(
      textScale: scale,
      home: GainerSheetFrame(
        child: ActivityAdjustmentSheet(
          target: _result(adjustment),
          isToday: isToday,
          todayActiveEnergyKcal: today,
          onOpenTargets: onOpenTargets,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String? _value(WidgetTester tester, Finder finder) =>
    tester.widget<GainerListRow>(finder).value;

String? _subtitle(WidgetTester tester, Finder finder) =>
    tester.widget<GainerListRow>(finder).subtitle;

const _row = ValueKey('nutrition-activity-adjustment-row');

void main() {
  group('Zeile', () {
    for (final (adjustment, value, reason) in const [
      (_plus, '+390 kcal', 'gestern 520 kcal mehr bewegt als üblich'),
      (_minus, '−135 kcal', 'gestern 180 kcal weniger bewegt als üblich'),
      (_usual, '0 kcal', 'gestern wie üblich bewegt'),
      (
        _limitedDown,
        '−250 kcal',
        'gestern 510 kcal weniger bewegt als üblich · begrenzt · '
            'Uhr gestern nicht getragen?',
      ),
      (
        _limitedUp,
        '+1.000 kcal',
        'gestern 1.770 kcal mehr bewegt als üblich · begrenzt',
      ),
      (_fewDays, null, 'ab 7 Ruhetagen mit Daten (bisher 4)'),
      (_noData, null, 'gestern keine Aktivitätsdaten'),
    ]) {
      testWidgets('${adjustment.status.name} ${value ?? 'ohne Wert'}', (
        tester,
      ) async {
        await _pumpRow(tester, adjustment);

        final row = find.byKey(_row);
        expect(_value(tester, row), value);
        expect(_subtitle(tester, row), reason);
        expect(find.text('Aktivitätsausgleich'), findsOneWidget);
      });
    }

    testWidgets('Plus in Akzentfarbe, Minus neutral', (tester) async {
      await _pumpRow(tester, _plus);
      final context = tester.element(find.byKey(_row));
      final accent = GainerDesign.colorsOf(context).accentText;
      expect(tester.widget<GainerListRow>(find.byKey(_row)).valueColor, accent);

      await _pumpRow(tester, _minus);
      expect(tester.widget<GainerListRow>(find.byKey(_row)).valueColor, isNull);
    });

    testWidgets('VoiceOver liest Vorzeichen, Wert und Grund', (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await _pumpRow(tester, _plus, onTap: () => taps++);

      final node = find.bySemanticsLabel(
        'Aktivitätsausgleich, plus 390 Kilokalorien, gestern 520 '
        'Kilokalorien mehr bewegt als üblich',
      );
      expect(node, findsOneWidget);
      expect(
        tester.getSemantics(node),
        matchesSemantics(
          label:
              'Aktivitätsausgleich, plus 390 Kilokalorien, gestern 520 '
              'Kilokalorien mehr bewegt als üblich',
          hint: 'Herleitung anzeigen',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.byKey(_row));
      expect(taps, 1);
      semantics.dispose();
    });

    for (final scale in const [1.0, 1.3, 1.5, 2.0]) {
      testWidgets('Textgröße $scale ohne Überlauf', (tester) async {
        await _pumpRow(tester, _limitedDown, scale: scale);

        expect(tester.takeException(), isNull);
        final title = tester.getRect(find.text('Aktivitätsausgleich'));
        final value = tester.getRect(find.text('−250 kcal'));
        if (scale >= 1.5) {
          // Gestapelt: der Wert steht unter dem Titel.
          expect(value.top, greaterThanOrEqualTo(title.bottom));
        } else {
          expect(value.left, greaterThan(title.right));
        }
      });
    }
  });

  group('Sheet', () {
    testWidgets('Herleitung mit Vorschau und Weg zu den Zielen', (
      tester,
    ) async {
      var opened = 0;
      await _pumpSheet(
        tester,
        _plus,
        today: 410,
        onOpenTargets: () => opened++,
      );

      expect(find.text('Aktivitätsausgleich'), findsOneWidget);
      String? valueOf(String key) => _value(tester, find.byKey(ValueKey(key)));
      expect(find.text('Ziel Ruhetag'), findsOneWidget);
      expect(valueOf('activity-adjustment-base'), '2.730 kcal');
      expect(valueOf('activity-adjustment-energy'), '1.150 kcal');
      expect(valueOf('activity-adjustment-baseline'), '630 kcal');
      expect(
        _subtitle(
          tester,
          find.byKey(const ValueKey('activity-adjustment-baseline')),
        ),
        'Ø aus 12 Tagen',
      );
      expect(find.text('Mittel der Ruhetage'), findsOneWidget);
      expect(valueOf('activity-adjustment-deviation'), '+520 kcal');
      expect(find.text('Ausgleich 75 %'), findsOneWidget);
      expect(valueOf('activity-adjustment-credit'), '+390 kcal');
      expect(find.text('Tagesziel heute'), findsOneWidget);
      expect(valueOf('activity-adjustment-target'), '3.120 kcal');
      expect(valueOf('activity-adjustment-carbohydrates'), '447 g');
      expect(
        _subtitle(
          tester,
          find.byKey(const ValueKey('activity-adjustment-carbohydrates')),
        ),
        '+97 g',
      );
      expect(find.text('Heute bisher 410 kcal · zählt morgen'), findsOneWidget);
      expect(find.text(ActivityAdjustmentSheet.footer), findsOneWidget);

      final open = find.byKey(
        const ValueKey('activity-adjustment-open-targets'),
      );
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      expect(find.text('In den Zielen einstellen'), findsOneWidget);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(opened, 1);
    });

    testWidgets('vergangener Tag ohne Vorschau', (tester) async {
      await _pumpSheet(tester, _minus, isToday: false, today: 410);

      expect(find.text('Tagesziel'), findsOneWidget);
      expect(
        _value(
          tester,
          find.byKey(const ValueKey('activity-adjustment-target')),
        ),
        '2.595 kcal',
      );
      expect(
        find.byKey(const ValueKey('activity-adjustment-preview')),
        findsNothing,
      );
      expect(
        _subtitle(
          tester,
          find.byKey(const ValueKey('activity-adjustment-carbohydrates')),
        ),
        '−34 g',
      );
    });

    testWidgets('begrenzt nennt die Grenze', (tester) async {
      await _pumpSheet(tester, _limitedDown);

      expect(
        _subtitle(
          tester,
          find.byKey(const ValueKey('activity-adjustment-credit')),
        ),
        'begrenzt auf −250 bis +1.000 kcal',
      );
      expect(
        _value(
          tester,
          find.byKey(const ValueKey('activity-adjustment-target')),
        ),
        '2.480 kcal',
      );
    });

    testWidgets('zu wenig Verlauf: kein Mittel, Ziel der Tagesart', (
      tester,
    ) async {
      await _pumpSheet(tester, _fewDays);

      final baseline = find.byKey(
        const ValueKey('activity-adjustment-baseline'),
      );
      expect(_value(tester, baseline), isNull);
      expect(
        _subtitle(tester, baseline),
        'ab 7 Ruhetagen mit Daten (bisher 4)',
      );
      expect(
        find.byKey(const ValueKey('activity-adjustment-deviation')),
        findsNothing,
      );
      expect(
        _value(
          tester,
          find.byKey(const ValueKey('activity-adjustment-credit')),
        ),
        'keiner',
      );
      expect(
        _value(
          tester,
          find.byKey(const ValueKey('activity-adjustment-target')),
        ),
        '2.730 kcal',
      );
    });

    testWidgets('gestern ohne Daten', (tester) async {
      await _pumpSheet(tester, _noData);

      expect(
        _value(
          tester,
          find.byKey(const ValueKey('activity-adjustment-energy')),
        ),
        'keine Daten',
      );
      expect(
        find.byKey(const ValueKey('activity-adjustment-baseline')),
        findsNothing,
      );
      expect(
        _subtitle(
          tester,
          find.byKey(const ValueKey('activity-adjustment-credit')),
        ),
        'gestern keine Aktivitätsdaten',
      );
    });

    for (final adjustment in const [_plus, _limitedDown, _fewDays, _noData]) {
      testWidgets('Textgröße 2 ohne Überlauf (${adjustment.status.name})', (
        tester,
      ) async {
        await _pumpSheet(
          tester,
          adjustment,
          scale: 2,
          today: 410,
          onOpenTargets: () {},
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Ziel-Editor', () {
    Future<void> pumpEditor(
      WidgetTester tester, {
      required NutritionTargetVersion current,
      NutritionHealthAccess? access,
      double scale = 1,
    }) async {
      _size(tester, height: scale > 1.5 ? 3600 : 1800);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: GainerSheetFrame(
            child: NutritionTargetsEditor(
              current: current,
              hasSchedule: true,
              healthAccess: access,
              onSave: (_) async => null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('nutrition-targets-activity-switch')),
      );
      await tester.pumpAndSettle();
    }

    CupertinoSwitch switchOf(WidgetTester tester) => tester.widget(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-targets-activity-switch')),
        matching: find.byType(CupertinoSwitch),
      ),
    );

    testWidgets('standardmäßig aus, Einschalten wird gespeichert', (
      tester,
    ) async {
      NutritionTargetsInput? saved;
      _size(tester, height: 1800);
      await tester.pumpWidget(
        trainingTestApp(
          home: GainerSheetFrame(
            child: NutritionTargetsEditor(
              current: _version(),
              hasSchedule: true,
              healthAccess: NutritionHealthAccess(requested: () async => true),
              onSave: (input) async {
                saved = input;
                return null;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final toggle = find.byKey(
        const ValueKey('nutrition-targets-activity-switch'),
      );
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();

      expect(switchOf(tester).value, isFalse);
      expect(
        find.text(
          'Hast du dich gestern mehr oder weniger bewegt als üblich, ändert '
          'sich dein Ziel heute um 75 % des Unterschieds (Apple Health). '
          'Gilt ab heute.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('nutrition-targets-connect-health')),
        findsNothing,
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(switchOf(tester).value, isTrue);
      await tester.tap(find.byKey(const ValueKey('nutrition-targets-save')));
      await tester.pumpAndSettle();
      expect(saved?.activityAdjustment, isTrue);
    });

    testWidgets('ohne Health-Freigabe deaktiviert, mit Weg zur Freigabe', (
      tester,
    ) async {
      var requested = false;
      await pumpEditor(
        tester,
        current: _version(),
        access: NutritionHealthAccess(
          requested: () async => requested,
          request: () async {
            requested = true;
            return true;
          },
        ),
      );

      expect(switchOf(tester).onChanged, isNull);
      expect(
        _subtitle(
          tester,
          find.byKey(const ValueKey('nutrition-targets-activity-row')),
        ),
        'Braucht Zugriff auf Apple Health.',
      );
      final connect = find.byKey(
        const ValueKey('nutrition-targets-connect-health'),
      );
      expect(connect, findsOneWidget);
      expect(find.text('Apple Health verbinden'), findsOneWidget);

      await tester.tap(connect);
      await tester.pumpAndSettle();
      expect(requested, isTrue);
      expect(switchOf(tester).onChanged, isNotNull);
      expect(connect, findsNothing);
    });

    testWidgets('ohne Health-Freigabe lässt sich ausschalten', (tester) async {
      await pumpEditor(
        tester,
        current: _version(activityAdjustment: true),
        access: NutritionHealthAccess(requested: () async => false),
      );

      expect(switchOf(tester).value, isTrue);
      expect(switchOf(tester).onChanged, isNotNull);
      await tester.tap(
        find.byKey(const ValueKey('nutrition-targets-activity-switch')),
      );
      await tester.pumpAndSettle();
      expect(switchOf(tester).value, isFalse);
      // Wieder aus: ohne Freigabe lässt er sich nicht erneut einschalten.
      expect(switchOf(tester).onChanged, isNull);
    });

    testWidgets('ohne Health auf dem Gerät kein Weg zur Freigabe', (
      tester,
    ) async {
      await pumpEditor(tester, current: _version());

      expect(switchOf(tester).onChanged, isNull);
      expect(
        find.byKey(const ValueKey('nutrition-targets-connect-health')),
        findsNothing,
      );
    });

    testWidgets('Textgröße 2 ohne Überlauf', (tester) async {
      await pumpEditor(
        tester,
        current: _version(),
        access: NutritionHealthAccess(
          requested: () async => false,
          request: () async => true,
        ),
        scale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Apple Health verbinden'), findsOneWidget);
    });
  });

  group('Tageskarte', () {
    testWidgets('Ziel mit Ausgleich, Zeile und Sheet', (tester) async {
      _size(tester);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      var nextId = 500;
      String ids() =>
          '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}';
      DateTime clock() => DateTime.utc(2026, 10, 12, 10);
      final store = LocalSyncStore(database: database, accountId: _accountId);
      final repository = NutritionRepository(
        store: store,
        ids: ids,
        clock: clock,
      );
      await repository.saveTargets(
        training: _training,
        restDay: _rest,
        saltGrams: null,
        fiberGrams: null,
        activityAdjustment: true,
      );
      final activity = DailyActivityRepository(
        store: store,
        ids: ids,
        clock: clock,
      );
      final today = LocalDay.parse('2026-10-12');
      for (var back = 2; back <= 13; back++) {
        await activity.save(
          DailyActivityDay(
            localDate: today.addDays(-back).toIso(),
            activeEnergyKcal: 630,
          ),
        );
      }
      await activity.save(
        DailyActivityDay(
          localDate: today.addDays(-1).toIso(),
          activeEnergyKcal: 1150,
        ),
      );
      await activity.save(
        DailyActivityDay(localDate: today.toIso(), activeEnergyKcal: 410),
      );
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: today.toIso(),
      );
      addTearDown(viewModel.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          builder: (context, child) => GainerDesign(child: child!),
          home: NutritionScreen(viewModel: viewModel),
        ),
      );
      await viewModel.load();
      await tester.pumpAndSettle();

      final summary = tester.widget<GainerNutritionSummary>(
        find.byKey(const ValueKey('nutrition-day-summary')),
      );
      expect(summary.target, '3.120');
      final row = find.byKey(_row);
      expect(_value(tester, row), '+390 kcal');
      expect(_subtitle(tester, row), 'gestern 520 kcal mehr bewegt als üblich');

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(ActivityAdjustmentSheet), findsOneWidget);
      final preview = find.text('Heute bisher 410 kcal · zählt morgen');
      await tester.scrollUntilVisible(
        preview,
        200,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('activity-adjustment-sheet-list')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(preview, findsOneWidget);
    });
  });

  test('Semantik ersetzt kcal und Trennpunkte', () {
    expect(
      const ActivityAdjustmentTexts(_limitedDown).spoken,
      'Aktivitätsausgleich, minus 250 Kilokalorien, gestern 510 Kilokalorien '
      'weniger bewegt als üblich, begrenzt, Uhr gestern nicht getragen?',
    );
    expect(
      const ActivityAdjustmentTexts(_noData).spoken,
      'Aktivitätsausgleich, gestern keine Aktivitätsdaten',
    );
  });
}
