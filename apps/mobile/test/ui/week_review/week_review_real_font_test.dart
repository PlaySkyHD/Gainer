import 'package:flutter_test/flutter_test.dart';

import '../core/real_fonts.dart';
import 'week_review_test_support.dart';

/// Tests mit Geist statt der Testschrift: Die Lage der Streifenbeschriftung
/// hängt von der gemessenen Textbreite ab. [loadGainerFonts] gilt für die
/// ganze Datei; Tests mit der Testschrift stehen in
/// week_review_visual_widget_test.dart.
void main() {
  setUpAll(loadGainerFonts);

  testWidgets('390-pt-Telefon mit Geist: Beschriftung links, Spalten 44 pt', (
    tester,
  ) async {
    // Sheet-Inhalt bei 390 pt Bildschirm: 2 × 8 pt Sheet-Rand.
    await pumpWeekReviewSheet(tester, width: 390 - 16);

    final row = stepsRowGeometry(tester);
    expect(row.cell.center.dy, closeTo(row.label.center.dy, 2));
    expect(row.label.left, lessThan(row.cell.left));
    expect(tester.getSize(weekReviewDay(0)).width, greaterThanOrEqualTo(44));
    expect(tester.takeException(), isNull);
  });
}
