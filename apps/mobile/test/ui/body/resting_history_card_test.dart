import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/resting_history_card.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_progress_charts.dart';

import '../core/kennung_finder.dart';
import '../training/training_test_support.dart';

void main() {
  // 320 pt breit: „zuletzt …“ und die Legenden konkurrieren um die Breite.
  for (final scale in [1.3, 2.0]) {
    for (final pending in [false, true]) {
      testWidgets('Ruhewerte laufen bei Textgröße $scale nicht über '
          '(wartet auf Check-in: $pending)', (tester) async {
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          trainingTestApp(
            textScale: scale,
            home: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RestingHistoryCard(
                today: DateTime(2026, 10, 20),
                entries: [
                  const RestingEntry(
                    localDate: '2026-10-10',
                    restingHeartRateBpm: 61,
                    restingHrvMs: 44,
                  ),
                  RestingEntry(
                    localDate: '2026-10-20',
                    restingHeartRateBpm: 57,
                    restingHrvMs: 55,
                    isPending: pending,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('HRV 55 ms'), findsOneWidget);
        expect(find.text('Ruhepuls 57 bpm'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Kopf als Sans-Titel „Ruhewerte“, Ruhepuls gestrichelt neben '
      'durchgezogener HRV', (tester) async {
    await tester.pumpWidget(
      trainingTestApp(
        home: SingleChildScrollView(
          child: RestingHistoryCard(
            today: DateTime(2026, 10, 20),
            entries: const [
              RestingEntry(
                localDate: '2026-10-10',
                restingHeartRateBpm: 61,
                restingHrvMs: 44,
              ),
              RestingEntry(
                localDate: '2026-10-20',
                restingHeartRateBpm: 57,
                restingHrvMs: 55,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(findKennung('Ruhewerte'), findsOneWidget);
    // Abschnittsköpfe sind seit R5 Sans-Titel (D.3), keine Kennungen.
    expect(find.byType(GainerKennung), findsNothing);
    final chart = tester.widget<CardioLineChart>(find.byType(CardioLineChart));
    expect(chart.series.map((series) => series.dashed), [false, true]);
    // Die Legende zeigt die Linienform wie das Diagramm.
    expect(find.byKey(const ValueKey('resting-legend-dashed')), findsOneWidget);
    expect(find.byKey(const ValueKey('resting-legend-solid')), findsOneWidget);
  });
}
