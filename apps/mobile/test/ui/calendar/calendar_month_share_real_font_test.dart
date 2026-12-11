import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_month_grid.dart';

import '../core/components/display_harness.dart';
import '../core/real_fonts.dart';

final _title = find.byKey(const ValueKey('calendar-month-title'));

/// Kopf eines vergangenen Monats mit „Heute“, wahlweise mit Teilen-Taste.
Future<void> _pumpPastMonth(
  WidgetTester tester, {
  required double width,
  required double textScale,
  required bool share,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    displayHarness(
      textScale: textScale,
      child: CalendarMonthGrid(
        month: LocalDay(2026, 9, 1),
        today: LocalDay(2026, 10, 22),
        selected: LocalDay(2026, 10, 22),
        markersOf: (_) => const [],
        onSelect: (_) {},
        onChangeMonth: (_) {},
        onToday: () {},
        onShare: share ? () {} : null,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Breite, die der Titel in der Kopfzeile bekommt.
double _titleRoom(WidgetTester tester) => tester
    .renderObject<RenderParagraph>(
      find.descendant(of: _title, matching: find.byType(RichText)),
    )
    .constraints
    .maxWidth;

/// Breite des längsten Worts im Titel; passt es, bricht kein Wort um.
double _longestWord(WidgetTester tester, double textScale) {
  final text = tester.widget<Text>(_title);
  var longest = 0.0;
  for (final word in text.data!.split(' ')) {
    final painter = TextPainter(
      text: TextSpan(text: word, style: text.style),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.linear(textScale),
    )..layout();
    if (painter.width > longest) longest = painter.width;
    painter.dispose();
  }
  return longest;
}

void main() {
  setUpAll(loadGainerFonts);

  // Der Kopf stellt „Heute“ ab `> 1.3` in eigene Zeile: 1,3 knapp darunter
  // und 1,5 darüber auf der engsten Breite, dazu 2,0.
  for (final (width, scale) in [(320.0, 1.3), (320.0, 1.5), (375.0, 2.0)]) {
    testWidgets('Teilen nimmt dem Monatstitel keinen Platz '
        '(${width.toInt()} pt, Textgröße $scale)', (tester) async {
      await _pumpPastMonth(
        tester,
        width: width,
        textScale: scale,
        share: false,
      );
      final without = _titleRoom(tester);

      await _pumpPastMonth(tester, width: width, textScale: scale, share: true);

      expect(find.byKey(const ValueKey('calendar-month-share')), findsOne);
      expect(find.byKey(const ValueKey('calendar-today')), findsOne);
      expect(_titleRoom(tester), greaterThanOrEqualTo(without));
      expect(
        _titleRoom(tester),
        greaterThanOrEqualTo(_longestWord(tester, scale)),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('mit Teilen steht „Heute“ unter dem Titel, Teilen bei normaler '
      'Schrift neben den Pfeilen', (tester) async {
    await _pumpPastMonth(tester, width: 393, textScale: 1, share: true);

    final title = tester.getRect(_title);
    final share = tester.getRect(
      find.byKey(const ValueKey('calendar-month-share')),
    );
    final today = tester.getRect(find.byKey(const ValueKey('calendar-today')));
    expect(share.center.dy, closeTo(title.center.dy, 12));
    expect(today.top, greaterThan(title.bottom));
    expect(find.byType(GainerToolbarButton), findsNWidgets(3));
  });

  testWidgets('bei großer Schrift stehen „Heute“ und Teilen unter dem Titel', (
    tester,
  ) async {
    await _pumpPastMonth(tester, width: 393, textScale: 2, share: true);

    final title = tester.getRect(_title);
    final share = tester.getRect(
      find.byKey(const ValueKey('calendar-month-share')),
    );
    final today = tester.getRect(find.byKey(const ValueKey('calendar-today')));
    expect(today.top, greaterThan(title.bottom));
    expect(share.top, greaterThan(title.bottom));
    expect(share.left, greaterThan(today.right));
  });
}
