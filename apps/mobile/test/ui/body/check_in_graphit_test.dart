import 'dart:ui' show Tristate;

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/check_in_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_summary.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/body/check_in_tiles.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

import '../../support/fake_health_platform.dart';
import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import '../training/contrast_test_support.dart';

/// Check-in in Graphit Signal (Spec 9.2): Ablauf J11, kleines iPhone mit
/// Tastatur, Überlauf mit echten Schriften, Semantik und Kontrast der
/// neuen Flächen.
const _account = '00000000-0000-4000-8000-000000000031';

/// Fester Morgen, fern von Mitternacht und Zeitumstellung.
final _now = DateTime(2026, 10, 14, 7, 30);

String _day(int back) {
  final date = DateTime(_now.year, _now.month, _now.day - back);
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

final _save = find.byKey(const ValueKey('body-save-checkin'));
final _weight = find.byKey(const ValueKey('body-checkin-weight'));

/// Vertikaler Scroller im Sheet (der Tab darunter hat einen eigenen).
Finder get _sheetScroll => find
    .descendant(
      of: find.byType(GainerSheetFrame),
      matching: find.byType(Scrollable),
    )
    .first;

Future<BodyRepository> _pump(
  WidgetTester tester, {
  Size size = const Size(393, 852),
  double textScale = 1,
  Map<int, double> checkIns = const {1: 82.5},
  FakeHealthPlatform? health,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.view.resetViewPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var id = 300;
  final repository = BodyRepository(
    store: LocalSyncStore(database: database, accountId: _account),
    clock: () => _now,
    ids: () => '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
  );
  for (final MapEntry(key: back, value: kg) in checkIns.entries) {
    await repository.saveCheckIn(
      DailyCheckInInput(localDate: _day(back), weightKg: kg),
    );
  }
  final model = BodyViewModel(
    repository,
    health: switch (health) {
      final platform? => CheckInHealthCoordinator(
        platform: platform,
        authorization: HealthAuthorization(platform: platform),
        accountId: _account,
        clock: () => _now,
        onError: (_) {},
      ),
      null => null,
    },
  );
  addTearDown(model.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.forBrightness(brightness),
      home: BodyScreen(viewModel: model, clock: () => _now),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
  await tester.pumpAndSettle();
}

/// Ob [finder] ganz zwischen [top] und [bottom] liegt.
void _expectWithin(
  WidgetTester tester,
  Finder finder,
  double top,
  double bottom,
  String what,
) {
  final rect = tester.getRect(finder);
  expect(
    rect.top >= top - 0.5 && rect.bottom <= bottom + 0.5,
    isTrue,
    reason: '$what liegt bei $rect, sichtbar ist $top bis $bottom.',
  );
}

void main() {
  setUpAll(loadGainerFonts);

  testWidgets('J11: öffnen, Zahl tippen, „Sichern“ in drei Schritten', (
    tester,
  ) async {
    final repository = await _pump(tester);

    await _open(tester); // 1
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: _weight, matching: find.byType(EditableText)),
          )
          .focusNode
          .hasFocus,
      isTrue,
      reason: 'Das Gewichtsfeld ist sofort tippbereit.',
    );
    await tester.enterText(_weight, '82,1'); // 2
    await tester.tap(_save); // 3
    await tester.pumpAndSettle();

    expect(_save, findsNothing);
    expect(find.text('Check-in gesichert'), findsOneWidget);
    final saved = (await tester.runAsync(repository.read))!.checkIns
        .firstWhere((item) => item.value.localDate == _day(0))
        .value;
    expect(saved.weightKg, 82.1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'iPhone SE mit Tastatur: „Sichern“, Feld und Rückfrage sichtbar',
    (tester) async {
      await _pump(tester, size: const Size(320, 568));
      tester.view.viewPadding = const FakeViewPadding(top: 20);
      await tester.pumpAndSettle();
      await _open(tester);
      // Dezimaltastatur des iPhone SE.
      tester.view.viewInsets = const FakeViewPadding(bottom: 216);
      await tester.pumpAndSettle();
      const keyboardTop = 568.0 - 216;
      final header = tester.getRect(find.byType(GainerSheetHeader)).bottom;

      _expectWithin(tester, _save, 20, keyboardTop, '„Sichern“');
      _expectWithin(tester, _weight, header, keyboardTop, 'Das Gewichtsfeld');

      await tester.enterText(_weight, '824');
      await tester.pumpAndSettle();
      await tester.tap(_save);
      await tester.pumpAndSettle();

      _expectWithin(tester, _save, 20, keyboardTop, '„Sichern“');
      _expectWithin(
        tester,
        find.text('Deutlich anders als zuletzt (82,5 kg)'),
        header,
        keyboardTop,
        'Der Hinweis',
      );
      for (final key in [
        'body-checkin-outlier-fix',
        'body-checkin-outlier-confirm',
      ]) {
        _expectWithin(
          tester,
          find.byKey(ValueKey(key)),
          header,
          keyboardTop,
          key,
        );
      }
      // Vom Feld bleibt die Zahl im Bild, auch wenn die Rückfrage es nach
      // oben schiebt.
      final field = tester.getRect(_weight);
      expect(field.bottom, greaterThan(header));
      expect(field.bottom, lessThanOrEqualTo(keyboardTop));
    },
  );

  group('Überlauf auf 320 pt mit Geist und Geist Mono', () {
    // 1,4 liegt knapp unter der Stapelschwelle der Kacheln (über 1,4).
    for (final scale in [1.4, 2.0]) {
      testWidgets('Check-in bei Textgröße $scale', (tester) async {
        final health = FakeHealthPlatform()
          ..steps = 8460
          ..sleep = HealthSleepWindow(
            bedtimeUtc: DateTime(2026, 10, 13, 23, 10).toUtc(),
            wakeUtc: DateTime(2026, 10, 14, 6, 28).toUtc(),
            asleepMinutes: 420,
            sourceName: 'Watch',
          );
        await _pump(
          tester,
          size: const Size(320, 700),
          textScale: scale,
          health: health,
        );
        await _open(tester);
        await tester.enterText(_weight, '824');
        await tester.tap(_save);
        await tester.pumpAndSettle();
        // Der Kalender unter „Anderer Tag“ ist das breiteste Element.
        await tester.ensureVisible(
          find.byKey(const ValueKey('body-checkin-date')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('body-checkin-date')));
        await tester.pumpAndSettle();

        for (final key in [
          'body-checkin-date',
          'body-checkin-calendar',
          'body-checkin-weight-panel',
          'body-checkin-scale',
          'body-checkin-outlier-confirm',
          'body-checkin-sleep',
          'body-checkin-steps',
          'body-checkin-more',
        ]) {
          await tester.scrollUntilVisible(
            find.byKey(ValueKey(key)),
            80,
            scrollable: _sheetScroll,
          );
          expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
        }
        for (final key in ['body-checkin-sleep', 'body-checkin-more']) {
          await tester.ensureVisible(find.byKey(ValueKey(key)));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ValueKey(key)));
          await tester.pumpAndSettle();
        }
        for (final key in [
          'body-checkin-bedtime',
          'body-checkin-sleep-duration',
          'body-checkin-lean-mass',
        ]) {
          await tester.scrollUntilVisible(
            find.byKey(ValueKey(key)),
            80,
            scrollable: _sheetScroll,
          );
          expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
        }
        final error = tester.takeException();
        expect(error, isNull, reason: error?.toString());
      });
    }

    for (final scale in [1.4, 2.0]) {
      testWidgets('„Verbrauch (beobachtet)“ am Körperziel bei $scale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          CupertinoApp(
            theme: GainerTheme.forBrightness(Brightness.light),
            home: const CupertinoPageScaffold(
              child: SingleChildScrollView(
                // Seitenrand wie im Tab.
                padding: EdgeInsets.symmetric(horizontal: GainerSpacing.m),
                child: GainerGroupedSection(
                  children: [
                    ObservedExpenditureReading(
                      key: ValueKey('body-observed-expenditure'),
                      kilocalories: 12566,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Verbrauch (beobachtet)'), findsOneWidget);
        expect(find.text('aus Gewichtsverlauf und Essen'), findsOneWidget);
        final error = tester.takeException();
        expect(error, isNull, reason: error?.toString());
      });

      testWidgets('Tab Check-in ohne heutigen Check-in bei $scale', (
        tester,
      ) async {
        await _pump(tester, size: const Size(320, 568), textScale: scale);
        final scroll = find.byType(Scrollable).first;
        for (final target in [
          find.text('Heute noch nicht gewogen'),
          find.byKey(const ValueKey('body-today-empty')),
          findKennung('Körperziel'),
          findKennung('Verlauf'),
        ]) {
          await tester.scrollUntilVisible(target, 80, scrollable: scroll);
          expect(target, findsOneWidget);
        }
        final error = tester.takeException();
        expect(error, isNull, reason: error?.toString());
      });
    }
  });

  group('Semantik', () {
    testWidgets('Chips melden „ausgewählt“, Kennungen normale Schreibung', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      await _open(tester);

      Finder inSheet(String label) => find.descendant(
        of: find.byType(GainerSheetFrame),
        matching: find.bySemanticsLabel(label),
      );
      expect(
        tester.getSemantics(inSheet('Heute')),
        matchesSemantics(
          label: 'Heute',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      final other = tester.getSemantics(inSheet('Anderer Tag'));
      expect(other.label, 'Anderer Tag');
      // Aufklappbar und zu.
      expect(other.flagsCollection.isExpanded, Tristate.isFalse);
      // „GEWICHT“ in Versalien, gelesen als „Gewicht“.
      expect(find.bySemanticsLabel('Gewicht'), findsWidgets);
      expect(find.bySemanticsLabel('GEWICHT'), findsNothing);
      // Die Waagen-Skala wiederholt nur den Feldwert und schweigt.
      expect(find.bySemanticsLabel(RegExp(r'^8[1-4]$')), findsNothing);
      handle.dispose();
    });

    testWidgets('Kachel Schritte liest Wert und Herkunft als ein Element', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, health: FakeHealthPlatform()..steps = 8460);
      await _open(tester);

      expect(
        tester.getSemantics(find.byKey(const ValueKey('body-checkin-steps'))),
        matchesSemantics(label: 'Schritte, 8.460, aus Apple Health'),
      );
      expect(spokenSleepDuration(438), '7 Stunden 18 Minuten');
      expect(spokenSleepDuration(60), '1 Stunde');
      expect(spokenSleepDuration(45), '45 Minuten');
      handle.dispose();
    });
  });

  group('Kontrast der neuen Flächen', () {
    for (final MapEntry(key: name, value: (palette, highContrast))
        in allPalettes.entries) {
      test('Anzeigefeld und Kacheln in $name', () {
        final minimum = highContrast ? 7.0 : 4.5;
        // Eingabe und Einheit auf dem Feld, Vorwert als Platzhalter.
        expect(
          contrastRatio(palette.primaryText, palette.elevatedSurface),
          greaterThanOrEqualTo(minimum),
        );
        expect(
          contrastRatio(palette.secondaryText, palette.elevatedSurface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrastRatio(palette.placeholderText, palette.elevatedSurface),
          greaterThanOrEqualTo(4.5),
        );
        // Fokusrand und Zeiger der Skala als Grafik auf Feld bzw. Panel.
        expect(
          contrastRatio(palette.primaryText, palette.surface),
          greaterThanOrEqualTo(3),
        );
        // Hauptstriche der Waage auf dem Panel.
        expect(
          contrastRatio(palette.control, palette.surface),
          greaterThanOrEqualTo(3),
        );
        // Fußnote der Kacheln.
        expect(
          contrastRatio(palette.secondaryText, palette.surface),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  });
}
