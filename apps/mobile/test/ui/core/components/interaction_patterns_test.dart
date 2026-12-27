import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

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

  testWidgets('ein langer Kopf steht ohne Assert in Geist', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: const GainerSectionHeader(title: 'Training & Gesundheit'),
      ),
    );
    expect(tester.takeException(), isNull);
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
  });

  group('GainerCalendar', () {
    testWidgets('reduzierte Bewegung: der Pfeil neben dem Monat springt', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: _calendar(value: DateTime(2026, 12, 1)),
            ),
          ),
        ),
      );
      final title = find.byKey(const ValueKey('gainer-calendar-title'));
      final arrow = find.descendant(
        of: title,
        matching: find.byType(RotationTransition),
      );
      expect(tester.widget<RotationTransition>(arrow).turns.value, 0);

      await tester.tap(title);
      await tester.pump();

      expect(tester.widget<RotationTransition>(arrow).turns.value, 0.25);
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
