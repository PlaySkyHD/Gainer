import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/training_import_repository.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/training_import_draft.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training_import/training_import_review_screen.dart';
import 'package:gainer_mobile/ui/features/training_import/training_import_screen.dart';

import '../../support/fake_ai_consent.dart';
import '../training/training_test_support.dart';

/// Ein durchsichtiges Pixel als PNG.
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

CapturedImage screenshot() =>
    CapturedImage(bytes: Uint8List.fromList(_pixel), mimeType: 'image/png');

class FakeScreenshotPicker implements ScreenshotPicker {
  /// Bilder je Auswahl; gekürzt auf die verlangte Höchstzahl.
  int next = 2;
  int unreadable = 0;
  final limits = <int>[];

  /// Hält die Auswahl offen, wie beim Laden aus iCloud.
  Completer<void>? gate;

  @override
  Future<PickedImages> chooseImages({required int limit}) async {
    limits.add(limit);
    await gate?.future;
    return (
      images: [for (var i = 0; i < next && i < limit; i++) screenshot()],
      unreadable: unreadable,
    );
  }
}

/// Antwortet mit [answer] oder [failure]; [gate] hält die Antwort an.
class FakeImportService implements TrainingImportService {
  Map<String, Object?> answer = importAnswer();
  Object? failure;
  Completer<void>? gate;
  final reads = <int>[];

  @override
  Future<TrainingImportReading> read(List<CapturedImage> images) async {
    reads.add(images.length);
    final (held, failing, json) = (gate, failure, answer);
    await held?.future;
    if (failing != null) throw failing;
    return trainingImportReadingFromJson(json);
  }
}

class _Catalog implements ExerciseCatalogProvider {
  static CatalogExercise _exercise(
    String id,
    String name, [
    ExerciseKind kind = ExerciseKind.strength,
  ]) => CatalogExercise(id: id, name: name, exerciseType: kind, isBase: true);

  @override
  bool get lastLoadWasStale => false;

  @override
  Future<BaseCatalog> loadBaseCatalog() async => BaseCatalog(
    exercises: [
      _exercise('bench', 'Bankdrücken (Langhantel)'),
      _exercise('lateral', 'Seitheben (Kurzhantel)'),
      _exercise('triceps', 'Trizepsdrücken (Kabel)'),
      _exercise('row', 'Rudern (Langhantel)'),
      _exercise('plank', 'Unterarmstütz', ExerciseKind.duration),
    ],
  );
}

Map<String, Object?> importedSet({
  String type = 'normal',
  num? weight,
  String? unit = 'kg',
  int? repetitions,
  int? seconds,
}) => {
  'type': type,
  'weight': weight,
  'weightUnit': unit,
  'repetitions': repetitions,
  'durationSeconds': seconds,
};

Map<String, Object?> importedExercise(
  String name, {
  String? id,
  int? group,
  int? planned,
  List<Map<String, Object?>> sets = const [],
}) => {
  'nameInImage': name,
  'exerciseId': id,
  'supersetGroup': group,
  'plannedSets': planned,
  'sets': sets,
};

/// Zwei Pläne: „Push“ mit Aufwärmsatz, Supersatz und einer Lücke, „Pull“ mit
/// unbekannter Übung und ohne Datum.
Map<String, Object?> importAnswer({
  List<int> unassigned = const [],
  int remaining = 2,
}) => {
  'plans': [
    {
      'name': 'Push',
      'lastWorkoutDate': '2026-12-21',
      'exercises': [
        importedExercise(
          'Bench Press (Barbell)',
          id: 'bench',
          sets: [
            importedSet(type: 'warmup', weight: 40, repetitions: 10),
            importedSet(weight: 80, repetitions: 8),
            importedSet(weight: 80, repetitions: 8),
            importedSet(weight: 77.5, repetitions: 7),
          ],
        ),
        importedExercise(
          'Seitheben (Kurzhantel)',
          id: 'lateral',
          group: 1,
          sets: [
            importedSet(weight: 10, repetitions: 12),
            importedSet(weight: 10, repetitions: 11),
            importedSet(weight: 10),
          ],
        ),
        importedExercise(
          'Trizepsdrücken (Kabel)',
          id: 'triceps',
          group: 1,
          sets: [
            for (final reps in [12, 11, 10])
              importedSet(weight: 25, repetitions: reps),
          ],
        ),
      ],
    },
    {
      'name': 'Pull',
      'lastWorkoutDate': null,
      'exercises': [
        importedExercise(
          'Zercher Rudern',
          sets: [importedSet(weight: 60, repetitions: 10)],
        ),
        importedExercise('Plank', id: 'plank', planned: 3),
      ],
    },
  ],
  'unassignedImages': unassigned,
  'remainingToday': remaining,
};

