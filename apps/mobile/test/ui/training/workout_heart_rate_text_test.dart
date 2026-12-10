import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/ui/features/training/workout_heart_rate_text.dart';

import '../cardio/cardio_test_support.dart';

void main() {
  final now = DateTime.utc(2026, 10, 18, 9, 30);
  late FakeHeartRate platform;

  setUp(() {
    platform = FakeHeartRate()
      ..latestBpm = 128
      ..latestAt = now.subtract(const Duration(seconds: 2));
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: WorkoutHeartRateText(platform: platform, now: () => now),
        ),
      ),
    );
    await tester.pump();
  }

  const row = ValueKey('workout-heart-rate');

  testWidgets('zeigt den frischen Puls der verbundenen Quelle', (tester) async {
    await pump(tester);

    expect(find.byKey(row), findsOneWidget);
    expect(find.text('128 bpm'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Puls 128 Schläge pro Minute'),
      findsOneWidget,
    );
    // Nur der Status, keine Messwerte.
    expect(platform.statusReads, greaterThan(0));
  });

  testWidgets('folgt dem Puls jede Sekunde', (tester) async {
    await pump(tester);
    platform
      ..latestBpm = 131
      ..latestAt = now;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('131 bpm'), findsOneWidget);
  });

  testWidgets('ohne Verbindung zeigt sie nichts', (tester) async {
    platform.connection = HeartRateConnectionState.reconnecting;
    await pump(tester);

    expect(find.byKey(row), findsNothing);
  });

  testWidgets('solange die Uhr verbunden ist, zählt das Alter des Werts '
      'nicht', (tester) async {
    // Uhrwerte kommen bis zu 60 s spät an (#803); die Anzeige bleibt.
    platform
      ..sensorId = appleWatchSensorId
      ..latestAt = now.subtract(const Duration(seconds: 45));
    await pump(tester);

    expect(find.text('128 bpm'), findsOneWidget);
  });

  testWidgets('ein Gurtwert älter als 10 s verschwindet, auch verbunden', (
    tester,
  ) async {
    // Ohne Hautkontakt bleibt der Gurt verbunden, misst aber nichts.
    platform.latestAt = now.subtract(const Duration(seconds: 10));
    await pump(tester);
    expect(find.text('128 bpm'), findsOneWidget);

    platform.latestAt = now.subtract(const Duration(seconds: 11));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byKey(row), findsNothing);
  });

  testWidgets('verbunden, aber noch ohne Wert zeigt sie nichts', (
    tester,
  ) async {
    platform.latestBpm = null;
    await pump(tester);

    expect(find.byKey(row), findsNothing);
  });

  testWidgets('ein Fehler der Quelle blendet den Puls aus', (tester) async {
    await pump(tester);
    expect(find.byKey(row), findsOneWidget);

    platform.problem = BluetoothProblem.poweredOff;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.byKey(row), findsNothing);
  });
}
