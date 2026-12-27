import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/progress_photo.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/body/photos/compare_progress_photos_screen.dart';
import 'package:gainer_mobile/ui/features/body/photos/progress_photo_sheets.dart';
import 'package:gainer_mobile/ui/features/body/photos/progress_photo_viewer.dart';
import 'package:gainer_mobile/ui/features/body/photos/progress_photos_screen.dart';
import 'package:gainer_mobile/ui/features/body/photos/progress_photos_view_model.dart';

import '../../core/real_fonts.dart';
import '../../training/training_test_support.dart';
import 'photos_test_support.dart';

const _today = '2026-12-12';
const _yesterday = '2026-12-11';
final _now = DateTime(2026, 12, 12, 12);

const _front = ProgressPhotoPose.front;
const _side = ProgressPhotoPose.side;
const _back = ProgressPhotoPose.back;

typedef _Photos = List<(String, ProgressPhotoPose)>;

Finder _tile(String localDate, ProgressPhotoPose pose) =>
    find.byKey(ValueKey('photo-$localDate-${pose.name}'));

final _camera = find.byKey(const ValueKey('photo-camera'));
final _library = find.byKey(const ValueKey('photo-library'));

/// Graustufen je Tag, damit sich die Flächen unterscheiden.
Color _shade(int index) =>
    Color.fromARGB(255, 90 + index * 40, 110 + index * 40, 130 + index * 30);

Future<PhotoFixture> _pump(
  WidgetTester tester, {
  _Photos photos = const [],
  Widget Function(PhotoFixture fixture)? home,
  double textScale = 1,
  Size size = const Size(393, 852),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fixture = PhotoFixture();
  await tester.runAsync(() async {
    for (final (index, (day, pose)) in photos.indexed) {
      fixture.put(day, pose, await flatImage(_shade(index % 4)));
    }
    fixture.capture.next = await flatImage(_shade(3));
    await fixture.model.load();
  });
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      home:
          home?.call(fixture) ??
          ProgressPhotosScreen(model: fixture.model, clock: () => _now),
    ),
  );
  await settlePhotos(tester);
  return fixture;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settlePhotos(tester);
}

