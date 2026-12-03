import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/check_in_today_panel.dart';

import '../training/training_test_support.dart';

/// Zustand von heute oben im Check-in (R5 E #9).
final _now = DateTime(2026, 12, 3, 7, 30);

Future<void> _pump(
  WidgetTester tester, {
  double? todayKg,
  ({String date, double weightKg})? latest,
  WeightUnit unit = WeightUnit.kg,
  VoidCallback? onOpen,
}) async {
  await tester.pumpWidget(
    trainingTestApp(
      home: CupertinoPageScaffold(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: CheckInTodayPanel(
              todayWeightKg: todayKg,
              latest: latest,
              now: _now,
              unit: unit,
              onOpen: onOpen ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

final _empty = find.byKey(const ValueKey('body-today-empty'));
final _edit = find.byKey(const ValueKey('body-today-edit'));

void main() {
  group('ohne Eintrag heute', () {
    testWidgets('Titel, letztes Gewicht und die Signaltaste', (tester) async {
      var opened = 0;
      await _pump(
        tester,
        latest: (date: '2026-12-02', weightKg: 82.5),
        onOpen: () => opened++,
      );

      expect(find.text('Heute noch nicht gewogen'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Heute noch nicht gewogen')),
        matchesSemantics(label: 'Heute noch nicht gewogen', isHeader: true),
      );
      expect(find.text('zuletzt 82,5 kg · gestern'), findsOneWidget);
      final button = tester.widget<GainerPillButton>(_empty);
      expect(button.label, 'Check-in eintragen');
      expect(button.variant, GainerPillVariant.filled);
      expect(button.expand, isTrue);
      expect(_edit, findsNothing);

      await tester.tap(_empty);
      expect(opened, 1);
    });

    testWidgets('älteres Gewicht nennt die Tage', (tester) async {
      await _pump(tester, latest: (date: '2026-11-29', weightKg: 82.5));

      expect(find.text('zuletzt 82,5 kg · vor 4 Tagen'), findsOneWidget);
    });

    testWidgets('ohne früheres Gewicht keine Zeile „zuletzt“', (tester) async {
      await _pump(tester);

      expect(find.textContaining('zuletzt'), findsNothing);
      expect(_empty, findsOneWidget);
    });

    testWidgets('Kontoeinheit lbs', (tester) async {
      await _pump(
        tester,
        latest: (date: '2026-12-02', weightKg: 82.5),
        unit: WeightUnit.lbs,
      );

      expect(find.text('zuletzt 181,9 lbs · gestern'), findsOneWidget);
    });
  });

  group('mit Eintrag heute', () {
    testWidgets('Haken-Quadrat, Anzeige und tonale Taste, kein Signal', (
      tester,
    ) async {
      var opened = 0;
      await _pump(tester, todayKg: 82.4, onOpen: () => opened++);

      expect(find.text('Heute erfasst'), findsOneWidget);
      expect(find.byKey(CheckInTodayPanel.doneMarkKey), findsOneWidget);
      final readout = tester.widget<GainerReadout>(find.byType(GainerReadout));
      expect(readout.value, '82,4');
      expect(readout.unit, 'kg');
      expect(readout.size, GainerReadoutSize.m);
      final button = tester.widget<GainerPillButton>(_edit);
      expect(button.label, 'Bearbeiten');
      expect(button.variant, GainerPillVariant.tonal);
      expect(_empty, findsNothing);
      expect(find.byType(GainerSignalSurface), findsNothing);

      await tester.tap(_edit);
      expect(opened, 1);
    });

    testWidgets('VoiceOver liest Zustand und Gewicht als ein Element', (
      tester,
    ) async {
      await _pump(tester, todayKg: 82.4);

      expect(
        tester.getSemantics(find.byKey(CheckInTodayPanel.summaryKey)),
        matchesSemantics(label: 'Heute erfasst, 82,4 Kilogramm'),
      );
      expect(
        tester.getSemantics(_edit),
        containsSemantics(
          label: 'Bearbeiten',
          isButton: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets('in lbs mit „Pfund“ für VoiceOver', (tester) async {
      await _pump(tester, todayKg: 82.4, unit: WeightUnit.lbs);

      expect(
        tester.getSemantics(find.byKey(CheckInTodayPanel.summaryKey)).label,
        'Heute erfasst, 181,7 Pfund',
      );
    });
  });

  testWidgets('ohne Aktion (beim Sichern) ist die Taste deaktiviert', (
    tester,
  ) async {
    await tester.pumpWidget(
      trainingTestApp(
        home: CheckInTodayPanel(
          todayWeightKg: null,
          latest: null,
          now: _now,
          unit: WeightUnit.kg,
          onOpen: null,
        ),
      ),
    );

    expect(tester.widget<GainerPillButton>(_empty).onPressed, isNull);
    expect(
      tester.getSemantics(_empty).hasFlag(SemanticsFlag.isEnabled),
      isFalse,
    );
  });
}
