import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/exercise_drawings.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/exercise_drawing_paths.dart';
import 'package:gainer_mobile/ui/features/training/exercise_drawing_view.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/exercise_picker_sheet.dart';

import 'exercise_catalog_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

const _bench = CatalogExercise(
  id: '0159d8e1-ec7a-527a-9887-5cb4f70b1c83',
  name: 'Bankdrücken (Langhantel)',
  exerciseType: ExerciseKind.strength,
  description: 'Stange kontrolliert zur unteren Brust senken.',
  equipment: 'Langhantel',
  isBase: true,
);

/// Liefert für jede Zeichnung [svg] statt der Datei; null heißt „fehlt“.
class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.svg);

  final String? svg;

  @override
  Future<ByteData> load(String key) async {
    final text = svg;
    if (text == null) throw FlutterError('fehlt: $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }
}

void main() {
  final drawing = find.descendant(
    of: find.byType(ExerciseDrawingCard),
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter != null,
    ),
  );

  /// Anteil der zweiten Position, abgelesen am Wechsel der Zeichnung.
  double blend(WidgetTester tester) {
    final paint = tester.widget<CustomPaint>(drawing);
    // ignore: avoid_dynamic_calls
    return ((paint.painter as dynamic).blend as Animation<double>).value;
  }

  Future<void> pumpCard(
    WidgetTester tester, {
    AssetBundle? bundle,
    bool visible = true,
    ScrollController? scroll,
  }) async {
    usePhoneSize(tester);
    final card = TickerMode(
      enabled: visible,
      child: const ExerciseDrawingCard(
        drawing: ExerciseDrawing.benchPress,
        exerciseName: 'Bankdrücken (Langhantel)',
      ),
    );
    await tester.pumpWidget(
      trainingTestApp(
        home: DefaultAssetBundle(
          bundle: bundle ?? rootBundle,
          child: ListView(
            controller: scroll,
            children: [card, const SizedBox(height: 3000)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> nextPosition(WidgetTester tester) async {
    await tester.pump(ExerciseDrawingCard.interval);
    await tester.pumpAndSettle();
  }

  testWidgets('beide Phasen haben dieselbe Größe', (tester) async {
    // Die Bank steht in beiden Phasen gleich; ohne Angleichen wäre die zweite
    // um ein Zehntel größer.
    final start = await loadExerciseDrawingPath(
      rootBundle,
      ExerciseDrawing.dumbbellShrug.startAsset,
    );
    final end = await loadExerciseDrawingPath(
      rootBundle,
      ExerciseDrawing.dumbbellShrug.endAsset,
    );
    expect(
      end!.getBounds().height / start!.getBounds().height,
      closeTo(1, 0.01),
    );
  });

  testWidgets('wechselt die Position und lässt sich anhalten', (tester) async {
    await pumpCard(tester);
    expect(blend(tester), 0);
    await nextPosition(tester);
    expect(blend(tester), 1);

    await tester.tap(find.bySemanticsLabel('Animation anhalten'));
    await tester.pumpAndSettle();
    await nextPosition(tester);
    expect(blend(tester), 1);

    await tester.tap(find.bySemanticsLabel('Animation abspielen'));
    await tester.pumpAndSettle();
    await nextPosition(tester);
    expect(blend(tester), 0);
  });

  testWidgets('„Bewegung reduzieren“ von iOS zeigt nur die erste Position, '
      'auch beim Umschalten in der offenen Ansicht', (tester) async {
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
    final pause = find.byKey(const ValueKey('exercise-drawing-pause'));
    await pumpCard(tester);
    await nextPosition(tester);
    expect(blend(tester), 1);
    // Die Taste steht neben der Zeichnung, nicht auf ihren Linien.
    expect(
      tester.getRect(pause).left,
      greaterThanOrEqualTo(tester.getRect(drawing).right),
    );

    // iOS meldet nur `reduceMotion`, nicht `disableAnimations`.
    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      reduceMotion: true,
    );
    await tester.pumpAndSettle();
    expect(blend(tester), 0);
    await nextPosition(tester);
    expect(blend(tester), 0);
    expect(pause, findsNothing);
    expect(
      find.bySemanticsLabel('Zeichnung: Bankdrücken (Langhantel)'),
      findsOneWidget,
    );

    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    await tester.pumpAndSettle();
    await nextPosition(tester);
    expect(blend(tester), 1);
  });

  testWidgets('ruht in verdeckter Ansicht', (tester) async {
    await pumpCard(tester, visible: false);
    await nextPosition(tester);
    expect(blend(tester), 0);

    await pumpCard(tester);
    await nextPosition(tester);
    expect(blend(tester), 1);
  });

  testWidgets('ruht, solange die App nicht aktiv ist', (tester) async {
    await pumpCard(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await nextPosition(tester);
    expect(blend(tester), 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await nextPosition(tester);
    expect(blend(tester), 1);
  });

  testWidgets('ruht außerhalb des sichtbaren Bereichs', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpCard(tester, scroll: scroll);
    // Knapp außerhalb: Die Liste hält die Karte noch.
    scroll.jumpTo(300);
    await tester.pumpAndSettle();
    await nextPosition(tester);
    scroll.jumpTo(0);
    await tester.pump();
    expect(blend(tester), 0);

    await nextPosition(tester);
    expect(blend(tester), 1);
  });

  for (final (name, svg) in [
    ('fehlende', null),
    ('leere', ''),
    ('beschädigte', '<svg viewBox="0 0 512 512"><path d="M1 2X"/></svg>'),
  ]) {
    testWidgets('$name Datei hinterlässt nichts, auch keinen Fehler', (
      tester,
    ) async {
      await pumpCard(tester, bundle: _FakeBundle(svg));
      final card = find.byType(ExerciseDrawingCard, skipOffstage: false);
      expect(tester.getSize(card).height, 0);
      expect(tester.takeException(), isNull);
    });
  }

  group('Übungsansicht', () {
    Future<void> open(
      WidgetTester tester,
      CatalogExercise exercise, {
      double textScale = 1,
      Brightness brightness = Brightness.light,
    }) async {
      usePhoneSize(tester);
      final harness = await tester.runAsync(CatalogHarness.create);
      addTearDown(() => tester.runAsync(harness!.dispose));
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          brightness: brightness,
          home: ExerciseEditorScreen(
            repository: harness!.repository,
            exercise: exercise,
          ),
        ),
      );
      await settle(tester);
    }

    testWidgets('Katalogübung ohne Zeichnung bleibt wie bisher', (
      tester,
    ) async {
      await open(tester, baseBench);
      expect(find.byType(ExerciseDrawingCard), findsNothing);
    });

    testWidgets('doppelte Schrift läuft nicht über', (tester) async {
      await open(tester, _bench, textScale: 2);
      expect(find.byType(ExerciseDrawingCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final brightness in Brightness.values) {
      testWidgets('mit Zeichnung, ${brightness.name}', (tester) async {
        await open(tester, _bench, brightness: brightness);
        await expectLater(
          find.byType(CupertinoPageScaffold),
          matchesGoldenFile('goldens/exercise_drawing_${brightness.name}.png'),
        );
      }, tags: ['golden']);
    }
  });

  group('Übungsauswahl', () {
    Future<void> openPicker(
      WidgetTester tester, {
      double textScale = 1,
      Brightness brightness = Brightness.light,
    }) async {
      usePhoneSize(tester);
      final harness = await tester.runAsync(() async {
        final harness = await CatalogHarness.create(
          baseExercises: const [
            _bench,
            CatalogExercise(
              id: '47b05a00-0000-5000-8000-000000000000',
              name: 'Bankdrücken weiter Griff',
              exerciseType: ExerciseKind.strength,
              isBase: true,
            ),
          ],
        );
        await seedOwnExercise(harness, name: 'Bankdrücken eigene');
        return harness;
      });
      addTearDown(() => tester.runAsync(harness!.dispose));
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          brightness: brightness,
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showExercisePicker(
                context,
                repository: harness!.repository,
                allowSuperset: true,
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Öffnen'));
      await settle(tester);
      await tester.enterText(find.byType(CupertinoSearchTextField), 'bank');
      await settle(tester);
    }

    Finder thumbnailIn(String name) => find.descendant(
      of: pickerRow(name),
      matching: find.byType(ExerciseDrawingThumbnail),
    );

    testWidgets('nur zugeordnete Übungen tragen ein Standbild, die Titel '
        'stehen in einer Flucht', (tester) async {
      await openPicker(tester);

      expect(thumbnailIn(_bench.name), findsOneWidget);
      expect(thumbnailIn('Bankdrücken weiter Griff'), findsNothing);
      expect(thumbnailIn('Bankdrücken eigene'), findsNothing);
      expect(
        tester.getTopLeft(find.text(_bench.name)).dx,
        tester.getTopLeft(find.text('Bankdrücken eigene')).dx,
      );
    });

    testWidgets('Superset: Standbild links vom Haken, VoiceOver liest die '
        'Zeile als ein Element', (tester) async {
      await openPicker(tester);
      await tester.tap(find.text('Superset'));
      await settle(tester);
      await tester.tap(pickerRow(_bench.name));
      await settle(tester);

      expect(
        tester.getCenter(thumbnailIn(_bench.name)).dx,
        lessThan(tester.getCenter(_selectionMark).dx),
      );
      expect(
        find.bySemanticsLabel('${_bench.name}\nKraft\nausgewählt'),
        findsOneWidget,
      );
    });

    testWidgets('doppelte Schrift läuft nicht über', (tester) async {
      await openPicker(tester, textScale: 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mit Standbild', (tester) async {
      await openPicker(tester, brightness: Brightness.dark);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/exercise_drawing_picker_dark.png'),
      );
    }, tags: ['golden']);
  });
}

final _selectionMark = find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == 'ausgewählt',
);
