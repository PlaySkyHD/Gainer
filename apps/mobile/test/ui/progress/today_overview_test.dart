import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/insights/insights_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/domain/models/german_number_format.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/progress/progress_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/today_overview.dart';

import '../core/kennung_finder.dart';
import '../core/signal_budget.dart';

/// Fester Sonntag als heutiger Tag.
DateTime _today() => DateTime(2026, 10, 18);

void main() {
  group('weightChartPositions', () {
    const size = Size(100, 80);

    test('places x by date, not by index, and y at the data value', () {
      final positions = weightChartPositions(const [
        ApiWeightPoint(date: '2026-10-10', weightKg: 80),
        ApiWeightPoint(date: '2026-10-11', weightKg: 80),
        ApiWeightPoint(date: '2026-10-20', weightKg: 90),
      ], size);

      expect(positions, hasLength(3));
      // 5 px Rand für den Marker, 90 px nutzbar.
      expect(positions[0].dx, 5);
      expect(positions[1].dx, closeTo(14, 1e-9));
      expect(positions[2].dx, 95);
      // Mittlerer Punkt liegt auf der Höhe des ersten, nicht dazwischen.
      expect(positions[1].dy, positions[0].dy);
      expect(positions[2].dy, lessThan(positions[1].dy));
    });

    test('falls back to index spacing for identical or invalid dates', () {
      final same = weightChartPositions(const [
        ApiWeightPoint(date: '2026-10-10', weightKg: 80),
        ApiWeightPoint(date: '2026-10-10', weightKg: 81),
        ApiWeightPoint(date: '2026-10-10', weightKg: 82),
      ], size);
      expect(same.map((p) => p.dx), [5, 50, 95]);

      final invalid = weightChartPositions(const [
        ApiWeightPoint(date: 'kaputt', weightKg: 80),
        ApiWeightPoint(date: '2026-10-10', weightKg: 81),
      ], size);
      expect(invalid.map((p) => p.dx), [5, 95]);
    });

    test('keeps x inside the chart for an unsorted series', () {
      final positions = weightChartPositions(const [
        ApiWeightPoint(date: '2026-10-20', weightKg: 90),
        ApiWeightPoint(date: '2026-10-10', weightKg: 80),
        ApiWeightPoint(date: '2026-10-11', weightKg: 80),
      ], size);
      expect(positions.map((p) => p.dx), [95, 5, closeTo(14, 1e-9)]);
      expect(positions.every((p) => p.dx >= 0 && p.dx <= 100), isTrue);
    });

    test('uses only the date part, ignoring a time offset', () {
      final positions = weightChartPositions(const [
        ApiWeightPoint(date: '2026-10-20T23:30:00-02:00', weightKg: 80),
        ApiWeightPoint(date: '2026-10-21', weightKg: 80),
      ], size);
      expect(positions.map((p) => p.dx), [5, 95]);
      expect(
        weightPointLabel(
          const ApiWeightPoint(date: '2026-10-20T23:30:00-02:00', weightKg: 80),
          WeightUnit.kg,
          today: _today(),
        ),
        'Dienstag, 20. Oktober: 80 kg',
      );
    });

    test('centres a flat series on the middle grid line', () {
      final positions = weightChartPositions(const [
        ApiWeightPoint(date: '2026-10-10', weightKg: 80),
        ApiWeightPoint(date: '2026-10-11', weightKg: 80),
      ], size);
      expect(positions.every((p) => p.dy == 40), isTrue);
    });

    test('ein nahes Ziel erweitert die Skala, ein fernes nicht', () {
      const points = [
        ApiWeightPoint(date: '2026-10-10', weightKg: 82),
        ApiWeightPoint(date: '2026-10-12', weightKg: 81.5),
      ];
      // 81 kg liegt 0,5 kg unter dem Verlauf: nah genug für die Linie.
      expect(weightGoalPosition(points, 81), WeightGoalPosition.inRange);
      final positions = weightChartPositions(points, size, goalKg: 81);
      // Skala 81 bis 82 kg: 82 oben, 81,5 mittig, die Ziellinie unten.
      expect(positions.first.dy, 12);
      expect(positions.last.dy, closeTo(40, 1e-9));
      expect(weightChartGoalY(points, 81, size.height), closeTo(68, 1e-9));

      // Mehr als 1 kg (bzw. die halbe Spanne) entfernt: nur Beschriftung.
      expect(weightGoalPosition(points, 80.4), WeightGoalPosition.below);
      expect(weightGoalPosition(points, 83.1), WeightGoalPosition.above);
      expect(
        weightChartPositions(points, size, goalKg: 80.4),
        weightChartPositions(points, size),
      );
    });

    test('handles width 0 and a single point', () {
      final zero = weightChartPositions(const [
        ApiWeightPoint(date: '2026-10-10', weightKg: 80),
        ApiWeightPoint(date: '2026-10-12', weightKg: 90),
      ], Size.zero);
      expect(zero, hasLength(2));
      expect(zero.every((p) => p.dx == 0 && p.dx.isFinite), isTrue);

      final single = weightChartPositions(const [
        ApiWeightPoint(date: '2026-10-10', weightKg: 80),
      ], size);
      expect(single.single.dx, 50);
      expect(weightChartPositions(const [], size), isEmpty);
    });

    test('formats the spoken label in German', () {
      expect(
        weightPointLabel(
          const ApiWeightPoint(date: '2026-10-20', weightKg: 80.5),
          WeightUnit.kg,
          today: _today(),
        ),
        'Dienstag, 20. Oktober: 80,5 kg',
      );
      // VoiceOver nennt das Jahr nur außerhalb des laufenden Jahres.
      expect(
        weightPointLabel(
          const ApiWeightPoint(date: '2025-10-20', weightKg: 80.5),
          WeightUnit.kg,
          today: _today(),
        ),
        'Montag, 20. Oktober 2025: 80,5 kg',
      );
    });
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('overview matches golden in ${brightness.name} mode', (
      tester,
    ) async {
      _useGoldenPhone(tester);
      final api = _DashboardApi((_) async => _insights(trendKgPerWeek: -0.4));
      final model = ProgressViewModel(InsightsRepository(api));
      addTearDown(model.dispose);
      addTearDown(api.close);

      await _pumpScreen(
        tester,
        model,
        brightness: brightness,
        // Wie im Kalender: beide Karten führen weiter.
        onWeight: () {},
        onTraining: () {},
      );

      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/today_overview_${brightness.name}.png'),
      );
      expect(tester.takeException(), isNull);
    }, tags: ['golden']);
  }

  testWidgets('overview shows weight and training cards', (tester) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _insights(trendKgPerWeek: -0.4));
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(api.calls, 1);
    expect(
      find.text('Gespeicherte Fortschrittsdaten · möglicherweise veraltet'),
      findsNothing,
    );
    // Die Ernährung von heute zeigt der Kalender selbst.
    expect(find.textContaining('kcal heute', findRichText: true), findsNothing);

    expect(findKennung('Gewicht'), findsOneWidget);
    // Leitzahl als Anzeige mit Einheit, als ein Element gelesen.
    expect(find.text('81,5'), findsOneWidget);
    expect(_chartLabel('81,5 Kilogramm'), findsOneWidget);
    expect(find.text('vor 4 Tagen'), findsOneWidget);
    expect(find.text('−0,4 kg/Woche'), findsOneWidget);
    expect(find.text('Ziel 82 kg'), findsOneWidget);
    // Zusammenfassung statt jedes einzelnen Punkts, mit dem Ziel.
    expect(
      _chartLabel(
        'Gewichtsverlauf, 2 Messungen, von Montag, 12. Oktober: 82 kg bis '
        'Mittwoch, 14. Oktober: 81,5 kg. Niedrigster Wert 81,5 kg, höchster '
        'Wert 82 kg. '
        'Ziel 82 kg.',
      ),
      findsOneWidget,
    );

    expect(findKennung('Trainingsübersicht'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Trainings in 7 Tagen'), findsOneWidget);
    expect(_chartLabel('4 Trainings in 7 Tagen'), findsOneWidget);
    expect(find.text('Volumen 4.200 kg · 30 Tage'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Körperzusammensetzung', () {
    const composition = ApiBodyCompositionInsights(
      bodyFatPercent: ApiBodyCompositionValue(
        date: '2026-10-14',
        latest: 23,
        changeInPeriod: -0.8,
      ),
      leanBodyMassKg: ApiBodyCompositionValue(
        date: '2026-10-14',
        latest: 62.79,
        changeInPeriod: 0.2,
      ),
      series: [
        ApiBodyCompositionPoint(
          date: '2026-10-12',
          bodyFatPercent: 23.8,
          leanBodyMassKg: 62.59,
        ),
        ApiBodyCompositionPoint(
          date: '2026-10-14',
          bodyFatPercent: 23,
          leanBodyMassKg: 62.79,
        ),
      ],
    );

    testWidgets(
      'Gewichtskarte zeigt Körperfett und fettfreie Masse mit Verlauf',
      (tester) async {
        _useTallView(tester);
        final api = _DashboardApi(
          (_) async => _insights(bodyComposition: composition),
        );
        final model = ProgressViewModel(InsightsRepository(api));
        addTearDown(model.dispose);
        addTearDown(api.close);

        await _pumpScreen(tester, model);

        expect(find.text('Körperfett 23 %'), findsOneWidget);
        expect(find.text('−0,8 %-Punkte'), findsOneWidget);
        expect(find.text('Fettfreie Masse 62,8 kg'), findsOneWidget);
        expect(find.text('+0,2 kg'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('ohne Messung keine Zeilen; bei Textgröße 2 kein Überlauf', (
      tester,
    ) async {
      _useGoldenPhone(tester);
      final api = _DashboardApi((_) async => _insights());
      final model = ProgressViewModel(InsightsRepository(api));
      addTearDown(model.dispose);
      addTearDown(api.close);

      await _pumpScreen(tester, model);
      expect(find.textContaining('Körperfett'), findsNothing);
      expect(find.textContaining('Fettfreie Masse'), findsNothing);

      final withValues = _DashboardApi(
        (_) async => _insights(bodyComposition: composition),
      );
      final scaled = ProgressViewModel(InsightsRepository(withValues));
      addTearDown(scaled.dispose);
      addTearDown(withValues.close);
      await _pumpScreen(tester, scaled, textScale: 2);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('overview-lean-mass')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Fettfreie Masse 62,8 kg'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('ein lokaler Wert von heute ersetzt den Dashboard-Wert', () {
      final server = composition.bodyFatPercent;
      expect(shownBodyCompositionValue(server, null, '2026-10-16'), (
        value: 23,
        change: -0.8,
      ));
      // Erste Messung im Zeitraum: 23,8 %; heute neu 22,9 %.
      final local = shownBodyCompositionValue(server, 22.9, '2026-10-16')!;
      expect(local.value, 22.9);
      expect(local.change, closeTo(-0.9, 1e-9));
      // Einzige Messung ist die von heute: keine Veränderung.
      expect(
        shownBodyCompositionValue(
          const ApiBodyCompositionValue(date: '2026-10-16', latest: 23),
          22.9,
          '2026-10-16',
        ),
        (value: 22.9, change: null),
      );
      expect(shownBodyCompositionValue(null, 22.9, '2026-10-16'), (
        value: 22.9,
        change: null,
      ));
      expect(shownBodyCompositionValue(null, null, '2026-10-16'), isNull);
    });

    test('Dashboard-JSON mit und ohne Körperzusammensetzung', () {
      final parsed = ApiBodyCompositionInsights.fromJson({
        'bodyFatPercent': {
          'date': '2026-10-14',
          'latest': 23.0,
          'changeInPeriod': -0.8,
        },
        'leanBodyMassKg': null,
        'series': [
          {'date': '2026-10-14', 'bodyFatPercent': 23.0},
        ],
      });
      expect(parsed.bodyFatPercent?.latest, 23);
      expect(parsed.bodyFatPercent?.changeInPeriod, -0.8);
      expect(parsed.leanBodyMassKg, isNull);
      expect(parsed.series.single.leanBodyMassKg, isNull);
    });
  });

  testWidgets('training volume is shown in the account unit', (tester) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _insights(trendKgPerWeek: -0.4));
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);
    await model.load();

    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.forBrightness(Brightness.light),
        home: GainerScaffold(
          title: 'Kalender',
          children: [
            TodayTrainingOverview(viewModel: model, weightUnit: WeightUnit.lbs),
          ],
        ),
      ),
    );

    // 4.200,4 kg = 9.259,7 lbs
    expect(find.text('Volumen 9.260 lbs · 30 Tage'), findsOneWidget);
    expect(find.textContaining('kg'), findsNothing);
  });

  testWidgets('cards do not overflow at text scale 2', (tester) async {
    _useGoldenPhone(tester);
    final api = _DashboardApi(
      (_) async => _insights(
        trendKgPerWeek: null,
        weightSeries: const [
          ApiWeightPoint(date: '2026-10-09', weightKg: 81.5),
        ],
      ),
    );
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model, textScale: 2);

    expect(find.text('vor 9 Tagen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('weight age label', () {
    const cases = <(String, String, bool, bool)>[
      ('2026-10-18', 'Heute', false, false),
      ('2026-10-17', 'Gestern', false, false),
      ('2026-10-16', 'vor 2 Tagen', true, false),
      ('2026-10-12', 'vor 6 Tagen', true, false),
      ('2026-10-11', 'vor 7 Tagen', false, true),
      ('2026-09-18', 'vor 30 Tagen', false, true),
    ];
    for (final (date, label, warning, destructive) in cases) {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        testWidgets('$date reads "$label" in ${brightness.name}', (
          tester,
        ) async {
          _useTallView(tester);
          final api = _DashboardApi(
            (_) async => _insights(
              weightSeries: [ApiWeightPoint(date: date, weightKg: 81.5)],
            ),
          );
          final model = ProgressViewModel(InsightsRepository(api));
          addTearDown(model.dispose);
          addTearDown(api.close);
          await _pumpScreen(
            tester,
            model,
            brightness: brightness,
            // Wie im Kalender: beide Karten führen weiter.
            onWeight: () {},
            onTraining: () {},
          );

          final finder = find.text(label).last;
          expect(find.text(label), findsWidgets);
          final colors = brightness == Brightness.dark
              ? GainerColors.dark
              : GainerColors.light;
          final expected = switch ((warning, destructive)) {
            (true, _) => colors.warning,
            (_, true) => colors.destructive,
            _ => colors.secondaryText,
          };
          expect(tester.widget<Text>(finder).style?.color, expected);
          expect(_chartLabel('Letztes Gewicht: $label'), findsOneWidget);
        });
      }
    }
  });

  testWidgets('a single training reads in singular and trend gets a plus', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi(
      (_) async => _insights(trendKgPerWeek: 0.5, workoutsLast7Days: 1),
    );
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(_chartLabel('1 Training in 7 Tagen'), findsOneWidget);
    expect(find.text('+0,5 kg/Woche'), findsOneWidget);
  });

  testWidgets('empty dashboard shows short empty states', (tester) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _emptyInsights());
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    // „Check-in eintragen“ erscheint nur, wenn die Karte dorthin führt.
    await _pumpScreen(tester, model, onWeight: () {});

    expect(find.text('Noch kein Gewicht'), findsOneWidget);
    expect(find.text('Check-in eintragen'), findsOneWidget);
    expect(find.text('Noch kein Training diese Woche'), findsOneWidget);
    expect(find.textContaining('Ziel'), findsNothing);
    expect(find.textContaining('kg/Woche'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ein Gewicht von früher lädt zum heutigen Check-in ein', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _insights());
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    // Antippbare Karte (Übersicht): Einladung unter dem Alter.
    await _pumpScreen(tester, model, onWeight: () {});
    expect(find.text('vor 4 Tagen'), findsOneWidget);
    expect(find.text('Check-in eintragen'), findsOneWidget);

    // Ohne Ziel (Check-in-Tab) keine Einladung.
    await _pumpScreen(tester, model);
    expect(find.text('Check-in eintragen'), findsNothing);
  });

  group('„Check-in eintragen“ (Spec 9.1)', () {
    GainerPillButton invite(WidgetTester tester) =>
        tester.widget<GainerPillButton>(
          find.byKey(const ValueKey('overview-checkin')),
        );

    testWidgets('ist tonal, solange ein Training offen ist', (tester) async {
      _useTallView(tester);
      final api = _DashboardApi((_) async => _insights());
      final model = ProgressViewModel(InsightsRepository(api));
      addTearDown(model.dispose);
      addTearDown(api.close);

      await _pumpScreen(tester, model, onWeight: () {});

      expect(invite(tester).variant, GainerPillVariant.tonal);
      expect(countSignalSurfaces(tester).keys, 0);
    });

    testWidgets('ist ohne offenes Training die Signaltaste', (tester) async {
      _useTallView(tester);
      final api = _DashboardApi((_) async => _insights());
      final model = ProgressViewModel(InsightsRepository(api));
      addTearDown(model.dispose);
      addTearDown(api.close);
      var opened = 0;

      await _pumpScreen(
        tester,
        model,
        onWeight: () => opened++,
        checkInIsMainAction: true,
      );

      expect(invite(tester).variant, GainerPillVariant.filled);
      expect(countSignalSurfaces(tester).keys, 1);
      await tester.tap(find.byKey(const ValueKey('overview-checkin')));
      await tester.pumpAndSettle();
      expect(opened, 1);
    });

    testWidgets('fehlt mit einem Gewicht von heute', (tester) async {
      _useTallView(tester);
      final api = _DashboardApi((_) async => _insights());
      final model = ProgressViewModel(InsightsRepository(api));
      addTearDown(model.dispose);
      addTearDown(api.close);

      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.light,
          home: GainerScaffold(
            title: 'Kalender',
            children: [
              ListenableBuilder(
                listenable: model,
                builder: (context, _) => TodayWeightOverview(
                  viewModel: model,
                  today: _today(),
                  todayWeightKg: 81.2,
                  weightUnit: WeightUnit.kg,
                  onTap: () {},
                  checkInIsMainAction: true,
                ),
              ),
            ],
          ),
        ),
      );
      unawaited(model.load());
      await tester.pumpAndSettle();

      expect(find.text('81,2'), findsOneWidget);
      expect(find.text('Heute'), findsOneWidget);
      expect(find.byKey(const ValueKey('overview-checkin')), findsNothing);
    });
  });

  testWidgets('das Alter trägt seine Schwere als Form (Spec 3.4)', (
    tester,
  ) async {
    _useTallView(tester);
    Future<void> pumpAged(String date) async {
      final api = _DashboardApi(
        (_) async => _insights(
          weightSeries: [ApiWeightPoint(date: date, weightKg: 81.5)],
        ),
      );
      final model = ProgressViewModel(InsightsRepository(api));
      addTearDown(model.dispose);
      addTearDown(api.close);
      await _pumpScreen(tester, model);
    }

    const warning = ValueKey('overview-weight-age-warning');
    const error = ValueKey('overview-weight-age-error');

    await pumpAged('2026-10-17');
    expect(find.byKey(warning), findsNothing);
    expect(find.byKey(error), findsNothing);

    // 2 bis 6 Tage: Warndreieck.
    await pumpAged('2026-10-14');
    expect(find.byKey(warning), findsOneWidget);
    expect(find.byKey(error), findsNothing);

    // Ab 7 Tagen: Fehler-Achteck.
    await pumpAged('2026-10-11');
    expect(find.byKey(warning), findsNothing);
    expect(find.byKey(error), findsOneWidget);
  });

  testWidgets('der Trend steht als Chip mit Richtungspfeil im Kopf', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _insights(trendKgPerWeek: -0.4));
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model, onWeight: () {});

    final chip = find.byKey(const ValueKey('overview-weight-trend'));
    expect(
      find.descendant(of: chip, matching: find.text('−0,4 kg/Woche')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: chip,
        matching: find.byIcon(CupertinoIcons.arrow_down),
      ),
      findsOneWidget,
    );
    // Neben der Kennung, über der Anzeige.
    expect(
      tester.getCenter(chip).dy,
      lessThan(tester.getTopLeft(find.text('81,5')).dy),
    );
  });

  testWidgets('cards call their tap callbacks', (tester) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _insights());
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);
    final taps = <String>[];

    await _pumpScreen(
      tester,
      model,
      onWeight: () => taps.add('weight'),
      onTraining: () => taps.add('training'),
    );
    await tester.tap(findKennung('Gewicht'));
    await tester.tap(findKennung('Trainingsübersicht'));
    await tester.pumpAndSettle();

    expect(taps, ['weight', 'training']);
  });

  testWidgets('spinner shows until the first dashboard response arrives', (
    tester,
  ) async {
    _useTallView(tester);
    final gate = Completer<ApiDashboardInsights>();
    final api = _DashboardApi((_) => gate.future);
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: _Overview(model: model),
      ),
    );
    unawaited(model.load());
    await tester.pump();
    await tester.pump();

    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(find.text('Gewicht'), findsNothing);
    // Auch kein Abschnittskopf (Kennung).
    expect(findKennung('Gewicht'), findsNothing);

    gate.complete(_insights());
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoActivityIndicator), findsNothing);
    expect(findKennung('Gewicht'), findsOneWidget);
  });

  testWidgets('failed first load shows a safe error and retry recovers', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi((call) async {
      if (call == 1) throw StateError('offline');
      return _insights();
    });
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(
      find.text(
        'Fortschritt ist gerade nicht verfügbar. Bitte verbinde dich erneut.',
      ),
      findsOneWidget,
    );
    expect(find.text('Gewicht'), findsNothing);
    // Auch kein Abschnittskopf (Kennung).
    expect(findKennung('Gewicht'), findsNothing);

    await tester.tap(find.text('Erneut laden'));
    await tester.pumpAndSettle();

    expect(api.calls, 2);
    expect(
      find.text(
        'Fortschritt ist gerade nicht verfügbar. Bitte verbinde dich erneut.',
      ),
      findsNothing,
    );
    expect(findKennung('Gewicht'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cached values are not marked stale while refreshing', (
    tester,
  ) async {
    _useTallView(tester);
    final response = Completer<ApiDashboardInsights>();
    final api = _DashboardApi((_) => response.future);
    final model = ProgressViewModel(
      _CachedInsights(
        api,
        CachedDashboardInsights(
          value: _insights(trendKgPerWeek: -0.5),
          cachedAtUtc: DateTime.utc(2026, 10, 14, 8),
        ),
      ),
    );
    addTearDown(model.dispose);
    addTearDown(api.close);
    const hint = 'Gespeicherte Fortschrittsdaten · möglicherweise veraltet';

    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.forBrightness(Brightness.light),
        home: _Overview(model: model),
      ),
    );
    unawaited(model.load());
    await tester.pump();
    // Die gespeicherten Werte stehen schon da, ohne Hinweis.
    expect(find.text('81,5'), findsOneWidget);
    expect(find.text(hint), findsNothing);

    response.complete(_insights(trendKgPerWeek: -0.4));
    await tester.pumpAndSettle();
    expect(find.text(hint), findsNothing);
    expect(find.text('−0,4 kg/Woche'), findsOneWidget);
  });

  testWidgets('failed refresh keeps cached values visible and marked stale', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => throw StateError('offline'));
    final model = ProgressViewModel(
      _CachedInsights(
        api,
        CachedDashboardInsights(
          value: _insights(trendKgPerWeek: -0.5),
          cachedAtUtc: DateTime.utc(2026, 10, 14, 8),
        ),
      ),
    );
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(
      find.text('Gespeicherte Fortschrittsdaten · möglicherweise veraltet'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Fortschritt konnte nicht aktualisiert werden; gespeicherte Werte bleiben sichtbar.',
      ),
      findsOneWidget,
    );
    expect(find.text('81,5'), findsOneWidget);
    expect(find.text('vor 4 Tagen'), findsOneWidget);
    expect(find.text('−0,5 kg/Woche'), findsOneWidget);
    expect(find.text('Erneut laden'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('overview names missing bodyweight in text, not only color', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _insights(bodyweightMissing: true));
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(
      find.text('Für korrekte Werte fehlt ein Check-in mit Körpergewicht.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a single weight point shows the value without a chart', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi(
      (_) async => _insights(
        trendKgPerWeek: null,
        weightSeries: const [
          ApiWeightPoint(date: '2026-10-14', weightKg: 81.5),
        ],
      ),
    );
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(find.text('81,5'), findsOneWidget);
    expect(find.text('vor 4 Tagen'), findsOneWidget);
    expect(
      _chartLabel('Gewichtsverlauf. Mittwoch, 14. Oktober: 81,5 kg'),
      findsNothing,
    );
  });

  testWidgets('a goal inside the series is a dashed line with its period', (
    tester,
  ) async {
    _useTallView(tester);
    // Standardziel 82 kg liegt zwischen 81,5 und 82 kg.
    final api = _DashboardApi((_) async => _insights());
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(
      weightGoalPosition(_insights().weightSeries, 82),
      WeightGoalPosition.inRange,
    );
    expect(find.text('12. Okt. – 14. Okt.'), findsOneWidget);
    expect(find.text('Ziel 82 kg'), findsOneWidget);
    expect(
      _chartLabel(
        'Gewichtsverlauf, 2 Messungen, von Montag, 12. Oktober: 82 kg bis '
        'Mittwoch, 14. Oktober: 81,5 kg. Niedrigster Wert 81,5 kg, höchster '
        'Wert 82 kg. '
        'Ziel 82 kg.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('ein Ziel nahe am Verlauf steht als Linie mit Beschriftung', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi(
      (_) async => _insights(
        activeGoal: const ApiActiveGoalInsight(
          kind: 'cut',
          startWeightKg: 84,
          targetWeightKg: 81,
          startDate: '2026-09-01',
        ),
      ),
    );
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    // Die Beschriftung steht an der Linie im Verlauf, ohne Richtungspfeil.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('today-weight-chart-area')),
        matching: find.text('Ziel 81 kg'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('↓'), findsNothing);
    expect(find.text('12. Okt. – 14. Okt.'), findsOneWidget);
  });

  testWidgets('a goal outside the series points to where it lies', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi(
      (_) async => _insights(
        activeGoal: const ApiActiveGoalInsight(
          kind: 'cut',
          startWeightKg: 84,
          targetWeightKg: 78,
          startDate: '2026-09-01',
        ),
      ),
    );
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(find.text('Ziel 78 kg ↓'), findsOneWidget);
    expect(find.text('12. Okt. – 14. Okt.'), findsOneWidget);
  });

  testWidgets('weight chart paints a flat series', (tester) async {
    _useTallView(tester);
    final api = _DashboardApi(
      (_) async => _insights(
        trendKgPerWeek: null,
        weightSeries: const [
          ApiWeightPoint(date: '2026-10-10', weightKg: 80),
          ApiWeightPoint(date: '2026-10-11', weightKg: 80),
          ApiWeightPoint(date: '2026-10-12', weightKg: 80),
        ],
      ),
    );
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(
      _chartLabel(
        'Gewichtsverlauf, 3 Messungen, von Samstag, 10. Oktober: 80 kg bis '
        'Montag, 12. Oktober: 80 kg. Niedrigster Wert 80 kg, höchster Wert '
        '80 kg. '
        'Ziel 82 kg.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Gewichtskarte folgt der Kontoeinheit lbs', (tester) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _insights(trendKgPerWeek: -0.4));
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model, unit: WeightUnit.lbs, onWeight: () {});

    // 81,5 kg = 179,7 lbs; −0,4 kg = −0,9 lbs; 82 kg = 180,8 lbs
    expect(find.text('179,7'), findsOneWidget);
    expect(_chartLabel('179,7 Pfund'), findsOneWidget);
    expect(find.text('−0,9 lbs/Woche'), findsOneWidget);
    expect(find.text('Ziel 180,8 lbs'), findsOneWidget);
    expect(find.textContaining('kg/Woche'), findsNothing);
  });

  testWidgets('ohne Ziel ist die Gewichtskarte kein Button und ohne Pfeil', (
    tester,
  ) async {
    _useTallView(tester);
    final api = _DashboardApi((_) async => _insights(trendKgPerWeek: -0.4));
    final model = ProgressViewModel(InsightsRepository(api));
    addTearDown(model.dispose);
    addTearDown(api.close);

    await _pumpScreen(tester, model);

    expect(findKennung('Gewicht'), findsOneWidget);
    for (final button in [CupertinoButton, GainerPressable]) {
      expect(
        find.ancestor(
          of: findKennung('Gewicht'),
          matching: find.byType(button),
        ),
        findsNothing,
      );
    }
    expect(find.byIcon(CupertinoIcons.chevron_forward), findsNothing);
  });

  test('formats German numbers with grouping and comma', () {
    expect(formatGermanNumber(2350, maxDecimals: 0), '2.350');
    expect(formatGermanNumber(81.54, maxDecimals: 1), '81,5');
    expect(formatGermanNumber(-0.4, maxDecimals: 1), '−0,4');
  });
}

Finder _chartLabel(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

void _useGoldenPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void _useTallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Beide Übersichtskarten wie in der Tagesansicht von heute.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.model,
    this.onWeight,
    this.onTraining,
    this.unit = WeightUnit.kg,
    this.checkInIsMainAction = false,
  });

  final ProgressViewModel model;
  final WeightUnit unit;
  final VoidCallback? onWeight;
  final VoidCallback? onTraining;
  final bool checkInIsMainAction;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => GainerScaffold(
      title: 'Kalender',
      children: [
        TodayWeightOverview(
          viewModel: model,
          today: _today(),
          weightUnit: unit,
          onTap: onWeight,
          checkInIsMainAction: checkInIsMainAction,
        ),
        const SizedBox(height: 16),
        TodayTrainingOverview(
          viewModel: model,
          weightUnit: unit,
          onTap: onTraining,
        ),
      ],
    ),
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  ProgressViewModel model, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  VoidCallback? onWeight,
  VoidCallback? onTraining,
  WeightUnit unit = WeightUnit.kg,
  bool checkInIsMainAction = false,
}) async {
  await tester.pumpWidget(
    CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: GainerTheme.forBrightness(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: _Overview(
        model: model,
        onWeight: onWeight,
        onTraining: onTraining,
        unit: unit,
        checkInIsMainAction: checkInIsMainAction,
      ),
    ),
  );
  unawaited(model.load());
  await tester.pumpAndSettle();
}

