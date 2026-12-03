import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../kennung_finder.dart';
import '../real_fonts.dart';
import 'component_harness.dart';

const _tabs = [
  GainerTabItem(label: 'Übersicht', icon: CupertinoIcons.square_grid_2x2),
  GainerTabItem(label: 'Training', icon: CupertinoIcons.flame),
  GainerTabItem(label: 'Ernährung', icon: CupertinoIcons.cart),
  GainerTabItem(label: 'Körper', icon: CupertinoIcons.person),
  GainerTabItem(label: 'Mehr', icon: CupertinoIcons.ellipsis),
];

Widget _tabBar({int current = 0}) => Align(
  alignment: Alignment.bottomCenter,
  child: GainerFloatingTabBar(
    items: _tabs,
    currentIndex: current,
    onTap: (_) {},
  ),
);

/// Fläche der Umkehrung bzw. des Daumens um [label].
/// Auswahlrahmen einer Form (R5 D.7): Vordergrund mit 1,5 pt.
BorderSide _frameOf(WidgetTester tester, Finder face) {
  final widget = tester.widget<AnimatedContainer>(face);
  final border = (widget.foregroundDecoration! as BoxDecoration).border!;
  return (border as Border).top;
}

BoxDecoration _faceAround(WidgetTester tester, String label) =>
    tester
            .widget<AnimatedContainer>(
              find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(AnimatedContainer),
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

Widget _segments({int? value = 0, ValueChanged<int>? onChanged}) =>
    GainerSegmentedControl<int>(
      options: const {0: 'Automatisch', 1: 'Hell', 2: 'Dunkel'},
      value: value,
      onChanged: onChanged ?? (_) {},
    );

Widget _calendar({DateTime? value, DateTime? today}) => SingleChildScrollView(
  child: GainerCalendar(
    value: value,
    today: today ?? DateTime(2026, 12, 1),
    onChanged: (_) {},
  ),
);

Finder _day(int day) =>
    find.byKey(ValueKey('gainer-calendar-day-2026-12-$day'));

BoxDecoration _dayFace(WidgetTester tester, int day) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: _day(day),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .decoration!
        as BoxDecoration;

Future<void> _pumpOpener(
  WidgetTester tester,
  Future<Object?> Function(BuildContext context) open,
  List<Object?> results,
) async {
  await tester.pumpWidget(
    componentHarness(
      child: Builder(
        builder: (context) => CupertinoButton(
          onPressed: () => open(context).then(results.add),
          child: const Text('Öffnen'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
}

Future<Object?> _openSheet(BuildContext context) => showGainerSheet<String>(
  context: context,
  builder: (sheetContext) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      GainerSheetHeader(
        title: 'Mahlzeit',
        trailing: GainerPillButton(
          label: 'Speichern',
          onPressed: () => Navigator.of(sheetContext).pop('saved'),
        ),
      ),
      const SizedBox(height: 200, child: Center(child: Text('Inhalt'))),
    ],
  ),
);

void main() {
  group('showGainerSheet', () {
    testWidgets('kurzes Ziehen federt zurück, schnelles Wischen schließt', (
      tester,
    ) async {
      final results = <Object?>[];
      await _pumpOpener(tester, _openSheet, results);
      expect(find.text('Mahlzeit'), findsOneWidget);
      expect(find.byType(GainerSheetGrabber), findsOneWidget);

      await tester.timedDrag(
        find.text('Inhalt'),
        const Offset(0, 30),
        const Duration(milliseconds: 400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mahlzeit'), findsOneWidget);

      await tester.fling(find.text('Inhalt'), const Offset(0, 300), 1500);
      await tester.pumpAndSettle();
      expect(find.text('Mahlzeit'), findsNothing);
      expect(results, [null]);
    });

    testWidgets('X schließt ohne Ergebnis, Aktion liefert Ergebnis', (
      tester,
    ) async {
      final results = <Object?>[];
      await _pumpOpener(tester, _openSheet, results);
      await tester.tap(find.bySemanticsLabel('Schließen'));
      await tester.pumpAndSettle();
      expect(results, [null]);

      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Speichern'));
      await tester.pumpAndSettle();
      expect(results, [null, 'saved']);
    });
  });

  group('GainerSwipeToDelete', () {
    Future<List<String>> pumpRow(WidgetTester tester) async {
      final deleted = <String>[];
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => GainerSwipeToDelete(
              dismissKey: const ValueKey('row'),
              confirm: () => confirmGainerDelete(
                context,
                title: 'Eintrag löschen?',
                message: 'Haferflocken wird entfernt.',
              ),
              onDeleted: () => deleted.add('row'),
              child: const SizedBox(
                height: 60,
                width: 300,
                child: Text('Haferflocken'),
              ),
            ),
          ),
        ),
      );
      return deleted;
    }

    testWidgets('Abbrechen lässt die Zeile stehen', (tester) async {
      final deleted = await pumpRow(tester);
      await tester.drag(find.text('Haferflocken'), const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(find.text('Eintrag löschen?'), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(deleted, isEmpty);
      expect(find.text('Haferflocken'), findsOneWidget);
    });

    testWidgets('Bestätigen löscht', (tester) async {
      final deleted = await pumpRow(tester);
      await tester.drag(find.text('Haferflocken'), const Offset(-400, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Löschen').last);
      await tester.pumpAndSettle();
      expect(deleted, ['row']);
    });

    testWidgets('Minus-Button meldet den Tipp', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        componentHarness(
          child: GainerDeleteMinusButton(
            semanticLabel: 'Haferflocken löschen',
            onPressed: () => taps++,
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Haferflocken löschen'));
      expect(taps, 1);
    });
  });

  group('GainerDateRow', () {
    testWidgets('klappt den Kalender auf und übernimmt einen Tag', (
      tester,
    ) async {
      final picked = <DateTime>[];
      final value = DateTime(2026, 10, 12, 8, 30);
      await tester.pumpWidget(
        componentHarness(
          child: SingleChildScrollView(
            child: GainerDateRow(
              title: 'Von',
              value: value,
              format: (date) => '${date.day}.${date.month}.${date.year}',
              onChanged: picked.add,
              shortcuts: const [],
            ),
          ),
        ),
      );
      expect(find.text('12.10.2026'), findsOneWidget);
      expect(find.byType(GainerCalendar), findsNothing);

      await tester.tap(find.text('Von'));
      await tester.pumpAndSettle();
      // Kein zweites Sheet: der Kalender steht direkt unter der Zeile.
      expect(find.byType(GainerCalendar), findsOneWidget);
      expect(find.text('Oktober 2026'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('gainer-calendar-day-2026-10-14')),
      );
      await tester.pumpAndSettle();
      // Die Uhrzeit des Werts bleibt erhalten, der Kalender klappt zu.
      expect(picked, [DateTime(2026, 10, 14, 8, 30)]);
      expect(find.byType(GainerCalendar), findsNothing);
    });

    testWidgets('erneutes Antippen schließt ohne Änderung', (tester) async {
      final picked = <DateTime>[];
      await tester.pumpWidget(
        componentHarness(
          child: SingleChildScrollView(
            child: GainerDateRow(
              title: 'Bis',
              value: DateTime(2026, 10, 18),
              format: (date) => '${date.day}.${date.month}.',
              onChanged: picked.add,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Bis'));
      await tester.pumpAndSettle();
      expect(find.byType(GainerCalendar), findsOneWidget);
      await tester.tap(find.text('Bis'));
      await tester.pumpAndSettle();
      expect(find.byType(GainerCalendar), findsNothing);
      expect(picked, isEmpty);
    });

    testWidgets('Tage außerhalb von Minimum und Maximum sind gesperrt', (
      tester,
    ) async {
      final picked = <DateTime>[];
      await tester.pumpWidget(
        componentHarness(
          child: SingleChildScrollView(
            child: GainerDateRow(
              title: 'Datum',
              value: DateTime(2026, 10, 12),
              maximum: DateTime(2026, 10, 12),
              format: (date) => '${date.day}.',
              onChanged: picked.add,
              shortcuts: const [],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Datum'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('gainer-calendar-day-2026-10-20')),
      );
      await tester.pumpAndSettle();
      expect(picked, isEmpty);
      expect(find.bySemanticsLabel('Nächster Monat'), findsOneWidget);
    });

    testWidgets('Uhrzeit: Stunde und Minute aus dem Raster', (tester) async {
      final picked = <DateTime>[];
      await tester.pumpWidget(
        componentHarness(
          child: SingleChildScrollView(
            child: GainerDateRow(
              title: 'Zu Bett',
              value: DateTime(2026, 10, 12, 23),
              mode: GainerDateMode.time,
              format: (date) => '${date.hour}:${date.minute}',
              onChanged: picked.add,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Zu Bett'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('gainer-time-hour-22')));
      await tester.pumpAndSettle();
      expect(picked.last, DateTime(2026, 10, 12, 22));
    });
  });

  testWidgets('GainerSectionHeader zeigt Titel in Geist und Zusatz (R5 D.3)', (
    tester,
  ) async {
    await tester.pumpWidget(
      componentHarness(
        child: const GainerSectionHeader(title: 'Mahlzeiten', trailing: '3'),
      ),
    );
    expect(find.text('MAHLZEITEN'), findsNothing);
    expect(find.text('Mahlzeiten'), findsOneWidget);
    expect(findKennung('Mahlzeiten'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('ein langer Kopf steht ohne Assert in Geist', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: const GainerSectionHeader(title: 'Training & Gesundheit'),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(GainerKennung), findsNothing);
    final text = tester.widget<Text>(find.text('Training & Gesundheit'));
    expect(text.style?.fontSize, GainerTypography.headline.fontSize);
    expect(text.style?.fontWeight, FontWeight.w600);
    expect(text.style?.color, GainerColors.light.primaryText);
  });

  testWidgets('GainerGroupedSection zeigt die Fußnote unter der Karte', (
    tester,
  ) async {
    await tester.pumpWidget(
      componentHarness(
        child: const GainerGroupedSection(
          header: 'Verbindung',
          footer: 'Änderungen werden mit deinem Konto abgeglichen.',
          children: [Text('Online')],
        ),
      ),
    );
    expect(
      find.text('Änderungen werden mit deinem Konto abgeglichen.'),
      findsOneWidget,
    );
  });

  testWidgets('GainerTextFieldRow zeigt Beschriftung, Einheit und Fehler', (
    tester,
  ) async {
    final values = <String>[];
    await tester.pumpWidget(
      componentHarness(
        child: GainerTextFieldRow(
          label: 'Zielgewicht',
          unit: 'kg',
          placeholder: '0',
          errorText: 'Bitte eine Zahl eingeben.',
          fieldKey: const ValueKey('target'),
          onChanged: values.add,
        ),
      ),
    );
    expect(find.text('Zielgewicht'), findsOneWidget);
    expect(find.text('kg'), findsOneWidget);
    expect(find.text('Bitte eine Zahl eingeben.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('target')), '76');
    expect(values, ['76']);
  });

  testWidgets('GainerScaffold aktualisiert beim Herunterziehen', (
    tester,
  ) async {
    var refreshed = 0;
    await tester.pumpWidget(
      componentHarness(
        child: GainerScaffold(
          title: 'Heute',
          onRefresh: () async => refreshed++,
          children: const [SizedBox(height: 2000, child: Text('Inhalt'))],
        ),
      ),
    );
    await tester.timedDrag(
      find.byType(CustomScrollView),
      const Offset(0, 300),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(refreshed, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Sheets bleiben mit offener Tastatur sichtbar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      componentHarness(
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => showGainerSheet<void>(
              context: context,
              builder: (_) =>
                  const CupertinoTextField(key: ValueKey('sheet-field')),
            ),
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    final field = tester.getRect(find.byKey(const ValueKey('sheet-field')));
    expect(field.bottom, lessThanOrEqualTo(844 - 336));
  });

  group('Hohe Sheets enden unter der Statusleiste', () {
    // iPhone mit Dynamic Island: 59 pt Statusleiste, 34 pt Home-Indikator.
    const statusBar = 59.0;
    const homeIndicator = 34.0;

    Future<void> openTallSheet(
      WidgetTester tester, {
      required double? heightFactor,
    }) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(
        top: statusBar,
        bottom: homeIndicator,
      );
      tester.view.viewPadding = const FakeViewPadding(
        top: statusBar,
        bottom: homeIndicator,
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showGainerSheet<void>(
                context: context,
                heightFactor: heightFactor,
                builder: (_) =>
                    ListView(children: const [SizedBox(height: 2000)]),
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
    }

    /// Gerundete Sheet-Fläche ohne ihren Außenrand.
    Rect sheetRect(WidgetTester tester) => tester
        .getRect(
          find
              .descendant(
                of: find.byType(GainerSheetFrame),
                matching: find.byType(Container),
              )
              .first,
        )
        .deflate(GainerSpacing.xs);

    for (final factor in [0.92, null]) {
      testWidgets('heightFactor $factor', (tester) async {
        await openTallSheet(tester, heightFactor: factor);
        final sheet = sheetRect(tester);
        expect(sheet.top, greaterThanOrEqualTo(statusBar));
        // Unten bleibt der Home-Indikator frei.
        expect(sheet.bottom, lessThanOrEqualTo(852 - homeIndicator));
      });
    }
  });

  testWidgets('Feste Sheet-Höhe schrumpft um die Tastatur', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    late double height;
    await tester.pumpWidget(
      componentHarness(
        child: Builder(
          builder: (context) {
            height = gainerSheetHeight(context, 0.9);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(height, closeTo(844 * 0.9 - 300, 0.01));
  });
  group('Tableiste', () {
    testWidgets('62 hoch, Radius 18, Panelfläche zu 94 % mit Kante, '
        'Unschärfe und Schatten', (tester) async {
      await tester.pumpWidget(componentHarness(child: _tabBar()));
      final colors = GainerColors.light;
      final bar = find.byType(GainerFloatingTabBar);
      expect(tester.getSize(bar).height, GainerSizes.tabBar);
      final container = tester.widget<Container>(
        find.descendant(of: bar, matching: find.byType(Container)).first,
      );
      final face = container.decoration! as BoxDecoration;
      expect(face.borderRadius, BorderRadius.circular(GainerRadii.tabBar));
      expect(face.boxShadow, GainerShadows.floating(Brightness.light));
      final edge =
          (container.foregroundDecoration! as BoxDecoration).border! as Border;
      expect(edge.top.color, colors.edge);
      expect(
        find.descendant(of: bar, matching: find.byType(BackdropFilter)),
        findsOneWidget,
      );
      final fill = tester.widget<ColoredBox>(
        find.descendant(of: bar, matching: find.byType(ColoredBox)).first,
      );
      expect(fill.color, colors.surface.withValues(alpha: 0.94));
    });

    testWidgets('gewählter Tab ist eine Auswahlform 66 × 50 mit Radius 12', (
      tester,
    ) async {
      await tester.pumpWidget(componentHarness(child: _tabBar(current: 1)));
      final colors = GainerColors.light;
      final chosen = _faceAround(tester, 'Training');
      expect(chosen.color, colors.selectionFill);
      expect(
        chosen.borderRadius,
        BorderRadius.circular(GainerRadii.tabSelection),
      );
      final face = find
          .ancestor(
            of: find.text('Training'),
            matching: find.byType(AnimatedContainer),
          )
          .first;
      expect(tester.getSize(face), GainerSizes.tabSelection);
      final frame = _frameOf(tester, face);
      expect(frame.width, 1.5);
      expect(frame.color, colors.selectionFrame);
      final label = tester.widget<Text>(find.text('Training')).style!;
      expect(label.color, colors.primaryText);
      expect(label.fontSize, GainerTypography.tabLabel.fontSize);
      expect(label.fontWeight, GainerTypography.tabLabel.fontWeight);
      expect(
        tester.widget<Icon>(find.byIcon(CupertinoIcons.flame)).color,
        colors.accentText,
      );

      expect(_faceAround(tester, 'Mehr').color?.a, 0);
      expect(
        tester.widget<Text>(find.text('Mehr')).style?.color,
        colors.secondaryText,
      );
      expect(
        tester.widget<Icon>(find.byIcon(CupertinoIcons.ellipsis)).color,
        colors.secondaryText,
      );
      // Nie Signal: Auswahl ist Fläche mit Rahmen.
      expect(chosen.color, isNot(colors.signal));
    });

    group('Überlauf auf 320 pt', () {
      setUpAll(loadGainerFonts);
      for (final scale in [1.4, 2.0]) {
        testWidgets('fünf Tabs, Textgröße $scale', (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            componentHarness(textScale: scale, child: _tabBar(current: 2)),
          );
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byType(GainerFloatingTabBar)).height,
            GainerSizes.tabBar,
          );
          // Die Beschriftungen bleiben fest und lesbar.
          final label = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.text('Ernährung'),
              matching: find.byType(RichText),
            ),
          );
          expect(label.textScaler.scale(11), 11);
          for (final item in _tabs) {
            final rect = tester.getRect(find.text(item.label));
            expect(rect.left, greaterThanOrEqualTo(GainerSpacing.m));
            expect(rect.right, lessThanOrEqualTo(320 - GainerSpacing.m));
          }
        });
      }
    });
  });

  group('GainerSegmentedControl', () {
    testWidgets('Spur Radius 10, Daumen Radius 8 mit Rahmen, gewähltes Label '
        '600 in Textfarbe, freie in Sekundärtext', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: Align(alignment: Alignment.topCenter, child: _segments()),
        ),
      );
      final colors = GainerColors.light;
      final track = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(GainerSegmentedControl<int>),
              matching: find.byType(Container),
            )
            .first,
      );
      final trackFace = track.decoration! as BoxDecoration;
      expect(trackFace.color, colors.segmentTrack);
      expect(trackFace.borderRadius, BorderRadius.circular(10));
      final thumb = _faceAround(tester, 'Automatisch');
      expect(thumb.color, colors.segmentThumb);
      expect(thumb.borderRadius, BorderRadius.circular(8));
      final thumbFrame = _frameOf(
        tester,
        find
            .ancestor(
              of: find.text('Automatisch'),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(thumbFrame.color, colors.selectionFrame);
      expect(thumbFrame.width, 1.5);
      expect(_faceAround(tester, 'Hell').color?.a, 0);

      final chosen = tester.widget<Text>(find.text('Automatisch')).style!;
      expect(chosen.color, colors.primaryText);
      expect(chosen.fontWeight, FontWeight.w600);
      final free = tester.widget<Text>(find.text('Hell')).style!;
      expect(free.color, colors.secondaryText);
      expect(free.fontWeight, FontWeight.w400);

      final control = tester.getSize(find.byType(GainerSegmentedControl<int>));
      expect(control.height, GainerSizes.minHit);
      expect(tester.getSize(find.byWidget(track)).height, 40);
    });

    testWidgets('hell mit „Kontrast erhöhen“ stehen freie Labels in '
        'Textfarbe', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          highContrast: true,
          child: Align(alignment: Alignment.topCenter, child: _segments()),
        ),
      );
      final free = tester.widget<Text>(find.text('Hell')).style!;
      expect(free.color, GainerColors.lightHighContrast.primaryText);
      expect(free.fontWeight, FontWeight.w400);
    });

    testWidgets('Tipp auf Label und Rand wählt, VoiceOver meldet ausgewählt', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var value = 0;
      await tester.pumpWidget(
        componentHarness(
          child: Align(
            alignment: Alignment.topCenter,
            child: StatefulBuilder(
              builder: (context, setState) => _segments(
                value: value,
                onChanged: (next) => setState(() => value = next),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Dunkel'));
      await tester.pumpAndSettle();
      expect(value, 2);
      // Der Rand über der Spur gehört zur Trefferfläche.
      final control = tester.getRect(find.byType(GainerSegmentedControl<int>));
      await tester.tapAt(Offset(control.center.dx, control.top + 1));
      await tester.pumpAndSettle();
      expect(value, 1);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Hell')),
        isSemantics(
          label: 'Hell',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Automatisch')),
        isSemantics(
          label: 'Automatisch',
          isButton: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('ohne Wert zeigt kein Segment einen Daumen', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: Align(
            alignment: Alignment.topCenter,
            child: _segments(value: null),
          ),
        ),
      );
      for (final label in ['Automatisch', 'Hell', 'Dunkel']) {
        expect(_faceAround(tester, label).color?.a, 0);
      }
    });
  });

  group('GainerCalendar', () {
    testWidgets('heute: Zahl 600 mit Strich, keine Umkehrung, 40 × 40 mit '
        'Radius 8', (tester) async {
      await tester.pumpWidget(componentHarness(child: _calendar()));
      final colors = GainerColors.light;
      final today = _dayFace(tester, 1);
      expect(today.color?.a ?? 0, 0);
      expect(today.borderRadius, BorderRadius.circular(GainerRadii.chip));
      expect(today.shape, BoxShape.rectangle);
      final face = find.descendant(
        of: _day(1),
        matching: find.byType(AnimatedContainer),
      );
      expect(tester.getSize(face), const Size.square(40));
      final number = tester.widget<Text>(
        find.descendant(of: _day(1), matching: find.text('1')),
      );
      expect(number.style?.color, colors.primaryText);
      expect(number.style?.fontWeight, FontWeight.w600);
      final mark = find.descendant(
        of: _day(1),
        matching: find.byKey(const ValueKey('gainer-calendar-today-mark')),
      );
      expect(tester.getSize(mark), const Size(12, 2));
      // Der Strich steht unter der Zahl.
      expect(
        tester.getCenter(mark).dy,
        greaterThan(tester.getCenter(find.text('1')).dy),
      );
    });

    testWidgets('gewählt ist eine Auswahlform: Fläche und 1,5-pt-Rahmen', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(child: _calendar(value: DateTime(2026, 12, 9))),
      );
      final colors = GainerColors.light;
      final chosen = _dayFace(tester, 9);
      expect(chosen.color, colors.selectionFill);
      final frame = _frameOf(
        tester,
        find.descendant(of: _day(9), matching: find.byType(AnimatedContainer)),
      );
      expect(frame.width, 1.5);
      expect(frame.color, colors.selectionFrame);
      expect(
        tester
            .widget<Text>(
              find.descendant(of: _day(9), matching: find.text('9')),
            )
            .style
            ?.color,
        colors.primaryText,
      );
    });

    testWidgets('heute und gewählt: Auswahlform mit Strich', (tester) async {
      await tester.pumpWidget(
        componentHarness(child: _calendar(value: DateTime(2026, 12, 1))),
      );
      final colors = GainerColors.light;
      expect(_dayFace(tester, 1).color, colors.selectionFill);
      final frame = _frameOf(
        tester,
        find.descendant(of: _day(1), matching: find.byType(AnimatedContainer)),
      );
      expect(frame.width, 1.5);
      expect(frame.color, colors.selectionFrame);
      expect(
        find.descendant(
          of: _day(1),
          matching: find.byKey(const ValueKey('gainer-calendar-today-mark')),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('gainer-calendar-today-fill')),
        findsNothing,
      );
    });

    testWidgets('Pfeile sind Werkzeugtasten', (tester) async {
      await tester.pumpWidget(componentHarness(child: _calendar()));
      expect(
        find.ancestor(
          of: find.byIcon(CupertinoIcons.chevron_left),
          matching: find.byType(GainerToolbarButton),
        ),
        findsOneWidget,
      );
    });

    group('Überlauf auf 320 pt', () {
      setUpAll(loadGainerFonts);
      for (final scale in [1.3, 2.0]) {
        testWidgets('Textgröße $scale', (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            componentHarness(
              textScale: scale,
              child: _calendar(value: DateTime(2026, 12, 1)),
            ),
          );
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const ValueKey('gainer-calendar-title')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    });
  });

  group('GainerScaffold', () {
    testWidgets('großer Titel in display, kompakter Titel in headline', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: const GainerScaffold(
            title: 'Mehr',
            children: [Text('Inhalt')],
          ),
        ),
      );
      final theme = CupertinoTheme.of(tester.element(find.text('Inhalt')))
          .textTheme;
      expect(
        theme.navLargeTitleTextStyle.fontSize,
        GainerTypography.display.fontSize,
      );
      expect(
        theme.navLargeTitleTextStyle.fontWeight,
        GainerTypography.display.fontWeight,
      );
      expect(
        theme.navTitleTextStyle.fontSize,
        GainerTypography.headline.fontSize,
      );
      expect(
        theme.navLargeTitleTextStyle.color,
        GainerColors.light.primaryText,
      );
    });

    testWidgets('Kennung über dem Titel, beide unter der Kopfzeile', (
      tester,
    ) async {
      // Hochformat: Quer zeigt die Navigationsleiste keinen großen Titel.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        componentHarness(
          child: const GainerScaffold(
            title: 'Übersicht',
            eyebrow: 'Di · 1. Dezember',
            collapsedTitle: false,
            children: [Text('Inhalt')],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final eyebrow = tester.getRect(find.text('DI · 1. DEZEMBER'));
      final title = tester.getRect(find.text('Übersicht'));
      expect(eyebrow.bottom, lessThanOrEqualTo(title.top + 0.5));
      expect(eyebrow.left, moreOrLessEquals(title.left, epsilon: 0.5));
      // 8–10 pt unter der Leiste mit den Toolbar-Aktionen (Spec 6.2).
      final bar = tester.getRect(find.byType(CupertinoNavigationBar)).bottom;
      expect(eyebrow.top - bar, inInclusiveRange(8, 10.5));
    });

    group('Kennung und Titel auf 320 pt', () {
      setUpAll(loadGainerFonts);
      for (final scale in [1.3, 2.0]) {
        testWidgets('Textgröße $scale', (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            componentHarness(
              textScale: scale,
              child: const GainerScaffold(
                title: 'Trainingsübersicht',
                eyebrow: 'Di · 1. Dezember',
                collapsedTitle: false,
                children: [Text('Inhalt')],
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          final eyebrow = tester.getRect(find.text('DI · 1. DEZEMBER'));
          final title = tester.getRect(find.text('Trainingsübersicht'));
          expect(eyebrow.bottom, lessThanOrEqualTo(title.top + 0.5));
          expect(title.right, lessThanOrEqualTo(320));
          final bar = tester
              .getRect(find.byType(CupertinoNavigationBar))
              .bottom;
          expect(eyebrow.top, greaterThanOrEqualTo(bar + 8 - 0.5));
        });
      }
    });

    testWidgets('Statusleiste folgt der Helligkeit', (tester) async {
      for (final (brightness, style) in [
        (Brightness.light, SystemUiOverlayStyle.dark),
        (Brightness.dark, SystemUiOverlayStyle.light),
      ]) {
        await tester.pumpWidget(
          componentHarness(
            brightness: brightness,
            child: const GainerScaffold(
              title: 'Mehr',
              children: [Text('Inhalt')],
            ),
          ),
        );
        final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find
              .descendant(
                of: find.byType(GainerScaffold),
                matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
              )
              .first,
        );
        expect(region.value, style);
      }
    });
  });
}
