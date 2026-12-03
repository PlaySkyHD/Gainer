import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/check_in_today_panel.dart';

import '../training/training_test_support.dart';

/// Zustand von heute oben im Check-in (R5 E #9): ohne Eintrag das Panel
/// „Heute noch nicht gewogen“, mit Eintrag die Kopfzeile „Heute erfasst“
/// des Gewichtspanels (Council R4 N4).
final _now = DateTime(2026, 12, 3, 7, 30);

Future<void> _pumpChild(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    trainingTestApp(
      home: CupertinoPageScaffold(
        child: SafeArea(
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pump(
  WidgetTester tester, {
  ({String date, double weightKg})? latest,
  WeightUnit unit = WeightUnit.kg,
  VoidCallback? onOpen,
}) => _pumpChild(
  tester,
  CheckInTodayPanel(
    latest: latest,
    now: _now,
    unit: unit,
    onOpen: onOpen ?? () {},
  ),
);

Future<void> _pumpRecorded(
  WidgetTester tester, {
  required double todayKg,
  WeightUnit unit = WeightUnit.kg,
  VoidCallback? onEdit,
}) => _pumpChild(
  tester,
  CheckInRecordedHeader(weightKg: todayKg, unit: unit, onEdit: onEdit ?? () {}),
);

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

  group('Kopfzeile „Heute erfasst“', () {
    testWidgets('Haken-Quadrat und tonale Taste, kein Signal und keine '
        'eigene Anzeige', (tester) async {
      var opened = 0;
      await _pumpRecorded(tester, todayKg: 82.4, onEdit: () => opened++);

      expect(find.text('Heute erfasst'), findsOneWidget);
      expect(find.byKey(CheckInRecordedHeader.doneMarkKey), findsOneWidget);
      // Das Gewicht zeigt die Anzeige des Gewichtspanels darunter.
      expect(find.byType(GainerReadout), findsNothing);
      expect(find.byType(GainerCard), findsNothing);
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
      await _pumpRecorded(tester, todayKg: 82.4);

      expect(
        tester.getSemantics(find.byKey(CheckInRecordedHeader.summaryKey)),
        matchesSemantics(label: 'Heute erfasst, 82,4 Kilogramm'),
      );
      expect(
        tester.getSemantics(_edit),
        isSemantics(label: 'Bearbeiten', isButton: true, hasTapAction: true),
      );
    });

    testWidgets('in lbs mit „Pfund“ für VoiceOver', (tester) async {
      await _pumpRecorded(tester, todayKg: 82.4, unit: WeightUnit.lbs);

      expect(
        tester.getSemantics(find.byKey(CheckInRecordedHeader.summaryKey)).label,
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
          latest: null,
          now: _now,
          unit: WeightUnit.kg,
          onOpen: null,
        ),
      ),
    );

    expect(tester.widget<GainerPillButton>(_empty).onPressed, isNull);
  });
}
