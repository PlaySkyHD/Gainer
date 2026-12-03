import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';
import 'display_harness.dart';

/// Große Schrift (Council R3/R4 S1): Schnellwahl im Datums-Kalender und
/// Segment-Beschriftungen wachsen mit der Textgröße, brechen nur zwischen
/// Wörtern um und schrumpfen nie.
void main() {
  setUpAll(loadGainerFonts);

  final today = DateTime(2026, 12, 3);
  List<GainerDateShortcut> weeks() => [
    for (final weeks in [8, 12, 16])
      (label: 'In $weeks Wochen', value: today.add(Duration(days: weeks * 7))),
  ];

  /// 320 pt breit, Seitenrand und Panel-Innenabstand je 16 pt wie im Sheet.
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    required double textScale,
    double width = 320,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      displayHarness(
        textScale: textScale,
        padding: const EdgeInsets.all(32),
        child: SingleChildScrollView(child: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Die Beschriftung [text] steht in voller Größe: kein verkleinerter
  /// Textmaßstab, keine Skalierung durch ein `FittedBox`, nichts gekürzt.
  void expectFullSize(WidgetTester tester, String text, double textScale) {
    final finder = find.text(text);
    expect(finder, findsOneWidget, reason: text);
    final paragraph = tester.renderObject<RenderParagraph>(finder);
    expect(
      paragraph.textScaler.scale(14),
      moreOrLessEquals(14 * textScale, epsilon: 0.01),
      reason: '$text: Textmaßstab',
    );
    // Ein `FittedBox` verkleinert beim Zeichnen: Auf dem Bildschirm wäre
    // der Absatz dann schmaler als sein Layout.
    expect(
      tester.getRect(finder).width,
      moreOrLessEquals(paragraph.size.width, epsilon: 0.01),
      reason: '$text: skaliert',
    );
    expect(paragraph.didExceedMaxLines, isFalse, reason: '$text: gekürzt');
  }

  /// Kein Wort ist zerbrochen: Jede Zeile endet an einer Wortgrenze, also
  /// gibt es höchstens so viele Zeilen wie Wörter, und jedes Wort passt in
  /// die Breite des Absatzes.
  void expectWholeWords(WidgetTester tester, String text) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
    final words = text.split(' ');
    final layout = TextPainter(
      text: paragraph.text,
      textDirection: TextDirection.ltr,
      textScaler: paragraph.textScaler,
    )..layout(maxWidth: paragraph.constraints.maxWidth);
    final lines = layout.computeLineMetrics();
    layout.dispose();
    expect(lines.length, lessThanOrEqualTo(words.length), reason: text);
    final style = paragraph.text.style!;
    for (final word in words) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: TextDirection.ltr,
        textScaler: paragraph.textScaler,
      )..layout();
      expect(
        painter.width,
        lessThanOrEqualTo(paragraph.size.width + 0.5),
        reason: '„$word“ in „$text“ zerbricht',
      );
      painter.dispose();
    }
  }

  group('Schnellwahl im Datums-Kalender', () {
    Widget shortcuts(List<GainerDateShortcut> list, DateTime? selected) =>
        GainerDateShortcuts(
          shortcuts: list,
          selected: selected,
          onSelected: (_) {},
        );

    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('Textgröße $scale auf 320 pt: volle Größe, Zeilen statt '
          'Schrumpfen', (tester) async {
        final list = weeks();
        await pump(tester, shortcuts(list, list[1].value), textScale: scale);
        expect(tester.takeException(), isNull);
        for (final shortcut in list) {
          expectFullSize(tester, shortcut.label, scale);
          expectWholeWords(tester, shortcut.label);
          final chip = tester.getRect(
            find.byKey(ValueKey('gainer-date-shortcut-${shortcut.label}')),
          );
          expect(chip.left, greaterThanOrEqualTo(32 - 0.5));
          expect(chip.right, lessThanOrEqualTo(320 - 32 + 0.5));
        }
      });
    }

    for (final scale in [1.0, 2.0]) {
      testWidgets('Textgröße $scale: dieselbe Schrift und Höhe wie '
          '„Heute“/„Gestern“', (tester) async {
        final list = weeks();
        await pump(
          tester,
          Column(
            children: [
              shortcuts(list, null),
              shortcuts(gainerDefaultShortcuts(today: today), null),
            ],
          ),
          textScale: scale,
        );
        final week = tester.renderObject<RenderParagraph>(
          find.text('In 8 Wochen'),
        );
        final day = tester.renderObject<RenderParagraph>(find.text('Heute'));
        expect(week.text.style!.fontSize, day.text.style!.fontSize);
        expect(week.text.style!.fontWeight, day.text.style!.fontWeight);
        expect(
          week.textScaler.scale(16),
          moreOrLessEquals(day.textScaler.scale(16)),
        );
        Size chip(String label) =>
            tester.getSize(find.byKey(ValueKey('gainer-date-shortcut-$label')));
        expect(chip('In 8 Wochen').height, chip('Heute').height);
      });
    }

    testWidgets('Textgröße 2,0: die Chips brechen in mehrere Zeilen um', (
      tester,
    ) async {
      final list = weeks();
      await pump(tester, shortcuts(list, null), textScale: 2);
      final tops = {
        for (final shortcut in list)
          tester
              .getRect(
                find.byKey(ValueKey('gainer-date-shortcut-${shortcut.label}')),
              )
              .top
              .round(),
      };
      expect(tops.length, greaterThan(1));
    });
  });

  group('Segmente', () {
    const options = {'build': 'Aufbau', 'hold': 'Halten', 'lose': 'Abnehmen'};

    /// Inhaltsbreite auf 320 pt (Rand 32 je Seite), Spur-Innenabstand 2,
    /// Segment-Innenabstand 4 je Seite.
    const control = 320.0 - 64;
    const inner = (control - 4) / 3 - 8;

    /// Textgröße, ab der „Abnehmen“ in 600 nicht mehr in sein Segment passt.
    double stackFrom() {
      final painter = TextPainter(
        text: TextSpan(
          text: 'Abnehmen',
          style: GainerTypography.label.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return inner / width;
    }

    String? picked;
    Widget segments() => StatefulBuilder(
      builder: (context, setState) => GainerSegmentedControl<String>(
        options: options,
        value: picked ?? 'build',
        onChanged: (value) => setState(() => picked = value),
      ),
    );

    setUp(() => picked = null);

    Map<String, Rect> rects(WidgetTester tester) => {
      for (final label in options.values)
        label: tester.getRect(find.text(label)),
    };

    for (final scale in [1.3, 2.0]) {
      testWidgets('Textgröße $scale auf 320 pt: Beschriftungen wachsen ohne '
          'Wortbruch', (tester) async {
        await pump(tester, segments(), textScale: scale);
        expect(tester.takeException(), isNull);
        for (final label in options.values) {
          expectFullSize(tester, label, scale);
          expectWholeWords(tester, label);
        }
      });
    }

    testWidgets('Standardgröße auf 320 pt: nebeneinander wie bei iOS, eine '
        'zu lange Beschriftung verkleinert sich leicht', (tester) async {
      await pump(tester, segments(), textScale: 1);
      expect(tester.takeException(), isNull);
      final all = rects(tester);
      expect(
        all.values.map((rect) => rect.center.dy.round()).toSet(),
        hasLength(1),
      );
      expect(
        tester.getSize(find.byType(GainerSegmentedControl<String>)).height,
        44,
      );
      for (final label in options.values) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: label);
        // Höchstens leicht kleiner, nie unleserlich.
        expect(
          tester.getRect(find.text(label)).width / paragraph.size.width,
          greaterThan(0.9),
          reason: label,
        );
      }
    });

    testWidgets('knapp unter der Stapelschwelle: eine Zeile, gleiche Höhe', (
      tester,
    ) async {
      final threshold = stackFrom();
      expect(threshold, greaterThan(1.05), reason: 'Schwelle $threshold');
      await pump(tester, segments(), textScale: threshold - 0.02);
      final all = rects(tester);
      expect(
        all.values.map((rect) => rect.center.dy.round()).toSet(),
        hasLength(1),
      );
      for (final label in options.values) {
        expectFullSize(tester, label, threshold - 0.02);
      }
    });

    testWidgets('ab der Stapelschwelle untereinander, Tipp trifft das '
        'Segment', (tester) async {
      final threshold = stackFrom();
      await pump(tester, segments(), textScale: threshold + 0.02);
      final all = rects(tester);
      expect(all['Halten']!.top, greaterThan(all['Aufbau']!.bottom));
      expect(all['Abnehmen']!.top, greaterThan(all['Halten']!.bottom));
      await tester.tap(find.text('Abnehmen'));
      await tester.pumpAndSettle();
      expect(picked, 'lose');
      // VoiceOver: weiter je Segment eine Taste in exklusiver Gruppe.
      expect(
        tester.getSemantics(find.bySemanticsLabel('Abnehmen')),
        isSemantics(
          label: 'Abnehmen',
          isButton: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.text('Halten'));
      await tester.pumpAndSettle();
      expect(picked, 'hold');
      for (final label in options.values) {
        expectFullSize(tester, label, threshold + 0.02);
      }
    });

    testWidgets('untereinander hat jedes Segment 44 pt Trefferfläche', (
      tester,
    ) async {
      final threshold = stackFrom();
      await pump(tester, segments(), textScale: threshold + 0.02);
      for (final (label, value) in [
        ('Aufbau', 'build'),
        ('Halten', 'hold'),
        ('Abnehmen', 'lose'),
      ]) {
        final target = find
            .ancestor(
              of: find.text(label),
              matching: find.byType(GestureDetector),
            )
            .first;
        final rect = tester.getRect(target);
        expect(
          rect.height,
          greaterThanOrEqualTo(GainerSizes.minHit),
          reason: label,
        );
        // Auch ein Tipp knapp unter der Oberkante trifft das Segment.
        picked = null;
        await tester.tapAt(Offset(rect.center.dx, rect.top + 1));
        await tester.pumpAndSettle();
        expect(picked ?? 'build', value, reason: label);
      }
    });

    testWidgets('nebeneinander trifft ein Tipp weiter das Segment', (
      tester,
    ) async {
      await pump(tester, segments(), textScale: 1);
      await tester.tap(find.text('Abnehmen'));
      await tester.pumpAndSettle();
      expect(picked, 'lose');
      // Höhe wie bisher: Spur 40 pt in 44 pt Trefferfläche.
      expect(
        tester.getSize(find.byType(GainerSegmentedControl<String>)).height,
        44,
      );
    });
  });
}
