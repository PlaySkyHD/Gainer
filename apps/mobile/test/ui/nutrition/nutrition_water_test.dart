import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/water_intake_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_water_card.dart';

import '../core/kennung_finder.dart';

const _accountId = '00000000-0000-4000-8000-000000000091';
const _day = '2026-10-25';

/// Lokaler Speicher, der auf Wunsch das Schreiben der Ernährungs-
/// Einstellungen ablehnt (Tagesziel, „Wasser erfassen“).
class _FlakyStore extends LocalSyncStore {
  _FlakyStore(LocalDatabase database)
    : super(database: database, accountId: _accountId);

  bool failPreferences = false;

  @override
  Future<void> writeSyncMetadata(String key, Object? value) {
    if (failPreferences && key == 'nutritionPreferences') {
      throw StateError('Speicher nicht verfügbar');
    }
    return super.writeSyncMetadata(key, value);
  }
}

class _Harness {
  _Harness(this.database, this.store, this.repository, this.viewModel);

  final LocalDatabase database;
  final _FlakyStore store;
  final NutritionRepository repository;
  final NutritionViewModel viewModel;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  bool waterEnabled = true,
  int goalMl = 2500,
  int waterMl = 0,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final store = _FlakyStore(database);
  var next = 300;
  final repository = NutritionRepository(
    store: store,
    ids: () =>
        '00000000-0000-4000-8000-${(++next).toString().padLeft(12, '0')}',
    clock: () => DateTime.utc(2026, 10, 25, 9),
  );
  if (waterEnabled) {
    await repository.preferences.update(
      (current) => current.copyWith(waterEnabled: true, waterGoalMl: goalMl),
    );
  }
  if (waterMl > 0) await repository.water.setAmount(_day, waterMl);
  final viewModel = NutritionViewModel(repository: repository, localDate: _day);
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: GainerDesign(child: child!),
      ),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(database, store, repository, viewModel);
}

Finder get _amount => find.byKey(const ValueKey('nutrition-water-amount'));

Finder _add(int ml) => find.byKey(ValueKey('nutrition-water-add-$ml'));

String _valueText(WidgetTester tester) => tester
    .widgetList<Text>(find.descendant(of: _amount, matching: find.byType(Text)))
    .map((text) => text.data)
    .whereType<String>()
    .firstWhere((text) => text.endsWith(' ml'));

bool _enabled(WidgetTester tester, int ml) =>
    tester
        .widget<CupertinoButton>(
          find.descendant(of: _add(ml), matching: find.byType(CupertinoButton)),
        )
        .onPressed !=
    null;

