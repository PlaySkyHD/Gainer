import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_feature.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_hrv_measurement_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_settings_screen.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';

import '../../support/legacy_preferences.dart';
import '../../support/personal_data_support.dart';
import '../training/training_test_support.dart' hide testId;
import 'cardio_test_support.dart';

void main() {
  late CardioHarness harness;

  setUp(() async {
    harness = await CardioHarness.create();
  });

  tearDown(() async => harness.dispose());

  Future<void> openSettings(WidgetTester tester) async {
    phoneSize(tester, height: 1200);
    // „Persönliche Daten“ laden wie in der App vor dem ersten Screen.
    await tester.runAsync(() async => harness.personalData?.ready);
    await tester.pumpWidget(
      trainingTestApp(
        home: CardioSettingsScreen(preferences: harness.repository.preferences),
      ),
    );
    await settle(tester);
  }

  Future<CardioPreferenceValues> stored(WidgetTester tester) async =>
      (await tester.runAsync(harness.repository.preferences.read))!;

  /// Speichert Angaben in „Persönliche Daten“ wie die Seite.
  Future<void> saveProfile(WidgetTester tester, UserProfile values) async {
    await tester.runAsync(
      () => saveProfileValues(harness.personalData!, values),
    );
    await settle(tester);
  }

  group('mit „Persönliche Daten“', () {
    setUp(() async {
      await harness.dispose();
      harness = await CardioHarness.create(personalData: true);
    });

    testWidgets('Herzdaten folgen „Persönliche Daten“ sofort: Schätzung aus '
        'dem Geburtsdatum, Max-HF und Ruhepuls nach Karvonen; die Zeile '
        'öffnet die Seite', (tester) async {
      await openSettings(tester);
      // Am 18.10.2026 ist, wer am 18.10.1986 geboren ist, 40: 208 − 28 = 180.
      await saveProfile(tester, const UserProfile(birthDate: '1986-10-18'));
      expect(find.text('180 bpm max.'), findsOneWidget);
      await scrollIntoView(tester, find.text('108–126 bpm'));
      expect(find.text('108–126 bpm'), findsOneWidget);

      // Eingetragene Werte gehen vor; mit Ruhepuls rechnen die Zonen nach
      // Karvonen.
      await saveProfile(
        tester,
        const UserProfile(maxHeartRateBpm: 190, restingHeartRateBpm: 60),
      );
      await scrollIntoView(tester, find.text('138–151 bpm'));
      expect(find.text('138–151 bpm'), findsOneWidget);
      expect((await stored(tester)).maxHeartRate, 190);

      final heartData = find.byKey(
        const ValueKey('cardio-settings-heart-data'),
      );
      await scrollIntoView(tester, heartData);
      await tester.tap(heartData);
      await settle(tester);
      expect(find.byType(PersonalDataScreen), findsOneWidget);
    });
  });

  testWidgets('ohne Profil gelten die alten Pulswerte, geschrieben werden '
      'sie nie mehr', (tester) async {
    await tester.runAsync(
      () => seedCardioPreferences(
        harness.repository.preferences,
        const CardioPreferenceValues(maxHeartRate: 190, age: 34),
      ),
    );
    await openSettings(tester);
    expect(find.text('190 bpm max.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cardio-settings-alerts')));
    await settle(tester);

    final raw = await tester.runAsync(
      () => harness.store.readSyncMetadata(cardioPreferencesKey),
    ) as Map;
    expect(raw['alertsEnabled'], isFalse);
    expect((raw['maxHeartRate'], raw['age']), (190, 34));
    expect(raw.containsKey('restingHeartRate'), isFalse);
  });

  // „Herzdaten“ stapeln über 1,3, die Feldzeilen über 1,5; Textgröße 2,0
  // prüft cardio_overflow_test.dart.
  for (final scale in [1.3, 1.5]) {
    testWidgets('Textgröße $scale läuft nicht über', (tester) async {
      await tester.runAsync(
        () => seedCardioPreferences(
          harness.repository.preferences,
          const CardioPreferenceValues(
            maxHeartRate: 190,
            age: 40,
            restingHeartRate: 60,
          ),
        ),
      );
      phoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: CardioSettingsScreen(
            preferences: harness.repository.preferences,
          ),
        ),
      );
      await settle(tester);

      for (final finder in [
        find.byKey(const ValueKey('cardio-settings-heart-data')),
        find.byKey(const ValueKey('cardio-settings-strength-heart-rate')),
        find.text('Puls im Krafttraining aufzeichnen'),
        find.byKey(const ValueKey('cardio-settings-templates')),
        find.byKey(const ValueKey('cardio-settings-offer')),
        find.byKey(const ValueKey('cardio-settings-weekly')),
        find.byKey(const ValueKey('cardio-settings-alerts')),
        find.byKey(const ValueKey('cardio-settings-voice')),
        find.byKey(const ValueKey('cardio-settings-voice-interval')),
        find.text('Zone 5'),
      ]) {
        await scrollIntoView(tester, finder);
        expect(finder, findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('Alarm, Aufwärmzeit, Puls im Krafttraining und Auto-Pause '
      'werden gespeichert', (tester) async {
    await openSettings(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-settings-alerts')));
    await settle(tester);
    // Von 3 auf 5 min.
    await tester.ensureVisible(
      find.byKey(const ValueKey('cardio-warmup-more')),
    );
    await tester.tap(find.byKey(const ValueKey('cardio-warmup-more')));
    await settle(tester);
    final values = await stored(tester);
    expect(values.alertsEnabled, isFalse);
    expect(values.warmupSeconds, 300);

    // Puls im Krafttraining: Standard an; Aus lässt die Cardio-Werte stehen.
    final strength = find.byKey(
      const ValueKey('cardio-settings-strength-heart-rate'),
    );
    await scrollIntoView(tester, strength);
    expect(tester.widget<GainerSwitch>(strength).value, isTrue);
    await tester.tap(strength);
    await settle(tester);
    final preferences = harness.repository.preferences;
    expect(await tester.runAsync(preferences.readStrengthHeartRate), isFalse);
    expect((await stored(tester)).warmupSeconds, 300);

    // Auto-Pause (#823): Standard aus.
    final autoPause = find.byKey(const ValueKey('cardio-settings-auto-pause'));
    await scrollIntoView(tester, autoPause);
    expect(tester.widget<GainerSwitch>(autoPause).value, isFalse);
    await tester.tap(autoPause);
    await settle(tester);
    final saved = await tester.runAsync(
      () => CardioPreferences(store: harness.store).readOutdoor(),
    );
    expect(saved!.autoPauseEnabled, isTrue);
  });

  testWidgets('Wochenziel: 30 bis 600, Standard 150', (tester) async {
    await openSettings(tester);
    final field = find.byKey(const ValueKey('cardio-settings-weekly'));
    expect(tester.widget<CupertinoTextField>(field).controller!.text, '150');

    await tester.enterText(field, '240');
    await settle(tester);
    expect((await stored(tester)).weeklyTargetMinutes, 240);

    await tester.enterText(field, '10');
    await settle(tester);
    expect(find.text('Erlaubt sind 30 bis 600.'), findsOneWidget);
    expect((await stored(tester)).weeklyTargetMinutes, 240);

    await tester.enterText(field, '601');
    await settle(tester);
    expect(find.text('Erlaubt sind 30 bis 600.'), findsOneWidget);
    expect((await stored(tester)).weeklyTargetMinutes, 240);
  });

  testWidgets('HRV-Messung ist nur mit Check-in erreichbar', (tester) async {
    await openSettings(tester);
    expect(find.byKey(const ValueKey('cardio-settings-hrv')), findsNothing);

    var id = 900;
    final feature = CardioFeature(
      repository: harness.repository,
      session: harness.controller,
      health: harness.feature.health,
      body: BodyRepository(store: harness.store, ids: () => testId(id++)),
    );
    phoneSize(tester, height: 1400);
    await tester.pumpWidget(
      trainingTestApp(
        home: CardioSettingsScreen(
          preferences: harness.repository.preferences,
          feature: feature,
        ),
      ),
    );
    await settle(tester);
    expect(find.text('HRV-Messung'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cardio-settings-hrv')));
    await settle(tester);
    expect(find.byType(HrvMeasurementScreen), findsOneWidget);
  });
}
