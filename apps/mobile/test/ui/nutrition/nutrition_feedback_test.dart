import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_day_kind.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../core/kennung_finder.dart';

const _accountId = '00000000-0000-4000-8000-000000000004';
const _date = '2026-10-12';
const _entryId = '00000000-0000-4000-8000-000000000201';

/// Rückmeldung, Haptik, Rückfragen und VoiceOver im Bereich Ernährung.
void main() {
  late List<String> haptics;

  setUp(() {
    haptics = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('ohne Online-Anbindung sind Schätzung und Etikett gesperrt '
      'und nennen den Grund; Barcode sucht in Gespeichert', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    for (final mode in ['estimate', 'label']) {
      final tile = tester.widget<GainerPressable>(
        find.byKey(ValueKey('nutrition-mode-$mode'), skipOffstage: false),
      );
      expect(tile.onTap, isNull, reason: mode);
    }
    // Der Barcode sucht offline in den gespeicherten Lebensmitteln.
    expect(
      tester
          .widget<GainerPressable>(
            find.byKey(
              const ValueKey('nutrition-mode-barcode'),
              skipOffstage: false,
            ),
          )
          .onTap,
      isNotNull,
    );
    // Der Grund steht einmal unter den Kacheln.
    expect(
      find.text('KI-Schätzung und Etikett scannen: Nur mit Verbindung.'),
      findsOneWidget,
    );
    final search = tester.widget<GainerPressable>(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-mode-search')),
        matching: find.byType(GainerPressable),
      ),
    );
    expect(search.onTap, isNotNull);
    expect(
      tester
          .widget<GainerPressable>(
            find.byKey(const ValueKey('nutrition-mode-manual')),
          )
          .onTap,
      isNotNull,
    );
  });

  testWidgets('mit Online-Anbindung sind die Wege verfügbar', (tester) async {
    await _pump(tester, online: _Online());
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    final tile = tester.widget<GainerPressable>(
      find.byKey(const ValueKey('nutrition-mode-barcode')),
    );
    expect(tile.onTap, isNotNull);
    expect(find.byKey(const ValueKey('nutrition-mode-offline')), findsNothing);
  });

  testWidgets('Hinzufügen bestätigt kurz mit Haptik statt bleibender Karte', (
    tester,
  ) async {
    final vm = await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('nutrition-mode-salt'), skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-salt')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teelöffel'));
    await tester.pump();
    final add = find.byKey(const ValueKey('nutrition-salt-add'));
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(vm.statusKind, NutritionStatusKind.success);
    expect(find.text('„Salz“ hinzugefügt.'), findsOneWidget);
    expect(haptics, contains('HapticFeedbackType.lightImpact'));

    // Die Bestätigung verschwindet von selbst.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('„Salz“ hinzugefügt.'), findsNothing);
  });

  testWidgets('Salz-Schnellwahl meldet die Auswahl an VoiceOver', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('nutrition-mode-salt'), skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-salt')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teelöffel'));
    await tester.pump();

    final selected = tester.widget<GainerListRow>(
      find.byKey(const ValueKey('nutrition-salt-6.0')),
    );
    final other = tester.widget<GainerListRow>(
      find.byKey(const ValueKey('nutrition-salt-0.5')),
    );
    expect(selected.selected, isTrue);
    expect(other.selected, isFalse);
    expect(
      tester.getSemantics(find.text('Teelöffel')),
      isSemantics(isSelected: true),
    );
    // Der Zurück-Pfeil heißt für VoiceOver „Zurück“.
    expect(
      tester
          .widget<GainerToolbarButton>(
            find.byKey(const ValueKey('nutrition-entry-options')),
          )
          .semanticLabel,
      'Zurück',
    );
    handle.dispose();
  });

  testWidgets('„Mehrere hinzufügen“ steht ohne langes Drücken im Sheet', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    final row = find.byKey(
      const ValueKey('nutrition-add-several'),
      skipOffstage: false,
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    // Ein sichtbarer Schalter statt einer Navigationszeile; er lässt sich
    // wieder ausschalten.
    expect(find.byKey(const ValueKey('nutrition-entry-done')), findsOneWidget);
    expect(
      tester
          .widget<CupertinoSwitch>(
            find.descendant(of: row, matching: find.byType(CupertinoSwitch)),
          )
          .value,
      isTrue,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-entry-done')), findsNothing);
  });

  testWidgets('„+“ der Mahlzeit bietet „Mehrere hinzufügen“ auch für '
      'VoiceOver an', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    final add = find.byKey(const ValueKey('meal-add-breakfast'));
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(add),
      isSemantics(
        isButton: true,
        label: 'Zum Frühstück hinzufügen',
        customActions: [
          const CustomSemanticsAction(label: 'Mehrere hinzufügen'),
        ],
      ),
    );
    expect(tester.getSize(add).height, greaterThanOrEqualTo(44));
    handle.dispose();
  });

  testWidgets('Eintrag bearbeiten: Schließen mit Änderungen fragt nach', (
    tester,
  ) async {
    final vm = await _pump(tester, entries: true);
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-$_entryId')));
    await tester.pumpAndSettle();

    // Unverändert schließt X ohne Rückfrage.
    await tester.tap(find.byKey(const ValueKey('nutrition-edit-close')));
    await tester.pumpAndSettle();
    expect(find.text('Eintrag bearbeiten'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nutrition-entry-$_entryId')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-edit-name')),
      'Skyr',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nutrition-edit-close')));
    await tester.pumpAndSettle();
    expect(find.text('Änderungen verwerfen?'), findsOneWidget);

    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(find.text('Eintrag bearbeiten'), findsOneWidget);
    expect(find.text('Skyr'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nutrition-edit-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    expect(find.text('Eintrag bearbeiten'), findsNothing);
    expect(vm.snapshot!.day.entries.single.productName, 'Joghurt');
  });

  testWidgets('Löschen per Wischen bestätigt mit Lösch-Haptik', (tester) async {
    final vm = await _pump(tester, entries: true);
    await tester.drag(
      find.byKey(const ValueKey('nutrition-entry-$_entryId')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(vm.snapshot!.day.entries, isEmpty);
    expect(find.text('Eintrag entfernt.'), findsOneWidget);
    expect(haptics, contains('HapticFeedbackType.mediumImpact'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('Einträge anordnen: Griff 44 pt und VoiceOver-Aktionen', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final vm = await _pump(tester, entries: true, second: true);
    await tester.longPress(
      find.byKey(const ValueKey('nutrition-entry-$_entryId')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verschieben'));
    await tester.pumpAndSettle();

    final handleFinder = find.byKey(const ValueKey('reorder-handle-$_entryId'));
    expect(tester.getSize(handleFinder), const Size(44, 44));

    final row = tester.getSemantics(
      find.ancestor(
        of: handleFinder,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              (widget.properties.label?.startsWith('Joghurt') ?? false),
        ),
      ),
    );
    expect(
      row,
      isSemantics(
        label: 'Joghurt, Position 1 von 2',
        customActions: [const CustomSemanticsAction(label: 'Nach unten')],
      ),
    );
    final action = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: 'Nach unten'),
    );
    row.owner!.performAction(row.id, SemanticsAction.customAction, action);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();

    final ordered = [...vm.snapshot!.day.entries]
      ..sort((a, b) => a.position.compareTo(b.position));
    expect(ordered.map((entry) => entry.productName), ['Quark', 'Joghurt']);
    handle.dispose();
  });

  testWidgets('Anzahl-Feld hat ein VoiceOver-Label', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('nutrition-piece-toggle'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    // Die Anzahl erscheint mit dem Gewicht pro Stück.
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-piece-grams')),
      '60',
    );
    await tester.pumpAndSettle();

    final field = tester.getSemantics(
      find.byKey(const ValueKey('piece-count-field')),
    );
    expect(field.label, contains('Anzahl in Stück'));
    expect(field, isSemantics(isTextField: true));
    handle.dispose();
  });

  testWidgets('Tagesart-Chip hat mindestens 44 pt Trefferfläche', (
    tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: NutritionDayKindChip(
            kind: NutritionDayKind.rest,
            manual: false,
            onTap: () {},
          ),
        ),
      ),
    );
    final size = tester.getSize(
      find.byKey(const ValueKey('nutrition-day-kind-chip')),
    );
    expect(size.height, greaterThanOrEqualTo(44));
    expect(size.width, greaterThanOrEqualTo(44));
  });

  testWidgets('Tagesvorlage: langes Drücken öffnet Bearbeiten und Löschen', (
    tester,
  ) async {
    final vm = await _pump(tester, entries: true, template: true);
    await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bibliothek'));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('day-template-Frühstück'));
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.longPress(row);
    await tester.pumpAndSettle();
    expect(find.text('Bearbeiten'), findsOneWidget);
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();
    expect(find.text('Vorlage löschen?'), findsOneWidget);
    await tester.tap(find.text('Löschen').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(vm.snapshot!.templates, isEmpty);
    expect(find.text('Vorlage gelöscht.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('dieselbe Bestätigung zweimal hintereinander kommt zweimal', (
    tester,
  ) async {
    final vm = await _pump(tester);
    vm.discardEstimate();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    vm.discardEstimate();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      haptics.where((type) => type == 'HapticFeedbackType.mediumImpact'),
      hasLength(2),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('ein neues ViewModel wiederholt seine alte Bestätigung nicht', (
    tester,
  ) async {
    final first = await _pump(tester);
    final other = NutritionViewModel(
      repository: first.repository,
      localDate: _date,
    );
    addTearDown(other.dispose);
    // Meldung aus der Zeit, bevor der Screen dieses ViewModel zeigt.
    other.discardEstimate();
    // Gleicher Baum wie in _pump: Der State bleibt und bekommt das neue
    // ViewModel über didUpdateWidget.
    await tester.pumpWidget(
      CupertinoApp(
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: 1,
          maxScaleFactor: 1,
          child: NutritionScreen(viewModel: other),
        ),
      ),
    );
    // Eine Benachrichtigung ohne neue Meldung bestätigt nichts.
    other.selectMeal(NutritionMeal.lunch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Schätzung verworfen.'), findsNothing);
    expect(haptics, isNot(contains('HapticFeedbackType.mediumImpact')));
  });

  testWidgets('Barcode: die Kachel scannt sofort, ein Treffer öffnet die '
      'Menge mit Erfolgs-Haptik, Abbruch gibt kein Feedback', (tester) async {
    final capture = _Capture();
    final vm = await _pump(tester, online: _Online(), capture: capture);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    capture.barcode = '4001234567890';
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-barcode')));
    await tester.pumpAndSettle();
    expect(capture.scans, 1);
    expect(vm.barcodeFood?.name, 'Testprodukt');
    expect(haptics, ['HapticFeedbackType.successNotification']);
    // Ohne Zwischenseite und ohne „Gefunden“-Tipp direkt im Mengenschritt.
    expect(find.byKey(const ValueKey('nutrition-amount-food')), findsOneWidget);
    expect(find.text('Testprodukt'), findsOneWidget);

    // „Zurück“ führt zur Barcode-Seite mit dem Treffer; die Kamera startet
    // dort nicht von selbst.
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
    await tester.pumpAndSettle();
    expect(capture.scans, 1);
    expect(findKennung('Gefunden'), findsOneWidget);

    // Abgebrochener Scan: kein Feedback aus dem Stand davor.
    haptics.clear();
    capture.barcode = null;
    await tester.tap(find.text('Erneut scannen'));
    await tester.pumpAndSettle();
    expect(capture.scans, 2);
    expect(haptics, isEmpty);
  });

  testWidgets('Barcode: Abbruch direkt nach der Kachel führt zur Startseite', (
    tester,
  ) async {
    final capture = _Capture();
    await _pump(tester, online: _Online(), capture: capture);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    capture.barcode = null;
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-barcode')));
    await tester.pumpAndSettle();

    expect(capture.scans, 1);
    expect(haptics, isEmpty);
    expect(
      find.byKey(const ValueKey('nutrition-mode-barcode')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('nutrition-barcode-scan')), findsNothing);
  });

  testWidgets('Barcode: „nicht gefunden“ warnt und bietet „Erneut scannen“ '
      'und „Manuell erfassen“ an', (tester) async {
    final capture = _Capture();
    await _pump(tester, online: _Online(), capture: capture);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    capture.barcode = '40012345678901';
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-barcode')));
    await tester.pumpAndSettle();

    expect(haptics, ['HapticFeedbackType.warningNotification']);
    // Der Titel der Seite ersetzt den Hinweis.
    expect(find.text('Produkt nicht gefunden'), findsOneWidget);
    expect(find.text('Kein Produkt zu diesem Barcode gefunden.'), findsNothing);
    expect(
      find.byKey(const ValueKey('nutrition-barcode-retry')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-barcode-manual')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-entry-name')), findsOneWidget);
    // Der Barcode wird nicht ins Formular übernommen.
    expect(find.textContaining('40012345678901'), findsNothing);
  });

  testWidgets('Barcode: ein Fehler nach der Kachel bleibt auf der '
      'Barcode-Seite mit „Erneut scannen“ und „Manuell erfassen“', (
    tester,
  ) async {
    final capture = _Capture();
    final vm = await _pump(tester, online: _Online(), capture: capture);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    capture.barcode = 'kein-barcode';
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-barcode')));
    await tester.pumpAndSettle();

    expect(vm.errorMessage, isNotNull);
    expect(find.byType(GainerErrorText), findsOneWidget);
    expect(
      find.byKey(const ValueKey('nutrition-barcode-retry')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('nutrition-barcode-manual')),
      findsOneWidget,
    );
    // Kein Rücksprung zur Startseite und keine Erfolgs- oder Warnhaptik.
    expect(find.byKey(const ValueKey('nutrition-mode-barcode')), findsNothing);
    expect(haptics, isNot(contains('HapticFeedbackType.successNotification')));
    expect(haptics, isNot(contains('HapticFeedbackType.warningNotification')));
  });

  testWidgets('Barcode: „Mehrere hinzufügen“ startet die Kamera nach dem '
      'Speichern nicht erneut', (tester) async {
    final capture = _Capture();
    final vm = await _pump(tester, online: _Online(), capture: capture);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-add-several')));
    await tester.pumpAndSettle();

    capture.barcode = '4001234567890';
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-barcode')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
    await tester.pumpAndSettle();

    expect(vm.snapshot!.day.entries.map((e) => e.productName), ['Testprodukt']);
    expect(capture.scans, 1);
    expect(vm.barcodeFood, isNull);
    expect(find.text('Nächsten Barcode scannen'), findsOneWidget);
  });

  test('lookupBarcode liefert nur nach einem Nachschlagen true', () async {
    final capture = _Capture();
    final vm = NutritionViewModel(
      repository: NutritionRepository(
        store: LocalSyncStore(
          database: _memoryDatabase(),
          accountId: _accountId,
        ),
        clock: () => DateTime.utc(2026, 10, 12, 10),
        online: _Online(),
        capture: capture,
      ),
      localDate: _date,
    );
    addTearDown(vm.dispose);

    capture.barcode = '4001234567890';
    expect(await vm.lookupBarcode(), isTrue);
    capture.barcode = '40012345678901';
    expect(await vm.lookupBarcode(), isTrue);
    expect(vm.barcodeFood, isNull);
    capture.barcode = null;
    expect(await vm.lookupBarcode(), isFalse);
    capture.barcode = 'kein-barcode';
    expect(await vm.lookupBarcode(), isFalse);
    expect(vm.errorMessage, isNotNull);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Tageskarte bei Textgröße $scale ohne Überlauf, Makros '
        'ungekürzt', (tester) async {
      await _pump(tester, entries: true, scale: scale);
      await tester.scrollUntilVisible(
        find.text('Kohlenhydrate'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text('Kohlenhydrate'));
      // Als Zeilen stehen Namen und Werte ungekürzt und unverkleinert; nur
      // die Leitzahl passt sich an.
      expect(text.maxLines, isNull);
      expect(
        find.ancestor(
          of: find.text('Kohlenhydrate'),
          matching: find.byType(FittedBox),
        ),
        findsNothing,
      );
    });
  }
}

Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  NutritionOnlineProvider? online,
  CapturePlatform? capture,
  bool entries = false,
  bool second = false,
  bool template = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = _memoryDatabase();
  var nextId = 500;
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: () =>
        '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
    clock: () => DateTime.utc(2026, 10, 12, 10),
    online: online,
    capture: capture,
  );
  if (entries) {
    for (final (index, name) in ['Joghurt', if (second) 'Quark'].indexed) {
      await repository.saveEntry(
        _date,
        NutritionEntry(
          entryId: index == 0
              ? _entryId
              : '00000000-0000-4000-8000-00000000020${index + 1}',
          meal: NutritionMeal.breakfast,
          position: index,
          productName: name,
          brand: null,
          amountGrams: 100,
          per100Grams: const NutritionTotals(kilocalories: 60),
          source: null,
        ),
      );
    }
  }
  if (template) {
    await repository.saveDayAsTemplate(_date, name: 'Frühstück');
  }
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: _date,
  );
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      home: MediaQuery.withClampedTextScaling(
        minScaleFactor: scale,
        maxScaleFactor: scale,
        child: NutritionScreen(viewModel: viewModel),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return viewModel;
}

LocalDatabase _memoryDatabase() {
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  return database;
}

/// Online-Anbindung; nur der Barcode „4001234567890“ hat ein Produkt.
class _Online implements NutritionOnlineProvider {
  @override
  Future<NutritionFood?> lookupBarcode(String barcode) async =>
      barcode == '4001234567890'
      ? NutritionFood(
          name: 'Testprodukt',
          brand: null,
          per100Grams: const NutritionTotals(kilocalories: 90),
          source: NutritionSource(
            provider: 'Open Food Facts',
            barcode: barcode,
            retrievedAtUtc: DateTime.utc(2026, 10, 12, 10),
            basisGrams: 100,
          ),
        )
      : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Scanner, der [barcode] liefert; null heißt abgebrochen.
class _Capture implements CapturePlatform {
  String? barcode;
  int scans = 0;

  @override
  Future<String?> scanBarcode() async {
    scans++;
    return barcode;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