ApiDashboardInsights _insights({
  List<ApiWeightPoint> weightSeries = const [
    ApiWeightPoint(date: '2026-10-12', weightKg: 82),
    ApiWeightPoint(date: '2026-10-14', weightKg: 81.5),
  ],
  double? trendKgPerWeek = 0.25,
  ApiActiveGoalInsight? activeGoal,
  bool bodyweightMissing = false,
  int workoutsLast7Days = 4,
  ApiBodyCompositionInsights? bodyComposition,
}) => ApiDashboardInsights(
  asOfRevision: 7,
  from: '2026-09-16',
  through: '2026-10-16',
  weightSeries: weightSeries,
  latestWeight: weightSeries.isEmpty ? null : weightSeries.last,
  sevenDayWeight: const ApiWeightInsights(
    unit: 'kg',
    expectedDays: 7,
    observedDays: 2,
    coverage: .29,
    averageKg: 81.2,
  ),
  weight: ApiWeightInsights(
    unit: 'kg',
    expectedDays: 30,
    observedDays: 3,
    coverage: .1,
    averageKg: 81.8,
    trendKgPerWeek: trendKgPerWeek,
  ),
  nutrition: const ApiNutritionInsights(
    expectedDays: 30,
    observedDays: 9,
    coverage: .53,
    mealDiaryDays: 9,
    legacyCheckInDays: 0,
    caloriesKcal: ApiMetricAverage(value: 2350.4, observedDays: 9),
    proteinGrams: ApiMetricAverage(value: 145.2, observedDays: 9),
    carbohydrateGrams: ApiMetricAverage(observedDays: 9),
    fatGrams: ApiMetricAverage(observedDays: 9),
  ),
  training: ApiTrainingInsights(
    workoutCount: 12,
    volumeKgRepetitions: 4200.4,
    volumeAlgorithmVersion: 'training-volume-v2',
    estimatedOneRepMaxAlgorithmVersion: 'e1rm-epley-v2',
    volumeUnit: 'kg-repetitions',
    bestSet: null,
    bodyweightMissing: bodyweightMissing,
  ),
  workoutsLast7Days: workoutsLast7Days,
  bodyComposition: bodyComposition,
  activeGoal:
      activeGoal ??
      const ApiActiveGoalInsight(
        kind: 'cut',
        startWeightKg: 78,
        targetWeightKg: 82,
        startDate: '2026-09-01',
      ),
);

