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

    testWidgets('keine Eingaben für Alter, Maximalpuls und Ruhepuls mehr, '
        'stattdessen die Zeile „Herzdaten“', (tester) async {
      await openSettings(tester);

      expect(find.byType(CupertinoTextField), findsOneWidget); // Wochenziel
      for (final gone in ['Alter', 'Maximalpuls', 'Ruhepuls']) {
        expect(find.text(gone), findsNothing);
      }
      expect(find.text('Herzdaten'), findsOneWidget);
      expect(find.text('nicht eingetragen'), findsOneWidget);
      expect(
        find.textContaining('Trage unter „Persönliche Daten“'),
        findsOneWidget,
      );
    });

    testWidgets('Zonen rechnen mit der Max-HF 180 aus dem Profil', (
      tester,
    ) async {
      await openSettings(tester);
      await saveProfile(tester, const UserProfile(maxHeartRateBpm: 180));

      expect(find.text('180 bpm max.'), findsOneWidget);
      // 50/60/70/80/90/100 % von 180.
      for (final bounds in [
        '90–108 bpm',
        '108–126 bpm',
        '126–144 bpm',
        '144–162 bpm',
        '162–180 bpm',
      ]) {
        await scrollIntoView(tester, find.text(bounds));
        expect(find.text(bounds), findsOneWidget);
      }
      expect((await stored(tester)).maxHeartRate, 180);
    });

    testWidgets('Ruhepuls aus dem Profil rechnet nach Karvonen', (
      tester,
    ) async {
      await openSettings(tester);
      await saveProfile(
        tester,
        const UserProfile(maxHeartRateBpm: 190, restingHeartRateBpm: 60),
      );

      await scrollIntoView(tester, find.text('138–151 bpm'));
      expect(find.text('138–151 bpm'), findsOneWidget);
    });

    testWidgets('ohne Max-HF schätzt Cardio sie aus dem Geburtsdatum', (
      tester,
    ) async {
      await openSettings(tester);
      // Am 18.10.2026 ist, wer am 18.10.1986 geboren ist, 40: 208 − 28 = 180.
      await saveProfile(tester, const UserProfile(birthDate: '1986-10-18'));

      expect(find.text('180 bpm max.'), findsOneWidget);
      await scrollIntoView(tester, find.text('108–126 bpm'));
      expect(find.text('108–126 bpm'), findsOneWidget);
    });

    testWidgets('„Herzdaten“ öffnet „Persönliche Daten“', (tester) async {
      await openSettings(tester);

      await tester.tap(
        find.byKey(const ValueKey('cardio-settings-heart-data')),
      );
      await settle(tester);

      expect(find.byType(PersonalDataScreen), findsOneWidget);
    });
  });

  testWidgets('ohne Profil gelten die alten, lokal gespeicherten Werte', (
    tester,
  ) async {
    await tester.runAsync(
      () => seedCardioPreferences(
        harness.repository.preferences,
        const CardioPreferenceValues(maxHeartRate: 190, restingHeartRate: 60),
      ),
    );
    await openSettings(tester);

    expect(find.text('190 bpm max.'), findsOneWidget);
    await scrollIntoView(tester, find.text('138–151 bpm'));
    expect(find.text('138–151 bpm'), findsOneWidget);
  });

  testWidgets('Einstellungen schreiben die alten Pulswerte nie mehr', (
    tester,
  ) async {
    await tester.runAsync(
      () => seedCardioPreferences(
        harness.repository.preferences,
        const CardioPreferenceValues(maxHeartRate: 190, age: 34),
      ),
    );
    await openSettings(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-settings-alerts')));
    await settle(tester);

    final raw = await tester.runAsync(
      () => harness.store.readSyncMetadata(cardioPreferencesKey),
    ) as Map;
    expect(raw['alertsEnabled'], isFalse);
    expect((raw['maxHeartRate'], raw['age']), (190, 34));
    expect(raw.containsKey('restingHeartRate'), isFalse);
  });

  testWidgets('ein älterer Maximalpuls über 230 endet in Zone 5 bei 230', (
    tester,
  ) async {
    await tester.runAsync(
      () => seedCardioPreferences(
        harness.repository.preferences,
        const CardioPreferenceValues(maxHeartRate: 245),
      ),
    );
    await openSettings(tester);
    await scrollIntoView(tester, find.text('Zone 5'));

    expect(find.text('207–230 bpm'), findsOneWidget);
  });

  // Die Feldzeilen stapeln Beschriftung und Eingabe erst über 1,5.
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('Herzdaten passen bei 320 pt und Textgröße $scale', (
      tester,
    ) async {
      await tester.runAsync(
        () => seedCardioPreferences(
          harness.repository.preferences,
          const CardioPreferenceValues(maxHeartRate: 190),
        ),
      );
      phoneSize(tester);
      tester.view.physicalSize = const Size(320, 844);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: CardioSettingsScreen(
            preferences: harness.repository.preferences,
          ),
        ),
      );
      await settle(tester);

      final row = find.byKey(const ValueKey('cardio-settings-heart-data'));
      expect(
        find.descendant(of: row, matching: find.text('190 bpm max.')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.3, 1.5, 2.0]) {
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

  testWidgets('Alarm und Aufwärmzeit werden gespeichert', (tester) async {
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
  });

  testWidgets('Puls im Krafttraining: Standard an, Aus wird gespeichert', (
    tester,
  ) async {
    await openSettings(tester);
    final toggle = find.byKey(
      const ValueKey('cardio-settings-strength-heart-rate'),
    );
    expect(tester.widget<GainerSwitch>(toggle).value, isTrue);
    expect(
      find.text(
        'Aus: Der Puls erscheint weiter live im Trainingskopf, gespeichert '
        'wird nichts, und Satzzeiten bleiben erhalten.',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await settle(tester);

    expect(tester.widget<GainerSwitch>(toggle).value, isFalse);
    final preferences = harness.repository.preferences;
    expect(await tester.runAsync(preferences.readStrengthHeartRate), isFalse);
    // Die Cardio-Werte bleiben davon unberührt.
    expect((await stored(tester)).alertsEnabled, isTrue);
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

  testWidgets('„Draußen“ vor „Sprache“ mit Auto-Pause, Standard aus (#823)', (
    tester,
  ) async {
    await openSettings(tester);
    final toggle = find.byKey(const ValueKey('cardio-settings-auto-pause'));
    await scrollIntoView(tester, toggle);

    expect(find.text('Auto-Pause'), findsOneWidget);
    expect(
      find.text(
        'Pausiert, wenn du draußen stehen bleibst, und setzt fort, sobald '
        'du weiterläufst oder -fährst.',
      ),
      findsOneWidget,
    );
    expect(find.text('Draußen'), findsOneWidget);
    final outdoorTop = tester.getTopLeft(find.text('Draußen')).dy;
    final voiceTop = tester.getTopLeft(find.text('Sprachansagen')).dy;
    expect(outdoorTop, lessThan(voiceTop));
    expect(tester.widget<GainerSwitch>(toggle).value, isFalse);

    await tester.tap(toggle);
    await settle(tester);
    expect(tester.widget<GainerSwitch>(toggle).value, isTrue);
    final saved = await tester.runAsync(
      () => CardioPreferences(store: harness.store).readOutdoor(),
    );
    expect(saved!.autoPauseEnabled, isTrue);
  });

  testWidgets('Fußnote unter „Sprache“ nennt die Kilometeransage', (
    tester,
  ) async {
    await openSettings(tester);
    final voice = find.byKey(const ValueKey('cardio-settings-voice'));
    await scrollIntoView(tester, voice);
    expect(find.textContaining('jedem vollen Kilometer'), findsOneWidget);

    await tester.tap(voice);
    await settle(tester);
    expect(
      find.textContaining('jeder volle Kilometer mit Tempo'),
      findsOneWidget,
    );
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