void main() {
  testWidgets('the water card is hidden by default', (tester) async {
    await _pump(tester, waterEnabled: false);

    expect(_amount, findsNothing);
    expect(find.text('Wasser'), findsNothing);
    // Auch kein Abschnittskopf (Kennung).
    expect(findKennung('Wasser'), findsNothing);
  });

  testWidgets('quick buttons add water offline as one waiting change', (
    tester,
  ) async {
    final harness = await _pump(tester, waterMl: 750);
    expect(_valueText(tester), '750 / 2.500 ml');

    await tester.tap(_add(500));
    await tester.pumpAndSettle();
    expect(_valueText(tester), '1.250 / 2.500 ml');

    await tester.tap(_add(200));
    await tester.pumpAndSettle();
    await tester.tap(_add(300));
    await tester.pumpAndSettle();
    expect(_valueText(tester), '1.750 / 2.500 ml');

    expect(
      await harness.store.readOutbox(aggregateType: waterIntakeAggregateType),
      hasLength(1),
    );
    expect(await harness.repository.water.read(_day), 1750);
  });

  testWidgets('tapping the amount corrects the day total', (tester) async {
    final harness = await _pump(tester, waterMl: 1300);

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    expect(find.byType(WaterAmountSheet), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-water-field')),
      '800',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nutrition-water-save')));
    await tester.pumpAndSettle();

    expect(find.byType(WaterAmountSheet), findsNothing);
    expect(_valueText(tester), '800 / 2.500 ml');
    expect(await harness.repository.water.read(_day), 800);
  });

  testWidgets('an invalid amount shows an error and saves nothing', (
    tester,
  ) async {
    final harness = await _pump(tester, waterMl: 500);

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-water-field')),
      '12000',
    );
    await tester.pump();

    expect(find.text('Erlaubt sind 0 bis 10.000 ml.'), findsOneWidget);
    final save = tester.widget<CupertinoButton>(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-water-save')),
        matching: find.byType(CupertinoButton),
      ),
    );
    expect(save.onPressed, isNull);
    expect(await harness.repository.water.read(_day), 500);
  });

  testWidgets('reset sets the day to zero and is unavailable at zero', (
    tester,
  ) async {
    final harness = await _pump(tester, waterMl: 600);

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-water-reset')));
    await tester.pumpAndSettle();
    // Zurücksetzen ist destruktiv und fragt erst nach; Abbrechen ändert nichts.
    expect(find.text('Wasser zurücksetzen?'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(await harness.repository.water.read(_day), 600);
    await tester.tap(find.byKey(const ValueKey('nutrition-water-reset')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zurücksetzen'));
    await tester.pumpAndSettle();
    expect(_valueText(tester), '0 / 2.500 ml');
    expect(await harness.repository.water.read(_day), 0);

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    expect(
      find.text('Für diesen Tag ist noch kein Wasser erfasst.'),
      findsOneWidget,
    );
    final reset = tester.widget<CupertinoButton>(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-water-reset')),
        matching: find.byType(CupertinoButton),
      ),
    );
    expect(reset.onPressed, isNull);
  });

  testWidgets('buttons that would pass the daily limit are disabled', (
    tester,
  ) async {
    await _pump(tester, waterMl: 9800);

    // 9.800 + 200 ergibt genau die Grenze von 10.000 ml.
    expect(_enabled(tester, 200), isTrue);
    expect(_enabled(tester, 300), isFalse);
    expect(_enabled(tester, 500), isFalse);

    await tester.tap(_add(200));
    await tester.pumpAndSettle();
    expect(_valueText(tester), '10.000 / 2.500 ml');
    expect(_enabled(tester, 200), isFalse);
  });

  testWidgets('a failed change shows its error in the water card', (
    tester,
  ) async {
    final harness = await _pump(tester, waterMl: 9900);

    final saved = await harness.viewModel.addWater(500);
    await tester.pumpAndSettle();

    expect(saved, isFalse);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-water-error')),
        matching: find.text('Mehr als 10.000 ml am Tag sind nicht möglich.'),
      ),
      findsOneWidget,
    );
    expect(_valueText(tester), '9.900 / 2.500 ml');
    expect(harness.viewModel.errorOperation, NutritionErrorOperation.water);

    // Der nächste gelungene Tipp räumt nur den eigenen Fehler weg.
    await harness.viewModel.setWater(9000);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-water-error')), findsNothing);
  });

  testWidgets('a water change keeps errors of the diary', (tester) async {
    final harness = await _pump(tester, waterMl: 500);
    harness.viewModel.reportInputError(
      'Eintrag konnte nicht gelöscht werden.',
      operation: NutritionErrorOperation.diary,
    );

    expect(await harness.viewModel.addWater(200), isTrue);
    await tester.pumpAndSettle();

    expect(
      harness.viewModel.errorMessage,
      'Eintrag konnte nicht gelöscht werden.',
    );
    expect(harness.viewModel.errorOperation, NutritionErrorOperation.diary);
    expect(_valueText(tester), '700 / 2.500 ml');
  });

  testWidgets('a failed save keeps the sheet open and shows why', (
    tester,
  ) async {
    final harness = await _pump(tester, waterMl: 600);
    harness.repository.water.beforeCommitForTesting = () async =>
        throw StateError('Speicher nicht verfügbar');

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-water-field')),
      '900',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nutrition-water-save')));
    await tester.pumpAndSettle();

    expect(find.byType(WaterAmountSheet), findsOneWidget);
    final error = tester
        .widget<GainerErrorText>(
          find.byKey(const ValueKey('nutrition-water-save-error')),
        )
        .message;
    expect(error, contains('Speicher nicht verfügbar'));
    expect(await harness.repository.water.read(_day), 600);

    // Ein zweiter Versuch gelingt und schließt das Sheet.
    harness.repository.water.beforeCommitForTesting = null;
    await tester.tap(find.byKey(const ValueKey('nutrition-water-save')));
    await tester.pumpAndSettle();
    expect(find.byType(WaterAmountSheet), findsNothing);
    expect(_valueText(tester), '900 / 2.500 ml');
  });

  testWidgets('scheitert das Tagesziel, bleibt das Sheet offen und zeigt '
      'den Fehler', (tester) async {
    final harness = await _pump(tester, waterMl: 600);
    harness.store.failPreferences = true;

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-water-goal')),
      '3000',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nutrition-water-save')));
    await tester.pumpAndSettle();

    expect(find.byType(WaterAmountSheet), findsOneWidget);
    expect(
      tester
          .widget<GainerErrorText>(
            find.byKey(const ValueKey('nutrition-water-save-error')),
          )
          .message,
      'Tagesziel nicht gesichert. Bitte versuche es erneut.',
    );
    expect(
      tester
          .widget<GainerPillButton>(
            find.byKey(const ValueKey('nutrition-water-save')),
          )
          .isLoading,
      isFalse,
    );
    expect(harness.repository.preferences.values.value.waterGoalMl, 2500);
    expect(await harness.repository.water.read(_day), 600);

    // Ein zweiter Versuch gelingt und schließt das Sheet.
    harness.store.failPreferences = false;
    await tester.tap(find.byKey(const ValueKey('nutrition-water-save')));
    await tester.pumpAndSettle();
    expect(find.byType(WaterAmountSheet), findsNothing);
    expect(_valueText(tester), '600 / 3.000 ml');
  });

  testWidgets('scheitert das Tagesziel, bleibt auch die Menge unverändert', (
    tester,
  ) async {
    final harness = await _pump(tester, waterMl: 600);
    harness.store.failPreferences = true;

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-water-field')),
      '900',
    );
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-water-goal')),
      '3000',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nutrition-water-save')));
    await tester.pumpAndSettle();

    expect(find.byType(WaterAmountSheet), findsOneWidget);
    expect(
      find.byKey(const ValueKey('nutrition-water-save-error')),
      findsOneWidget,
    );
    expect(await harness.repository.water.read(_day), 600);
    expect(harness.repository.preferences.values.value.waterGoalMl, 2500);
  });

  testWidgets('scheitert „Wasser erfassen“, zeigt das Tagebuch den Fehler', (
    tester,
  ) async {
    final harness = await _pump(tester, waterEnabled: false);
    harness.store.failPreferences = true;

    await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
    await tester.pumpAndSettle();
    await tester.tap(_menuWater);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Wasser wird erfasst.'), findsNothing);
    expect(
      find.text(
        '„Wasser erfassen“ ließ sich nicht umstellen. Bitte versuche es '
        'erneut.',
      ),
      findsOneWidget,
    );
    expect(harness.viewModel.errorOperation, NutritionErrorOperation.diary);
    await tester.pumpAndSettle();
    expect(_amount, findsNothing);
    expect((await harness.repository.preferences.read()).waterEnabled, isFalse);

    // Ein zweiter Versuch gelingt; die alte Fehlerzeile verschwindet.
    harness.store.failPreferences = false;
    await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
    await tester.pumpAndSettle();
    await tester.tap(_menuWater);
    await tester.pumpAndSettle();
    expect(find.textContaining('ließ sich nicht umstellen'), findsNothing);
    expect(_amount, findsOneWidget);
  });

  testWidgets('the card fits at text size 2', (tester) async {
    await _pump(tester, waterMl: 1250, textScale: 2);

    expect(tester.takeException(), isNull);
    // Die Tageskarte ist bei großer Schrift höher; die Wasserkarte folgt
    // darunter.
    await tester.scrollUntilVisible(
      _amount,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_amount, findsOneWidget);
    await tester.ensureVisible(_add(500));
    await tester.pumpAndSettle();
    await tester.tap(_add(500));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_valueText(tester), '1.750 / 2.500 ml');
  });

  testWidgets('„Wasser erfassen“ im Menü schaltet mit Haken ein und aus; '
      'Mengen bleiben', (tester) async {
    final handle = tester.ensureSemantics();
    final harness = await _pump(tester, waterEnabled: false);
    await harness.repository.water.setAmount(_day, 400);

    await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
    await tester.pumpAndSettle();
    // Keine Einstellungsseite mit nur einem Schalter mehr.
    expect(find.text('Einstellungen'), findsNothing);
    expect(
      find
          .descendant(of: _menuWater, matching: find.byType(Icon))
          .evaluate()
          .map((element) => (element.widget as Icon).icon),
      isNot(contains(CupertinoIcons.checkmark)),
    );
    await tester.tap(_menuWater);
    await tester.pumpAndSettle();

    expect(_amount, findsOneWidget);
    expect((await harness.repository.preferences.read()).waterEnabled, isTrue);
    await harness.viewModel.load();
    await tester.pumpAndSettle();
    expect(_valueText(tester), '400 / 2.500 ml');

    await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: _menuWater,
        matching: find.byIcon(CupertinoIcons.checkmark),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(
        find.descendant(of: _menuWater, matching: find.text('Wasser erfassen')),
      ),
      isSemantics(isSelected: true),
    );
    await tester.tap(_menuWater);
    await tester.pumpAndSettle();

    expect(_amount, findsNothing);
    expect((await harness.repository.preferences.read()).waterEnabled, isFalse);
    expect(await harness.repository.water.read(_day), 400);
    handle.dispose();
  });

  testWidgets('nur das Tagesziel geändert: keine Sync-Mutation für die '
      'Menge', (tester) async {
    final harness = await _pump(tester);
    final before = await harness.store.readOutbox(
      aggregateType: waterIntakeAggregateType,
    );

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-water-goal')),
      '3000',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nutrition-water-save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Tagesziel gesichert.'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(WaterAmountSheet), findsNothing);
    expect(_valueText(tester), '0 / 3.000 ml');
    expect(
      await harness.store.readOutbox(aggregateType: waterIntakeAggregateType),
      hasLength(before.length),
    );
  });

  testWidgets('Zurücksetzen ändert nur die Tagesmenge und speichert kein '
      'ungültiges Tagesziel', (tester) async {
    final harness = await _pump(tester, waterMl: 600);

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-water-goal')),
      '100',
    );
    await tester.pump();
    expect(find.text('Erlaubt sind 250 bis 10.000 ml.'), findsOneWidget);
    final reset = find.byKey(const ValueKey('nutrition-water-reset'));
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zurücksetzen'));
    await tester.pumpAndSettle();

    expect(await harness.repository.water.read(_day), 0);
    expect(harness.repository.preferences.values.value.waterGoalMl, 2500);
    expect(_valueText(tester), '0 / 2.500 ml');
  });

  testWidgets('das Wasser-Sheet setzt das Tagesziel', (tester) async {
    final harness = await _pump(tester, waterMl: 200);

    await tester.tap(_amount);
    await tester.pumpAndSettle();
    final goal = find.byKey(const ValueKey('nutrition-water-goal'));
    expect(tester.widget<CupertinoTextField>(goal).controller!.text, '2500');
    await tester.enterText(goal, '100');
    await tester.pump();
    expect(find.text('Erlaubt sind 250 bis 10.000 ml.'), findsOneWidget);
    final save = find.descendant(
      of: find.byKey(const ValueKey('nutrition-water-save')),
      matching: find.byType(CupertinoButton),
    );
    expect(tester.widget<CupertinoButton>(save).onPressed, isNull);

    await tester.enterText(goal, '3000');
    await tester.pump();
    expect(find.text('Erlaubt sind 250 bis 10.000 ml.'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nutrition-water-save')));
    await tester.pumpAndSettle();

    expect(find.byType(WaterAmountSheet), findsNothing);
    expect(_valueText(tester), '200 / 3.000 ml');
    final stored = await harness.repository.preferences.read();
    expect(stored.waterGoalMl, 3000);
    expect(await harness.repository.water.read(_day), 200);
  });

  for (final scale in [1.5, 2.0]) {
    testWidgets('das Wasser-Sheet passt bei Textgröße $scale auf 320 pt', (
      tester,
    ) async {
      await _pump(tester, waterMl: 1250, textScale: scale);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        _amount,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(_amount);
      await tester.pumpAndSettle();
      for (final key in [
        'nutrition-water-field',
        'nutrition-water-goal',
        'nutrition-water-reset',
      ]) {
        final target = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          target,
          100,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        expect(target, findsOneWidget, reason: key);
      }
      expect(tester.takeException(), isNull);
    });
  }
}

Finder get _menuWater => find.byKey(const ValueKey('nutrition-menu-water'));