ApiDashboardInsights _emptyInsights() => const ApiDashboardInsights(
  asOfRevision: 0,
  from: '2026-09-16',
  through: '2026-10-16',
  weightSeries: [],
  sevenDayWeight: ApiWeightInsights(
    unit: 'kg',
    expectedDays: 7,
    observedDays: 0,
    coverage: 0,
  ),
  weight: ApiWeightInsights(
    unit: 'kg',
    expectedDays: 30,
    observedDays: 0,
    coverage: 0,
  ),
  nutrition: ApiNutritionInsights(
    expectedDays: 30,
    observedDays: 0,
    coverage: 1.4,
    mealDiaryDays: 0,
    legacyCheckInDays: 0,
    caloriesKcal: ApiMetricAverage(observedDays: 0),
    proteinGrams: ApiMetricAverage(observedDays: 0),
    carbohydrateGrams: ApiMetricAverage(observedDays: 0),
    fatGrams: ApiMetricAverage(observedDays: 0),
  ),
  training: ApiTrainingInsights(
    workoutCount: 0,
    volumeKgRepetitions: 0,
    volumeAlgorithmVersion: 'training-volume-v2',
    estimatedOneRepMaxAlgorithmVersion: 'e1rm-epley-v2',
    volumeUnit: 'kg-repetitions',
    bestSet: null,
    bodyweightMissing: false,
  ),
  workoutsLast7Days: 0,
);

class _DashboardApi extends ApiClient {
  _DashboardApi(this.onLoad)
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('http://127.0.0.1:5099'),
          allowInsecureLoopbackForDevelopment: true,
        ),
      );

  final Future<ApiDashboardInsights> Function(int call) onLoad;
  int calls = 0;

  @override
  Future<ApiDashboardInsights> getDashboardInsights({
    int days = 30,
    DateTime? through,
  }) {
    calls++;
    return onLoad(calls);
  }
}

class _CachedInsights extends InsightsRepository {
  _CachedInsights(super.api, this.cached);

  final CachedDashboardInsights cached;

  @override
  Future<CachedDashboardInsights?> readCachedDashboard({int days = 30}) async =>
      cached;
}
