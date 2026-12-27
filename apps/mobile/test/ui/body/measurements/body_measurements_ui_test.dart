import 'dart:async';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_measurement_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_measurement.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/measurements/body_measure_history_screen.dart';
import 'package:gainer_mobile/ui/features/body/measurements/body_measurements_screen.dart';
import 'package:gainer_mobile/ui/features/body/measurements/body_measurements_view_model.dart';
import 'package:gainer_mobile/ui/features/body/measurements/body_progress_section.dart';

import '../../core/real_fonts.dart';
import '../../training/training_test_support.dart';
import 'measurements_draft_oracle.dart';

const _account = '00000000-0000-4000-8000-000000000533';
const _today = '2026-12-12';
const _yesterday = '2026-12-11';
final _now = DateTime(2026, 12, 12, 12);

const _waist = BodyMeasure.waist;
const _hip = BodyMeasure.hip;
const _chest = BodyMeasure.chest;

/// Januar, Oktober und heute; im November nur die Hüfte.
const _history = {
  '2026-01-15': {_waist: 86.0},
  '2026-10-12': {_waist: 84.0, _hip: 98.0},
  '2026-11-10': {_hip: 98.0},
  _today: {_waist: 82.5, _chest: 101.0},
};

final _save = find.byKey(const ValueKey('measurements-save'));

Finder _field(BodyMeasure measure) =>
    find.byKey(ValueKey('measurements-${measure.name}'));

Finder _inRow(String key, String text) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

String _text(WidgetTester tester, BodyMeasure measure) =>
    tester.widget<CupertinoTextField>(_field(measure)).controller!.text;

/// Lehnt auf Wunsch jede Änderung ab, wie eine volle oder gesperrte Datenbank.
class _Repository extends BodyMeasurementRepository {
  _Repository({required super.store, required super.ids, required super.clock});

  bool failing = false;

  /// Hält das Schreiben an, bis der Test es freigibt.
  Completer<void>? gate;

  @override
  Future<bool> change(String localDate, Map<BodyMeasure, double?> changes) {
    if (failing) return Future.error(StateError('database is locked'));
    final write = super.change;
    return switch (gate) {
      final gate? => gate.future.then((_) => write(localDate, changes)),
      null => write(localDate, changes),
    };
  }
}

/// Schreibt über echte Zeit und Frames zugleich, bis die Datenbank fertig ist.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

Future<BodyMeasurementsViewModel> _pump(
  WidgetTester tester, {
  Map<String, Map<BodyMeasure, double>> days = const {},
  Widget Function(BodyMeasurementsViewModel model)? home,
  double textScale = 1,
  Size size = const Size(393, 1100),
  bool failChanges = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var id = 900;
  final model = BodyMeasurementsViewModel(
    _Repository(
      store: LocalSyncStore(database: database, accountId: _account),
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      clock: () => _now,
    ),
  );
  addTearDown(model.dispose);
  await tester.runAsync(() async {
    for (final MapEntry(key: day, value: values) in days.entries) {
      await model.repository.change(day, values);
    }
    await model.load();
  });
  (model.repository as _Repository).failing = failChanges;
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      home:
          home?.call(model) ??
          BodyMeasurementsScreen(measurements: model, clock: () => _now),
    ),
  );
  await tester.pumpAndSettle();
  return model;
}