void main() {
  setUpAll(loadGainerFonts);

  testWidgets('der Check-in-Tab lädt die Fotos und öffnet die Seite', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final fixture = PhotoFixture()..put(_today, _front, [1]);
    final body = BodyViewModel(
      BodyRepository(
        store: LocalSyncStore(
          database: database,
          accountId: '00000000-0000-4000-8000-000000001216',
        ),
        clock: () => _now,
      ),
      photos: fixture.model,
    );
    await tester.runAsync(body.load);
    await tester.pumpWidget(
      trainingTestApp(
        home: BodyScreen(viewModel: body, clock: () => _now),
      ),
    );
    await settlePhotos(tester);
    final row = find.byKey(const ValueKey('body-open-photos'));
    await scrollIntoView(tester, row);
    expect(
      find.descendant(of: row, matching: find.textContaining('1 Tag')),
      findsOneWidget,
    );
    await _tap(tester, row);
    expect(_tile(_today, _front), findsOneWidget);
  });

  testWidgets('die Tests warten auf langsame Zugriffe und melden einen, der '
      'nie endet', (tester) async {
    final fixture = await _pump(tester);
    fixture.beforeAccess = () => Process.run('sleep', ['0.15']);
    await _tap(tester, find.byKey(const ValueKey('photos-first')));
    await _tap(tester, _camera);
    expect(_camera, findsNothing);
    expect(_tile(_today, _front), findsOneWidget);

    final never = Completer<void>();
    fixture.beforeAccess = () => never.future;
    unawaited(fixture.model.load());
    await expectLater(
      settlePhotos(tester, limit: const Duration(milliseconds: 100)),
      throwsA(
        isA<TestFailure>().having(
          (failure) => failure.message,
          'message',
          contains('Zugriff auf den Fotoordner'),
        ),
      ),
    );
  });

  testWidgets('ein liegen gebliebener Zugriff einer früheren Fixture stört '
      'das Warten nicht', (tester) async {
    final old = PhotoFixture();
    final gate = Completer<void>();
    old.beforeAccess = () => gate.future;
    var oldLoaded = false;
    unawaited(old.model.load().whenComplete(() => oldLoaded = true));
    await tester.pump();

    final fixture = PhotoFixture();
    final never = Completer<void>();
    fixture.beforeAccess = () => never.future;
    unawaited(fixture.model.load());
    gate.complete();
    await expectLater(
      settlePhotos(tester, limit: const Duration(milliseconds: 100)),
      throwsA(isA<TestFailure>()),
    );
    for (var i = 0; i < 1000 && !oldLoaded; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 3)),
      );
      await tester.pump(Duration.zero);
    }
    expect(old.model.photos, isEmpty);
  });

  testWidgets('leere Seite nennt den Speicherort und nimmt das erste Foto '
      'auf', (tester) async {
    final fixture = await _pump(tester);
    expect(find.textContaining('nicht auf dem Gainer-Server'), findsOneWidget);
    expect(find.byKey(const ValueKey('photos-menu')), findsNothing);

    await _tap(tester, find.byKey(const ValueKey('photos-first')));
    await _tap(tester, _camera);

    expect(fixture.stored, ['$_today front']);
    expect(_camera, findsNothing);
    expect(_tile(_today, _front), findsOneWidget);
    expect(find.byKey(const ValueKey('photos-compare')), findsNothing);
  });

  testWidgets('eine leere Kachel wählt Tag und Perspektive vor', (
    tester,
  ) async {
    final fixture = await _pump(tester, photos: [(_yesterday, _front)]);
    await _tap(tester, _tile(_yesterday, _side));
    await _tap(tester, _library);
    expect(fixture.capture.libraryCalls, 1);
    expect(fixture.stored, ['$_yesterday front', '$_yesterday side']);
  });

  // Nach einer Reise nach Westen oder einer zurückgestellten Uhr.
  testWidgets('die leere Kachel eines künftigen Tages nimmt heute', (
    tester,
  ) async {
    const tomorrow = '2026-12-13';
    final fixture = await _pump(tester, photos: [(tomorrow, _front)]);
    await _tap(tester, _tile(tomorrow, _side));
    await _tap(tester, _library);
    expect(fixture.stored, ['$_today side', '$tomorrow front']);

    // Das vorhandene Foto bleibt sichtbar und lässt sich ändern.
    await _tap(tester, _tile(tomorrow, _front));
    await _tap(tester, find.byKey(const ValueKey('photo-menu')));
    await _tap(tester, find.text('Datum oder Perspektive ändern'));
    await _tap(tester, find.text('Heute'));
    await _tap(tester, find.byKey(const ValueKey('photo-move')));
    expect(fixture.stored, ['$_today front', '$_today side']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('geht die Uhr während der Auswahl zurück, speichert das '
      'Formular nicht für einen künftigen Tag', (tester) async {
    var now = _now;
    final fixture = await _pump(
      tester,
      photos: [(_today, _front)],
      home: (fixture) =>
          ProgressPhotosScreen(model: fixture.model, clock: () => now),
    );
    await _tap(tester, _tile(_today, _side));
    final gate = fixture.capture.gate = Completer<void>();
    await _tap(tester, _library);
    now = _now.subtract(const Duration(days: 1));
    gate.complete();
    await settlePhotos(tester);
    expect(fixture.stored, ['$_today front']);
    expect(find.text(ProgressPhotoProblem.futureDay.message), findsOneWidget);

    await _tap(tester, _library);
    expect(fixture.stored, ['$_yesterday side', '$_today front']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('auch „Foto ändern“ legt nichts auf einen künftigen Tag, lässt '
      'ein Foto dort aber die Perspektive wechseln', (tester) async {
    var now = _now;
    final fixture = await _pump(
      tester,
      photos: [(_yesterday, _front), (_today, _back)],
      home: (fixture) =>
          ProgressPhotosScreen(model: fixture.model, clock: () => now),
    );
    Future<void> openMove(Finder tile) async {
      await _tap(tester, tile);
      await _tap(tester, find.byKey(const ValueKey('photo-menu')));
      await _tap(tester, find.text('Datum oder Perspektive ändern'));
    }

    final save = find.byKey(const ValueKey('photo-move'));
    await openMove(_tile(_yesterday, _front));
    await _tap(tester, find.text('Heute'));
    now = _now.subtract(const Duration(days: 1));
    await _tap(tester, save);
    expect(fixture.stored, ['$_yesterday front', '$_today back']);
    expect(find.text(ProgressPhotoProblem.futureDay.message), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Schließen').last);
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await settlePhotos(tester);

    await openMove(_tile(_today, _back));
    await _tap(tester, find.text('Seite').last);
    await _tap(tester, save);
    expect(fixture.stored, ['$_yesterday front', '$_today side']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Ersetzen fragt vor der Aufnahme', (tester) async {
    final fixture = await _pump(tester, photos: [(_today, _front)]);
    await _tap(tester, find.byKey(const ValueKey('photos-add')));

    await _tap(tester, _camera);
    await _tap(tester, find.text('Abbrechen'));
    expect(fixture.capture.cameraCalls, 0);

    await _tap(tester, _camera);
    await _tap(tester, find.text('Ersetzen'));
    expect(fixture.capture.cameraCalls, 1);
    expect(fixture.stored, ['$_today front']);
    expect(fixture.model.at(_today, _front)!.stamp, greaterThan(1));
  });

  testWidgets(
    'lässt sich die Liste nach dem Speichern nicht lesen, geht nichts '
    'ohne sie weiter',
    (tester) async {
      final fixture = await _pump(tester, photos: [(_yesterday, _front)]);
      await _tap(tester, find.byKey(const ValueKey('photos-add')));
      // Erst nach dem Schreiben: Der Ordner ist beim Speichern noch lesbar.
      fixture.writer.onWritten = () =>
          fixture.beforeAccess = () async =>
              throw const FileSystemException('busy');
      await _tap(tester, _library);
      expect(fixture.stored, ['$_yesterday front', '$_today front']);
      expect(
        find.text('Die Fotos konnten nicht geladen werden.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<GainerToolbarButton>(
              find.byKey(const ValueKey('photos-add')),
            )
            .onPressed,
        isNull,
      );

      fixture.beforeAccess = null;
      fixture.writer.onWritten = null;
      await _tap(tester, find.text('Erneut laden'));
      await _tap(tester, find.byKey(const ValueKey('photos-add')));
      await _tap(tester, _library);
      expect(find.text('Foto ersetzen?'), findsOneWidget);
      await _tap(tester, find.text('Abbrechen'));
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets(
    'scheitern Speichern und Liste, liest das offene Formular sie vor '
    'dem nächsten Versuch neu',
    (tester) async {
      final fixture = await _pump(tester, photos: [(_today, _front)]);
      // Auch die Seite darunter zeigt den Fehler.
      final error = find.descendant(
        of: find.byType(ProgressPhotoSheet),
        matching: find.byType(GainerErrorText),
      );
      Future<void> busy() async => throw const FileSystemException('busy');
      await _tap(tester, find.byKey(const ValueKey('photos-add')));
      await _tap(tester, _library);
      fixture.beforeAccess = busy;
      await _tap(tester, find.text('Ersetzen'));
      expect(error, findsOneWidget);
      expect(fixture.capture.libraryCalls, 1);

      // Weiter unlesbar: keine Aufnahme ins Ungewisse.
      await _tap(tester, _library);
      expect(error, findsOneWidget);
      expect(fixture.capture.libraryCalls, 1);

      fixture.beforeAccess = null;
      await _tap(tester, _library);
      expect(find.text('Foto ersetzen?'), findsOneWidget);
      await _tap(tester, find.text('Abbrechen'));
      expect(fixture.model.at(_today, _front)!.stamp, 1);
    },
  );

  testWidgets('ist nach dem Ändern offen, wo das Foto liegt, schließt die '
      'Ansicht', (tester) async {
    final fixture = await _pump(tester, photos: [(_today, _front)]);
    await _tap(tester, _tile(_today, _front));
    await _tap(tester, find.byKey(const ValueKey('photo-menu')));
    await _tap(tester, find.text('Datum oder Perspektive ändern'));
    await _tap(tester, find.text('Seite').last);
    // Der Ordner ist nur für das Neuladen nach dem Verschieben gesperrt.
    fixture.beforeAccess = () async {
      if (fixture.stored.contains('$_today side')) {
        throw const FileSystemException('busy');
      }
    };
    await _tap(tester, find.byKey(const ValueKey('photo-move')));
    expect(fixture.stored, ['$_today side']);
    expect(find.byType(ProgressPhotoViewer), findsNothing);
    expect(
      find.text('Die Fotos konnten nicht geladen werden.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
  });

  for (final cancel in [false, true]) {
    testWidgets('nach gescheitertem Löschen und Laden bleibt die Ansicht beim '
        'selben Foto, Ändern ${cancel ? 'abgebrochen' : 'gesichert'}', (
      tester,
    ) async {
      final fixture = await _pump(
        tester,
        photos: [(_today, _front), (_yesterday, _back)],
      );
      Future<void> choose(String action) async {
        await _tap(tester, find.byKey(const ValueKey('photo-menu')));
        await _tap(tester, find.text(action));
      }

      await _tap(tester, _tile(_today, _front));
      fixture.beforeAccess = () async =>
          throw const FileSystemException('busy');
      await choose('Löschen');
      await _tap(tester, find.text('Löschen').last);
      await tester.pump(const Duration(seconds: 5));
      fixture.beforeAccess = null;

      await choose('Datum oder Perspektive ändern');
      if (cancel) {
        await tester.runAsync(fixture.model.load);
        await _tap(tester, find.byIcon(CupertinoIcons.xmark).last);
      } else {
        await _tap(tester, find.text('Seite').last);
        await _tap(tester, find.byKey(const ValueKey('photo-move')));
        await tester.pump(const Duration(seconds: 5));
      }

      await choose('Löschen');
      await _tap(tester, find.text('Löschen').last);
      expect(fixture.stored, ['$_yesterday back']);
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('wechselt die Perspektive noch während des Neuladens, gilt die '
      'Rückfrage dem gewählten Ziel', (tester) async {
    final fixture = await _pump(tester, photos: [(_today, _front)]);
    await _tap(tester, find.byKey(const ValueKey('photos-add')));
    await _tap(tester, _library);
    fixture.beforeAccess = () async => throw const FileSystemException('busy');
    await _tap(tester, find.text('Ersetzen'));

    final gate = Completer<void>();
    fixture.beforeAccess = () => gate.future;
    // Ein Finger liegt schon auf „Seite“, ein zweiter startet die Auswahl.
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Seite').last),
    );
    await tester.tap(_library, pointer: 7);
    await tester.pump();
    await finger.up();
    await tester.pump();
    gate.complete();
    await settlePhotos(tester);
    expect(find.text('Foto ersetzen?'), findsOneWidget);
    expect(find.textContaining('schon ein Foto „Vorne“'), findsOneWidget);
    await _tap(tester, find.text('Abbrechen'));
    expect(fixture.model.at(_today, _front)!.stamp, 1);
  });

  testWidgets('wer das Formular während des Neuladens schließt, bekommt keine '
      'Mediathek mehr', (tester) async {
    final fixture = await _pump(tester, photos: [(_yesterday, _front)]);
    await _tap(tester, find.byKey(const ValueKey('photos-add')));
    fixture.writer.failure = ProgressPhotoFailure.other;
    fixture.capture.gate = Completer();
    await _tap(tester, _library);
    fixture.beforeAccess = () async => throw const FileSystemException('busy');
    fixture.capture.gate!.complete();
    await settlePhotos(tester);
    expect(fixture.capture.libraryCalls, 1);

    final gate = Completer<void>();
    fixture.beforeAccess = () => gate.future;
    await tester.tap(_library);
    await tester.pump();
    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pump();
    gate.complete();
    await settlePhotos(tester);
    expect(_library, findsNothing);
    expect(fixture.capture.libraryCalls, 1);
  });

  testWidgets('Abbruch und Fehler lassen alles, wie es war, und das Formular '
      'offen', (tester) async {
    final fixture = await _pump(tester, photos: [(_yesterday, _front)]);
    await _tap(tester, find.byKey(const ValueKey('photos-add')));

    fixture.capture.next = null;
    await _tap(tester, _library);
    expect(find.byType(GainerErrorText), findsNothing);

    fixture.capture.next = Uint8List(1);
    fixture.writer.failure = ProgressPhotoFailure.storageFull;
    await _tap(tester, _library);
    expect(find.textContaining('Speicher des iPhones ist voll'), findsOne);

    fixture.capture.errorCode = 'camera_permission_denied';
    await _tap(tester, _camera);
    await _tap(tester, find.text('Einstellungen öffnen'));
    expect(fixture.settingsOpened, 1);
    expect(_camera, findsOneWidget);
    expect(fixture.stored, ['$_yesterday front']);
  });

  // Jede Phase mit jedem Ereignis und jedem Ausgang. Danach gilt immer: Die
  // Seite darunter steht noch, das Formular ist zu oder lässt sich schließen,
  // und gespeichert ist nur, was der Nutzer nicht abgebrochen hat.
  group('Formular', () {
    Future<void> closeRoot(WidgetTester tester) async {
      // Wie `CloseRootRoutes.closeAll` beim Schließen des Kontos.
      final route = ModalRoute.of(tester.element(_library))!;
      Navigator.of(
        tester.element(_library),
        rootNavigator: true,
      ).removeRoute(route);
    }

    final events = <String, Future<void> Function(WidgetTester tester)?>{
      'nichts': null,
      'X': (tester) => tester.tap(find.byIcon(CupertinoIcons.xmark)),
      'Hintergrund': (tester) => tester.tapAt(const Offset(200, 100)),
      'Wischen': (tester) => tester.fling(
        find.text('Foto hinzufügen').last,
        const Offset(0, 500),
        2000,
      ),
      'Zurück': (tester) => tester.binding.handlePopRoute(),
      'Abmelden': closeRoot,
      'Seite darüber': (tester) async => unawaited(
        Navigator.of(tester.element(_library), rootNavigator: true).push(
          CupertinoPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => const Text('Training'),
          ),
        ),
      ),
    };
    const byUser = {'X', 'Hintergrund', 'Wischen', 'Zurück'};

    for (final saving in [false, true]) {
      for (final MapEntry(key: event, value: act) in events.entries) {
        for (final outcome in ['Erfolg', 'Fehler', 'Abbruch']) {
          if (saving && outcome == 'Abbruch') continue;
          for (final animating in [false, true]) {
            if (animating && act == null) continue;
            final phase = saving ? 'Speichern' : 'Auswahl';
            testWidgets('$phase, $event, $outcome'
                '${animating ? ', noch in Bewegung' : ''}', (tester) async {
              // Der Navigator der Seite liegt wie in der App in einem Tab
              // unter dem Root-Navigator, der die Sheets zeigt.
              final fixture = await _pump(
                tester,
                home: (fixture) => CupertinoTabView(
                  builder: (_) => ProgressPhotosScreen(
                    model: fixture.model,
                    clock: () => _now,
                  ),
                ),
              );
              final gate = Completer<void>();
              if (saving) {
                fixture.writer.gate = gate;
              } else {
                fixture.capture.gate = gate;
              }
              if (outcome == 'Fehler') {
                fixture.writer.failure = ProgressPhotoFailure.storageFull;
              }
              if (outcome == 'Abbruch') fixture.capture.next = null;
              await _tap(tester, find.byKey(const ValueKey('photos-first')));
              await _tap(tester, _library);

              await act?.call(tester);
              await tester.pump();
              if (!animating) await settlePhotos(tester);
              gate.complete();
              await settlePhotos(tester);
              if (find.text('Training').evaluate().isNotEmpty) {
                await tester.binding.handlePopRoute();
                await settlePhotos(tester);
              }

              final cancelled =
                  outcome == 'Abbruch' ||
                  !saving && (byUser.contains(event) || event == 'Abmelden');
              final saved = outcome == 'Erfolg' && !cancelled;
              expect(fixture.stored, saved ? ['$_today front'] : isEmpty);
              expect(find.byType(ProgressPhotosScreen), findsOneWidget);
              final closed =
                  saved ||
                  event == 'Abmelden' ||
                  !saving && byUser.contains(event);
              expect(_library, closed ? findsNothing : findsOneWidget);
              if (!closed) {
                expect(
                  find.byType(GainerErrorText),
                  outcome == 'Fehler' ? findsOneWidget : findsNothing,
                );
                await _tap(tester, find.byIcon(CupertinoIcons.xmark));
                expect(_library, findsNothing);
              }
              await tester.pump(const Duration(seconds: 5));
            });
          }
        }
      }
    }
  });

  testWidgets('antwortet die Mediathek nie, lässt sich das Formular trotzdem '
      'schließen', (tester) async {
    final fixture = await _pump(tester);
    fixture.capture.gate = Completer();
    await _tap(tester, find.byKey(const ValueKey('photos-first')));
    await _tap(tester, _library);
    await _tap(tester, find.byIcon(CupertinoIcons.xmark));
    expect(_library, findsNothing);
  });

  testWidgets('Schließen der Ansicht während des Löschens trifft nur sie', (
    tester,
  ) async {
    final fixture = await _pump(tester, photos: [(_today, _front)]);
    await _tap(tester, _tile(_today, _front));
    fixture.removalGate = Completer();
    await _tap(tester, find.byKey(const ValueKey('photo-menu')));
    await _tap(tester, find.text('Löschen'));
    await _tap(tester, find.text('Löschen').last);
    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pump();
    fixture.removalGate!.complete();
    await settlePhotos(tester);
    expect(find.byType(ProgressPhotosScreen), findsOneWidget);
    expect(fixture.stored, isEmpty);
  });

  testWidgets('eine beschädigte Datei sperrt nichts und lässt sich löschen', (
    tester,
  ) async {
    final fixture = await _pump(tester, photos: [(_today, _front)]);
    fixture.put(_today, _side, [1, 2, 3]);
    await tester.runAsync(fixture.model.load);
    await settlePhotos(tester);
    expect(find.text('Nicht lesbar'), findsOneWidget);

    await _tap(tester, _tile(_today, _side));
    expect(find.text('Nicht lesbar'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('photo-menu')));
    await _tap(tester, find.text('Löschen'));
    await _tap(tester, find.text('Löschen').last);

    expect(find.byType(ProgressPhotoViewer), findsNothing);
    expect(find.text('Nicht lesbar'), findsNothing);
    expect(fixture.stored, ['$_today front']);
  });

  testWidgets('VoiceOver nennt „Nicht lesbar“ an der Kachel und im Vergleich', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final fixture = await _pump(tester, photos: [(_yesterday, _front)]);
    fixture.put(_today, _front, [1, 2, 3]);
    await tester.runAsync(fixture.model.load);
    await settlePhotos(tester);
    expect(
      find.bySemanticsLabel('Vorne, Samstag, 12. Dezember, nicht lesbar'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Vorne, Freitag, 11. Dezember'),
      findsOneWidget,
    );

    await _tap(tester, find.byKey(const ValueKey('photos-compare')));
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Rechts: Vorne, Samstag, 12\. Dezember\s+Nicht lesbar$'),
      ),
      findsOneWidget,
    );
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await settlePhotos(tester);

    // Ein lesbares Foto an derselben Stelle nimmt den Hinweis zurück.
    await _tap(tester, find.byKey(const ValueKey('photos-add')));
    await _tap(tester, _library);
    await _tap(tester, find.text('Ersetzen'));
    expect(
      find.bySemanticsLabel('Vorne, Samstag, 12. Dezember'),
      findsOneWidget,
    );
    handle.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('scheitert das Löschen, bleibt das Foto sichtbar', (
    tester,
  ) async {
    final fixture = await _pump(tester, photos: [(_today, _front)]);
    fixture.removalsFail = true;
    await tester.longPress(_tile(_today, _front));
    await settlePhotos(tester);
    await _tap(tester, find.text('Löschen'));
    await _tap(tester, find.text('Löschen').last);
    expect(find.text('Löschen fehlgeschlagen'), findsOneWidget);
    expect(fixture.model.at(_today, _front), isNotNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Ändern verschiebt das Foto und fragt vor belegtem Ziel', (
    tester,
  ) async {
    final fixture = await _pump(
      tester,
      photos: [(_today, _front), (_today, _side)],
    );
    await _tap(tester, _tile(_today, _front));
    await _tap(tester, find.byKey(const ValueKey('photo-menu')));
    await _tap(tester, find.text('Datum oder Perspektive ändern'));
    final save = find.byKey(const ValueKey('photo-move'));
    expect(tester.widget<GainerPillButton>(save).onPressed, isNull);

    await _tap(tester, find.text('Seite').last);
    await _tap(tester, save);
    await _tap(tester, find.text('Abbrechen'));
    expect(fixture.stored, ['$_today front', '$_today side']);

    await _tap(tester, find.text('Gestern'));
    await _tap(tester, save);
    expect(fixture.stored, ['$_yesterday side', '$_today side']);
    // Die Ansicht folgt dem Foto.
    expect(find.text('11. Dez.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('„Alle Fotos löschen“ fragt nach und leert den Ordner', (
    tester,
  ) async {
    final fixture = await _pump(
      tester,
      photos: [(_today, _front), (_yesterday, _back)],
    );
    for (final answer in ['Abbrechen', 'Alle löschen']) {
      expect(fixture.stored, hasLength(2));
      await _tap(tester, find.byKey(const ValueKey('photos-menu')));
      await _tap(tester, find.text('Alle Fotos löschen'));
      await _tap(tester, find.text(answer));
    }
    expect(fixture.stored, isEmpty);
    expect(find.byKey(const ValueKey('photos-first')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('„Alle Fotos löschen“ meldet, wenn eines bleibt, und zeigt es', (
    tester,
  ) async {
    final fixture = await _pump(
      tester,
      photos: [(_yesterday, _back), (_today, _front)],
    );
    fixture.stuck = '${_yesterday}_back';
    await _tap(tester, find.byKey(const ValueKey('photos-menu')));
    await _tap(tester, find.text('Alle Fotos löschen'));
    await tester.tap(find.text('Alle löschen'));
    var reported = false;
    for (var i = 0; i < 20 && !reported; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      reported = find
          .text('Nicht alle Fotos wurden gelöscht')
          .evaluate()
          .isNotEmpty;
    }
    expect(reported, isTrue);
    expect(find.text('Fotos gelöscht'), findsNothing);
    await settlePhotos(tester);
    expect(fixture.stored, ['$_yesterday back']);
    expect(_tile(_yesterday, _back), findsOneWidget);
    expect(_tile(_today, _front), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('VoiceOver nennt Perspektive und Datum', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, photos: [(_today, _front)]);
    expect(
      find.bySemanticsLabel('Vorne, Samstag, 12. Dezember'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Seite, Samstag, 12. Dezember, kein Foto'),
      findsOneWidget,
    );
    handle.dispose();
  });

  group('Vergleich', () {
    const photos = [
      ('2026-10-01', _front),
      ('2026-11-01', _front),
      (_today, _front),
      ('2026-11-01', _back),
      (_today, _back),
      (_today, _side),
    ];

    testWidgets('beginnt mit dem ältesten und neuesten Foto, beide Tage '
        'sind wählbar', (tester) async {
      await _pump(tester, photos: photos);
      await _tap(tester, find.byKey(const ValueKey('photos-compare')));
      // „Seite“ gibt es nur an einem Tag.
      expect(
        tester
            .widget<GainerSegmentedControl<ProgressPhotoPose>>(
              find.byType(GainerSegmentedControl<ProgressPhotoPose>),
            )
            .options
            .keys,
        [_front, _back],
      );
      final left = find.byKey(const ValueKey('compare-left'));
      final right = find.byKey(const ValueKey('compare-right'));
      Finder inside(Finder side, String date) =>
          find.descendant(of: side, matching: find.text(date));
      expect(inside(left, '1. Okt.'), findsOneWidget);
      expect(inside(right, '12. Dez.'), findsOneWidget);

      await _tap(tester, left);
      expect(
        find.descendant(
          of: find.byType(GainerActionSheet<String>),
          matching: find.text('12. Dez.'),
        ),
        findsNothing,
        reason: 'der Tag gegenüber steht nicht zur Wahl',
      );
      await _tap(tester, find.text('1. Nov.'));
      expect(inside(left, '1. Nov.'), findsOneWidget);

      await _tap(tester, find.text('Hinten'));
      // Bei genau zwei Tagen gibt es nichts zu wählen.
      expect(left, findsNothing);
      expect(find.text('1. Nov.'), findsOneWidget);
      expect(find.text('12. Dez.'), findsOneWidget);
    });

    testWidgets('nennt ein gescheitertes Neuladen und lädt erneut', (
      tester,
    ) async {
      final fixture = await _pump(tester, photos: photos);
      await _tap(tester, find.byKey(const ValueKey('photos-compare')));
      fixture.beforeAccess = () async =>
          throw const FileSystemException('busy');
      await tester.runAsync(fixture.model.load);
      await settlePhotos(tester);
      expect(
        find.text('Die Fotos konnten nicht geladen werden.'),
        findsOneWidget,
      );

      fixture.beforeAccess = null;
      await _tap(tester, find.text('Erneut laden'));
      expect(find.byType(CompareProgressPhotosScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('compare-left')), findsOneWidget);
    });

    testWidgets('Bild', (tester) async {
      await _pump(
        tester,
        photos: photos,
        home: (fixture) => CompareProgressPhotosScreen(
          model: fixture.model,
          clock: () => _now,
        ),
      );
      await expectLater(
        find.byType(CompareProgressPhotosScreen),
        matchesGoldenFile('goldens/compare_progress_photos_light.png'),
      );
    }, tags: 'golden');
  });

  testWidgets('Seite im Bild', (tester) async {
    await _pump(
      tester,
      photos: [
        (_today, _front),
        (_today, _side),
        (_today, _back),
        ('2026-11-01', _front),
      ],
    );
    await expectLater(
      find.byType(ProgressPhotosScreen),
      matchesGoldenFile('goldens/progress_photos_light.png'),
    );
  }, tags: 'golden');

  for (final scale in [1.5, 2.0]) {
    testWidgets('nichts läuft bei Textgröße $scale über', (tester) async {
      await _pump(
        tester,
        photos: [(_today, _front), (_yesterday, _front)],
        textScale: scale,
        size: const Size(320, 568),
      );
      await _tap(tester, find.byKey(const ValueKey('photos-add')));
      await _tap(tester, find.byIcon(CupertinoIcons.xmark));
      await _tap(tester, find.byKey(const ValueKey('photos-compare')));
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await settlePhotos(tester);
      await tester.ensureVisible(_tile(_today, _front));
      await _tap(tester, _tile(_today, _front));
      expect(find.byType(ProgressPhotoViewer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