/// Uhrzeit aller Tests des Imports: mittags, damit „heute“ überall gleich ist.
final importNow = DateTime(2026, 12, 31, 12);

/// Hält mit [gate] die Übernahme an.
class _HeldImportRepository extends TrainingImportRepository {
  _HeldImportRepository({
    required super.picker,
    required super.service,
    required super.training,
    required super.consent,
    required super.clock,
  });

  Completer<void>? gate;

  @override
  Future<void> adopt(TrainingImportDraft draft) async {
    await gate?.future;
    return super.adopt(draft);
  }
}

class ImportHarness {
  ImportHarness._(this.training, this.consent, this.active);

  static Future<ImportHarness> create(
    WidgetTester tester, {
    bool granted = true,
    bool online = true,
  }) async {
    final training = (await tester.runAsync(
      () => TrainingHarness.create(now: importNow, catalog: _Catalog()),
    ))!;
    addTearDown(() => tester.runAsync(training.dispose));
    final active = ActiveWorkoutController(training.repository);
    addTearDown(active.dispose);
    return ImportHarness._(
      training,
      fakeAiConsent(granted: granted, online: online),
      active,
    );
  }

  final TrainingHarness training;
  final FakeAiConsent consent;
  final ActiveWorkoutController active;
  final picker = FakeScreenshotPicker();
  final service = FakeImportService();

  /// Ergebnis der geschlossenen Seite: Zahl der übernommenen Pläne.
  int? adopted;

  set saveGate(Completer<void> gate) => repository.gate = gate;

  late final repository = _HeldImportRepository(
    picker: picker,
    service: service,
    training: training.repository,
    consent: consent.repository,
    clock: () => training.now,
  );

  Future<void> pump(WidgetTester tester, {double textScale = 1}) async {
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () async => adopted = await Navigator.of(context).push(
              CupertinoPageRoute<int>(
                builder: (_) => TrainingImportScreen(
                  repository: repository,
                  activeWorkout: active,
                ),
              ),
            ),
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
  }

  /// Wählt Bilder und liest sie aus, bis die Prüfung offen ist.
  Future<void> openReview(WidgetTester tester, {double textScale = 1}) async {
    await pump(tester, textScale: textScale);
    await tapKey(tester, 'training-import-add');
    await tapKey(tester, 'training-import-read');
    expect(find.byType(TrainingImportReviewScreen), findsOneWidget);
  }
}

Finder byKey(String key) => find.byKey(ValueKey(key));

Finder _pageList() => find.byType(Scrollable).last;

/// Tippt auf [key], auch wenn die Zeile erst beim Scrollen entsteht.
Future<void> tapKey(WidgetTester tester, String key) async {
  await reveal(tester, byKey(key));
  await tester.tap(byKey(key));
  await settle(tester);
}

/// Scrollt die oberste Seite, bis [finder] im Bild steht.
Future<void> reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    for (final step in const [-150.0, 150.0]) {
      for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
        await tester.drag(_vertical(), Offset(0, step));
        await tester.pump();
      }
    }
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

/// Die Liste der obersten Seite, nicht das Scrollen eines Textfelds.
Finder _vertical() {
  final lists = find.byWidgetPredicate(
    (widget) => widget is CustomScrollView || widget is ListView,
  );
  return lists.evaluate().isEmpty ? _pageList() : lists.last;
}
