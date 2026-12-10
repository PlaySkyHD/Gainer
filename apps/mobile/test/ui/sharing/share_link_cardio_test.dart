import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/share_link_api_models.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_feature.dart';
import 'package:gainer_mobile/ui/features/sharing/share_link_sheet.dart';

import '../cardio/cardio_test_support.dart';
import '../training/training_test_support.dart';
import 'share_link_test_support.dart';

final _share = find.byKey(const ValueKey('cardio-detail-share'));

bool _switchValue(WidgetTester tester, String key) => tester
    .widget<GainerSwitch>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(GainerSwitch),
      ),
    )
    .value;

/// Teilen aus dem Cardio-Detail (#844): Taste nur mit Strecke oder Distanz,
/// Puls standardmäßig aus, Hinweis zum Verdecken nur mit Strecke. Strecke und
/// Werte sind synthetisch.
void main() {
  late CardioHarness harness;
  final start = DateTime.utc(2026, 12, 8, 7);

  setUp(() async {
    harness = await CardioHarness.create(now: shareNow);
  });

  tearDown(() async => harness.dispose());

  Future<CardioSession> seed(
    WidgetTester tester, {
    CardioActivityType type = CardioActivityType.running,
    double? distanceKm = 5.2,
    bool track = true,
    bool heartRate = true,
  }) async {
    final end = start.add(const Duration(minutes: 30));
    final session = await tester.runAsync(
      () => harness.repository.saveFinished(
        CardioSession(
          sessionId: harness.repository.newSessionId(),
          activityType: type,
          startedAtUtc: start,
          endedAtUtc: end,
          heartRateBpm: heartRate ? [for (var i = 0; i < 360; i++) 140] : [],
          rrIntervalsMs: const [],
          distanceKm: distanceKm,
          energyKcal: 380,
          energyMethod: UnitEnergyMethod.watch,
          trackStats: track ? CardioTrackStats(elevationGainM: 20) : null,
          createdAtUtc: end,
          updatedAtUtc: end,
        ),
        track: track
            ? GpsTrack([
                for (var i = 0; i < 20; i++)
                  GpsTrackPoint(
                    offsetMs: i * 90000,
                    latitudeE6: i * 2500,
                    longitudeE6: 0,
                  ),
              ])
            : null,
      ),
    );
    harness.now = shareNow;
    return session!;
  }

  Future<void> openDetail(
    WidgetTester tester,
    CardioSession session,
    ShareLinkTestBed? bed,
  ) async {
    phoneSize(tester, height: 1400);
    await tester.pumpWidget(
      trainingTestApp(
        home: CardioDetailScreen(
          feature: CardioFeature(
            repository: harness.repository,
            session: harness.controller,
            health: harness.healthExporter,
            shareLinks: bed?.feature,
          ),
          sessionId: session.sessionId,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(_share);
    await tester.pumpAndSettle();
  }

  testWidgets('Lauf mit Strecke: Hinweis, Puls und Notizen aus', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    final session = await seed(tester);
    await openDetail(tester, session, bed);

    expect(
      tester.getSemantics(_share),
      matchesSemantics(
        label: 'Teilen',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    await openSheet(tester);

    expect(find.text('Cardio · Laufen · Di., 8. Dez.'), findsOneWidget);
    expect(find.text(ShareLinkKind.cardioRouteContents), findsOneWidget);
    expect(find.text(ShareLinkTexts.routeHidden), findsOneWidget);
    expect(_switchValue(tester, 'share-link-notes'), isFalse);
    expect(_switchValue(tester, 'share-link-heart-rate'), isFalse);
    expect(find.byKey(const ValueKey('share-link-body-weight')), findsNothing);
    expect(find.byKey(const ValueKey('share-link-meals')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('share-link-create')));
    await tester.pumpAndSettle();

    final draft = bed.repository.drafts.single;
    expect(draft.target.kind, ShareLinkKind.cardio);
    expect(draft.target.cardioSessionId, session.sessionId);
    expect(ApiShareLinkRequest(draft).toJson(), {
      'kind': 'cardio',
      'workoutId': null,
      'localDate': null,
      'cardioSessionId': session.sessionId,
      'expiresInDays': 30,
      'includeNotes': false,
      'includeBodyWeight': false,
      'includeMeals': false,
      'includeHeartRate': false,
      'displayName': null,
    });
    expect(find.byKey(const ValueKey('share-link-url')), findsOneWidget);
  });

  testWidgets('Puls und Notizen eingeschaltet gehen mit', (tester) async {
    // Die Shell-Frage würde „kein Puls“ antworten; das Sheet fragt sie nicht.
    final bed = ShareLinkTestBed(heartRate: false);
    final session = await seed(tester);
    await openDetail(tester, session, bed);
    await openSheet(tester);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('share-link-heart-rate')),
        matching: find.byType(GainerSwitch),
      ),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('share-link-notes')),
        matching: find.byType(GainerSwitch),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('share-link-create')));
    await tester.pumpAndSettle();

    final json = ApiShareLinkRequest(bed.repository.drafts.single).toJson();
    expect(json['includeHeartRate'], isTrue);
    expect(json['includeNotes'], isTrue);
    expect(
      bed.heartRateTargets,
      isEmpty,
      reason: 'das Detail kennt die Pulsdaten der Einheit',
    );
  });

  testWidgets('Distanz ohne Strecke und ohne Puls: feste Zeile ohne Hinweis', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    final session = await seed(
      tester,
      type: CardioActivityType.indoorCycling,
      track: false,
      heartRate: false,
    );
    await openDetail(tester, session, bed);
    await openSheet(tester);

    expect(find.text('Cardio · Rad-Ergometer · Di., 8. Dez.'), findsOneWidget);
    expect(find.text('Distanz, Tempo, Energie'), findsOneWidget);
    expect(find.text(ShareLinkTexts.routeHidden), findsNothing);
    expect(find.byKey(const ValueKey('share-link-heart-rate')), findsNothing);
    expect(find.byKey(const ValueKey('share-link-notes')), findsOneWidget);
  });

  testWidgets('Ohne Strecke und ohne Distanz fehlt „Teilen“', (tester) async {
    final session = await seed(
      tester,
      type: CardioActivityType.elliptical,
      distanceKm: null,
      track: false,
    );
    await openDetail(tester, session, ShareLinkTestBed());

    expect(_share, findsNothing);
  });

  testWidgets('Ohne Teilen-Links des Kontos fehlt „Teilen“', (tester) async {
    final session = await seed(tester);
    await openDetail(tester, session, null);

    expect(_share, findsNothing);
  });

  testWidgets('Noch nicht beim Server: eigener Text, neuer Versuch möglich', (
    tester,
  ) async {
    final bed = ShareLinkTestBed()
      ..repository.createFailure = ShareLinkFailure.notFound;
    final session = await seed(tester);
    await openDetail(tester, session, bed);
    await openSheet(tester);

    await tester.tap(find.byKey(const ValueKey('share-link-create')));
    await tester.pumpAndSettle();

    expect(find.text(ShareLinkTexts.cardioMissing), findsOneWidget);
    expect(
      find.text(
        'Die Einheit oder ihre Strecke ist noch nicht beim Server. '
        'Bitte gleich noch einmal versuchen.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<GainerPillButton>(
            find.byKey(const ValueKey('share-link-create')),
          )
          .onPressed,
      isNotNull,
    );
  });

  test('Standard: Puls nur bei Cardio aus', () {
    expect(ShareLinkKind.cardio.defaultContents.heartRate, isFalse);
    expect(ShareLinkKind.workout.defaultContents.heartRate, isTrue);
    expect(ShareLinkKind.day.defaultContents.heartRate, isTrue);
  });
}