Future<void> _openToday(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('measurements-add')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadGainerFonts);

  testWidgets('Veränderung zur vorherigen Messung desselben Maßes', (
    tester,
  ) async {
    await _pump(tester, days: _history);

    expect(_inRow('measure-waist', '82,5\u00a0cm'), findsOneWidget);
    expect(
      _inRow('measure-waist', '−1,5\u00a0cm seit 12. Okt.'),
      findsOneWidget,
    );
    expect(_inRow('measure-hip', 'unverändert seit 12. Okt.'), findsOneWidget);
    expect(_inRow('measure-chest', 'gemessen am 12. Dez.'), findsOneWidget);
    expect(find.byKey(const ValueKey('measure-thighLeft')), findsNothing);
  });

  testWidgets('erste Messung: Vorwerte und leere Felder werden nicht '
      'gespeichert', (tester) async {
    final model = await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('measurements-first')));
    await tester.pumpAndSettle();
    expect(tester.widget<GainerPillButton>(_save).onPressed, isNull);

    await tester.enterText(_field(_waist), '82,5');
    await tester.pump();
    await tester.tap(_save);
    await _settle(tester);

    expect(_save, findsNothing);
    expect(model.dayOf(_today)!.values, {_waist: 82.5});

    await _openToday(tester);
    await tester.enterText(_field(_waist), '');
    await tester.enterText(_field(_hip), '98');
    await tester.pump();
    await tester.tap(_save);
    await _settle(tester);
    expect(model.dayOf(_today)!.values, {_hip: 98});
  });

  testWidgets('ungültiger Wert bleibt mit Hinweis im Formular', (tester) async {
    final model = await _pump(tester, days: _history);
    await _openToday(tester);

    await tester.enterText(_field(_waist), '82,55');
    await tester.pump();
    await tester.tap(_save);
    await _settle(tester);

    expect(find.textContaining('Zwischen 40 und 250 cm'), findsOneWidget);
    expect(model.dayOf(_today)!.values[_waist], 82.5);
    await tester.enterText(_field(_waist), '82,6');
    await tester.pump();
    expect(find.textContaining('Zwischen 40 und 250 cm'), findsNothing);
  });

  testWidgets('Datumswechsel behält Bearbeitetes und zeigt sonst den neuen '
      'Tag', (tester) async {
    final model = await _pump(
      tester,
      days: {
        _yesterday: {_hip: 97},
        _today: {_hip: 98, _chest: 101},
      },
    );
    await _openToday(tester);
    await tester.enterText(_field(_waist), '82,5');
    await tester.pump();

    await tester.tap(find.text('Gestern'));
    await tester.pumpAndSettle();
    expect(_text(tester, _waist), '82,5');
    expect(_text(tester, _hip), '97');
    expect(_text(tester, _chest), '');

    await tester.tap(_save);
    await _settle(tester);
    expect(model.dayOf(_yesterday)!.values, {_waist: 82.5, _hip: 97});
    expect(model.dayOf(_today)!.values, {_hip: 98, _chest: 101});
  });

  testWidgets('eine Eingabe übersteht einen Tag mit demselben Wert', (
    tester,
  ) async {
    await _pump(
      tester,
      days: {
        _yesterday: {_waist: 82.5},
      },
    );
    await _openToday(tester);
    await tester.enterText(_field(_waist), '82,5');
    await tester.pump();
    for (final day in ['Gestern', 'Heute']) {
      await tester.tap(find.text(day));
      await tester.pumpAndSettle();
    }
    expect(_text(tester, _waist), '82,5');
  });

  testWidgets('zurückgenommene und geleerte Felder gehen nicht zum anderen '
      'Tag mit', (tester) async {
    final model = await _pump(
      tester,
      days: {
        _today: {_waist: 82.5, _hip: 98},
        _yesterday: {_waist: 83, _hip: 97, _chest: 101},
      },
    );
    await _openToday(tester);
    for (final (measure, text) in [
      (_waist, '82,6'),
      (_waist, '82.50'),
      (_chest, '9'),
      (_chest, ''),
      (_hip, ''),
      (BodyMeasure.thighRight, '58'),
    ]) {
      await tester.enterText(_field(measure), text);
      await tester.pump();
    }

    await tester.tap(find.text('Gestern'));
    await tester.pumpAndSettle();
    expect(_text(tester, _waist), '83');
    expect(_text(tester, _hip), '97');
    expect(_text(tester, _chest), '101');

    await tester.tap(_save);
    await _settle(tester);
    expect(model.dayOf(_yesterday)!.values, {
      _waist: 83,
      _hip: 97,
      _chest: 101,
      BodyMeasure.thighRight: 58,
    });
    expect(model.dayOf(_today)!.values, {_waist: 82.5, _hip: 98});
  });

  testWidgets('eine mitgenommene Eingabe zu leeren löscht den Wert des neuen '
      'Tages nicht', (tester) async {
    final model = await _pump(
      tester,
      days: {
        _yesterday: {_waist: 90, _hip: 97},
      },
    );
    await _openToday(tester);
    await tester.enterText(_field(_waist), '82');
    await tester.pump();
    await tester.tap(find.text('Gestern'));
    await tester.pumpAndSettle();
    expect(_text(tester, _waist), '82');

    await tester.enterText(_field(_waist), '');
    await tester.enterText(_field(_hip), '');
    await tester.enterText(_field(_chest), '101');
    await tester.pump();
    expect(
      tester.widget<CupertinoTextField>(_field(_waist)).placeholder!.trim(),
      '90',
    );
    await tester.tap(_save);
    await _settle(tester);
    expect(model.dayOf(_yesterday)!.values, {_waist: 90, _chest: 101});
  });

  // Die Folgen selbst prüft body_measurements_draft_test.dart vollständig; hier
  // geht es um Felder, Tageswahl und Speichern des echten Formulars.
  for (var run = 0; run < 40; run++) {
    testWidgets('gemischte Folge $run speichert nur das Soll', (tester) async {
      final random = Random(run);
      T pick<T>(List<T> items) => items[random.nextInt(items.length)];
      const inputs = [
        TypeStep(_waist, '', null),
        TypeStep(_waist, '82', 82),
        TypeStep(_waist, '82.0', 82),
        TypeStep(_waist, '90,0', 90),
        TypeStep(_waist, '9', null),
        TypeStep(_chest, '', null),
        TypeStep(_chest, '101', 101),
      ];
      final stored = {
        for (final (index, day) in [_today, _yesterday].indexed)
          day: {
            _waist: ?pick(const [null, 82.0, 90.0]),
            _hip: 97.0 + index,
            _chest: ?pick(const [null, 101.0]),
          },
      };
      final model = await _pump(tester, days: stored);
      await _openToday(tester);
      final steps = <DraftStep>[];
      var day = _today;
      for (var count = 0; count < 6; count++) {
        if (random.nextInt(3) == 0) {
          day = day == _today ? _yesterday : _today;
          await tester.tap(find.text(day == _today ? 'Heute' : 'Gestern'));
          await tester.pumpAndSettle();
          steps.add(DayStep(day));
        } else {
          final input = pick(inputs);
          await tester.enterText(_field(input.measure), input.text);
          await tester.pump();
          steps.add(input);
        }
      }
      final expected = {
        for (final entry in stored.entries) entry.key: {...entry.value},
      };
      var valid = true;
      for (final measure in [_waist, _chest]) {
        final outcome = expectedOutcome(measure, _today, steps, stored);
        switch (outcome.effect) {
          case DraftEffect.keep:
            break;
          case DraftEffect.delete:
            expected[day]!.remove(measure);
          case DraftEffect.write:
            final value = outcome.input!.value;
            valid = valid && value != null;
            expected[day]![measure] = value ?? 0;
        }
      }
      await tester.tap(_save);
      await _settle(tester);
      final reason = 'Stand $stored, Schritte $steps';
      expect(_save, valid ? findsNothing : findsOneWidget, reason: reason);
      for (final MapEntry(key: day, value: values)
          in (valid ? expected : stored).entries) {
        expect(model.dayOf(day)!.values, values, reason: '$reason, $day');
      }
    });
  }

  testWidgets('ein Fehler außerhalb des Bilds wird gezeigt und angesagt', (
    tester,
  ) async {
    await _pump(tester, days: _history, size: const Size(375, 667));
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    addTearDown(tester.view.resetViewInsets);
    await _openToday(tester);
    await tester.enterText(_field(_waist), '9');
    await tester.ensureVisible(_field(BodyMeasure.thighRight));
    await tester.pumpAndSettle();
    final hint = find.textContaining('Zwischen 40 und 250 cm');
    tester.takeAnnouncements();

    await tester.tap(_save);
    await tester.pumpAndSettle();

    expect(hint.hitTestable(), findsOneWidget);
    expect(
      tester.takeAnnouncements().single.message,
      startsWith('Taille: Zwischen 40 und 250 cm'),
    );
  });

  testWidgets('scheitert das Sichern, bleibt die Eingabe; scheitert das '
      'Löschen, kommt die Zeile zurück', (tester) async {
    final model = await _pump(
      tester,
      days: _history,
      size: const Size(375, 667),
      failChanges: true,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    addTearDown(tester.view.resetViewInsets);
    await _openToday(tester);
    await tester.enterText(_field(_waist), '81');
    await tester.ensureVisible(_field(BodyMeasure.thighRight));
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await _settle(tester);
    await tester.pumpAndSettle();
    final failure = find.textContaining('konnten nicht gesichert werden');
    expect(failure.hitTestable(), findsOneWidget);
    expect(_text(tester, _waist), '81');

    late bool deleted;
    unawaited(model.delete(_today).then((result) => deleted = result));
    expect(model.dayOf(_today), isNull);
    await _settle(tester);
    expect(deleted, isFalse);
    expect(model.dayOf(_today)!.values[_waist], 82.5);
  });

  group('ersetzter Wert', () {
    final hint = find.text('bisher 90\u00a0cm');

    Future<BodyMeasurementsViewModel> carry(
      WidgetTester tester,
      double? stored, {
      double textScale = 1,
      Size size = const Size(393, 1100),
    }) async {
      final model = await _pump(
        tester,
        days: {
          _yesterday: {_waist: ?stored},
        },
        textScale: textScale,
        size: size,
      );
      await _openToday(tester);
      await tester.enterText(_field(_waist), '83');
      await tester.pump();
      expect(find.textContaining('bisher'), findsNothing);
      await tester.tap(find.text('Gestern'));
      await tester.pumpAndSettle();
      return model;
    }

    testWidgets('steht vor dem Sichern am Feld, auch für VoiceOver', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final model = await carry(tester, 90);
      expect(hint, findsOneWidget);
      // Der Hinweis gehört zum Knoten des Eingabefelds.
      final field = find.bySemanticsLabel(RegExp('bisher 90\u00a0cm'));
      expect(field, findsOneWidget);
      expect(
        tester.getSemantics(field),
        isSemantics(isTextField: true, value: '83'),
      );

      await tester.tap(_save);
      await _settle(tester);
      expect(find.text('Änderungen verwerfen?'), findsNothing);
      expect(_save, findsNothing);
      expect(model.dayOf(_yesterday)!.values, {_waist: 83});
      semantics.dispose();
    });

    testWidgets('folgt jeder Eingabe und behält dabei Fokus und Tastatur', (
      tester,
    ) async {
      await carry(tester, 90);
      await tester.showKeyboard(_field(_waist));
      for (final (text, shown) in [
        ('90,0', false),
        ('82', true),
        ('', false),
        ('8', true),
      ]) {
        await tester.enterText(_field(_waist), text);
        await tester.pump();
        expect(hint, shown ? findsOneWidget : findsNothing, reason: text);
        expect(tester.testTextInput.isVisible, isTrue, reason: text);
      }
      await tester.tap(find.text('Heute'));
      await tester.pumpAndSettle();
      expect(find.textContaining('bisher'), findsNothing);
    });

    for (final stored in [null, 83.0]) {
      testWidgets('fehlt bei gespeichertem Wert $stored', (tester) async {
        await carry(tester, stored);
        expect(_text(tester, _waist), '83');
        expect(find.textContaining('bisher'), findsNothing);
      });
    }

    for (final scale in [1.5, 2.0]) {
      testWidgets('läuft bei Textgröße $scale nicht über', (tester) async {
        await carry(tester, 90, textScale: scale, size: const Size(320, 1600));
        // Mit Fehler stehen beide Texte da, der Fehler zuerst.
        await tester.enterText(_field(_waist), '9');
        await tester.pump();
        await tester.tap(_save);
        await tester.pumpAndSettle();
        final error = find.textContaining('Zwischen 40 und 250');
        expect(
          tester.getBottomLeft(error).dy,
          lessThanOrEqualTo(tester.getTopLeft(hint).dy),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Schließen', () {
    final question = find.text('Änderungen verwerfen?');
    final ways = <String, Future<void> Function(WidgetTester)>{
      'X': (tester) => tester.tap(find.bySemanticsLabel('Schließen')),
      'Wischen': (tester) =>
          tester.fling(find.text('Maße'), const Offset(0, 400), 1500),
      'Hintergrund': (tester) => tester.tapAt(const Offset(196, 20)),
      'Zurück': (tester) => tester.binding.handlePopRoute(),
    };
    for (final MapEntry(key: name, value: close) in ways.entries) {
      testWidgets('$name fragt mit Eingabe nach', (tester) async {
        await _pump(tester, days: _history);
        await _openToday(tester);
        await tester.enterText(_field(_waist), '81');
        await tester.pump();

        await close(tester);
        await tester.pumpAndSettle();
        expect(question, findsOneWidget);
        await tester.tap(find.text('Weiter bearbeiten'));
        await tester.pumpAndSettle();
        expect(_text(tester, _waist), '81');

        await close(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Verwerfen'));
        await tester.pumpAndSettle();
        expect(_save, findsNothing);
      });

      testWidgets('$name schließt ohne Eingabe sofort', (tester) async {
        await _pump(tester, days: _history);
        await _openToday(tester);
        await close(tester);
        await tester.pumpAndSettle();
        expect(question, findsNothing);
        expect(_save, findsNothing);
      });
    }

    for (final discard in [false, true]) {
      testWidgets(
        'nur das Sheet schließt, wenn Sichern endet, verworfen: $discard',
        (tester) async {
          final model = await _pump(tester, days: _history);
          await _openToday(tester);
          await tester.enterText(_field(_waist), '81');
          await tester.pump();
          final gate = Completer<void>();
          (model.repository as _Repository).gate = gate;
          await tester.tap(_save);
          await tester.pump();
          await ways['X']!(tester);
          await tester.pump(const Duration(seconds: 1));
          expect(question, findsOneWidget);

          if (discard) {
            await tester.tap(find.text('Verwerfen'));
            await tester.pump();
          }
          gate.complete();
          // Ohne vergehende Fake-Zeit, damit das Sheet noch ausblendet.
          for (var i = 0; i < 20; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 5)),
            );
            await tester.pump(const Duration(milliseconds: 1));
          }
          await tester.pump(const Duration(seconds: 1));
          expect(question, findsNothing);
          expect(_save, findsNothing);
          expect(
            find.text('Maße gesichert'),
            discard ? findsNothing : findsOneWidget,
          );
          await tester.pumpAndSettle(const Duration(seconds: 1));
          expect(find.byType(BodyMeasurementsScreen), findsOneWidget);
          expect(model.dayOf(_today)!.values[_waist], 81);
        },
      );
    }
  });

  testWidgets('Wischen löscht nach Rückfrage, die ältere Messung gilt', (
    tester,
  ) async {
    final model = await _pump(tester, days: _history);
    final row = find.byKey(const ValueKey('measurement-$_today'));

    await tester.drag(row, const Offset(-350, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);

    await tester.drag(row, const Offset(-350, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen').last);
    await _settle(tester);

    expect(row, findsNothing);
    expect(_inRow('measure-waist', '84\u00a0cm'), findsOneWidget);
    await tester.runAsync(() async {
      expect((await model.repository.read(_today))!.isEmpty, isTrue);
    });
  });

  testWidgets('Einstieg nennt das erste Maß und seinen letzten Tag', (
    tester,
  ) async {
    await _pump(
      tester,
      days: _history,
      home: (model) => CupertinoPageScaffold(
        child: BodyProgressSection(measurements: model, clock: () => _now),
      ),
    );
    expect(find.text('Taille 82,5\u00a0cm · zuletzt 12. Dez.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('body-open-measurements')));
    await tester.pumpAndSettle();
    expect(find.byType(BodyMeasurementsScreen), findsOneWidget);
  });

  testWidgets('Einstieg nennt nie den Tag eines anderen Maßes', (tester) async {
    await _pump(
      tester,
      days: {
        '2026-10-12': {_waist: 84},
        _today: {_hip: 98},
      },
      home: (model) => CupertinoPageScaffold(
        child: BodyProgressSection(measurements: model, clock: () => _now),
      ),
    );
    expect(find.text('Taille 84\u00a0cm · zuletzt 12. Okt.'), findsOneWidget);
  });

  group('Verlauf', () {
    Future<void> open(
      WidgetTester tester,
      BodyMeasure measure, {
      double textScale = 1,
      Size size = const Size(393, 900),
    }) => _pump(
      tester,
      days: _history,
      textScale: textScale,
      size: size,
      home: (model) => BodyMeasureHistoryScreen(
        measurements: model,
        measure: measure,
        clock: () => _now,
      ),
    );

    testWidgets('Veränderung je Zeitraum und Text für VoiceOver', (
      tester,
    ) async {
      await open(tester, _waist);
      expect(find.text('−3,5\u00a0cm im Zeitraum'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp(
            'Verlauf Taille, 3 Messungen, zuerst 86\u00a0cm am 15. Jan., '
            'zuletzt 82,5\u00a0cm am 12. Dez.',
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('3 Monate'));
      await tester.pumpAndSettle();
      expect(find.text('−1,5\u00a0cm im Zeitraum'), findsOneWidget);
    });

    testWidgets('ein einzelner Wert hat keine Veränderung', (tester) async {
      await open(tester, _chest);
      expect(find.byKey(const ValueKey('measure-chart')), findsOneWidget);
      expect(find.byKey(const ValueKey('measure-change')), findsNothing);
    });

    testWidgets('ohne Wert im Zeitraum steht ein Hinweis', (tester) async {
      await open(tester, BodyMeasure.thighLeft);
      expect(find.byKey(const ValueKey('measure-chart')), findsNothing);
      expect(find.text('Keine Messung in diesem Zeitraum.'), findsOneWidget);
    });

    testWidgets('Bild', (tester) async {
      await open(tester, _waist);
      await expectLater(
        find.byType(BodyMeasureHistoryScreen),
        matchesGoldenFile('goldens/body_measure_history_light.png'),
      );
    }, tags: 'golden');

    for (final scale in [1.5, 2.0]) {
      testWidgets('Textgröße $scale läuft nicht über', (tester) async {
        await open(
          tester,
          BodyMeasure.waist,
          textScale: scale,
          size: const Size(320, 1600),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('Seite im Bild', (tester) async {
    await _pump(tester, days: _history);
    await expectLater(
      find.byType(BodyMeasurementsScreen),
      matchesGoldenFile('goldens/body_measurements_light.png'),
    );
  }, tags: 'golden');

  for (final scale in [1.5, 2.0]) {
    testWidgets('Seite und Formular laufen bei Textgröße $scale nicht über', (
      tester,
    ) async {
      await _pump(
        tester,
        days: _history,
        textScale: scale,
        size: const Size(320, 1600),
      );
      await _openToday(tester);
      await tester.enterText(_field(_waist), '9');
      await tester.pump();
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(find.textContaining('Zwischen 40 und 250 cm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
