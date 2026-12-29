import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';

import '../../domain/insights/year_review_test_support.dart';
import '../core/real_fonts.dart';
import 'year_review_ui_test_support.dart';

/// Überschrift in Gainers Schrift: Ob ein Wort in die Zeile passt, entscheidet
/// die gemessene Breite, deshalb eine eigene Datei mit echter Schrift.
void main() {
  setUpAll(loadGainerFonts);

  /// Öffnet auf 320 pt die Karte „Eine Übung“ zu [exercise].
  Future<Finder> pumpHeadline(WidgetTester tester, String exercise) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(
        FakeYearReviewSource(
          YearReviewInput(
            year: 2026,
            workouts: [
              for (var i = 0; i < 5; i++)
                workout(
                  noon(i * 7),
                  minutes: 10,
                  blocks: [
                    block(exercise, [reps(8 + i, kg: 20)]),
                  ],
                ),
            ],
            cardioSessions: const [],
            checkIns: const [],
            catalog: const [],
            schedule: null,
            includeWarmups: false,
          ),
        ),
      ),
      size: const Size(320, 568),
    );
    await goToCard(tester, 1);
    final headline = find.textContaining('$exercise mit 20 kg');
    expect(headline, findsOneWidget);
    expect(tester.takeException(), isNull);
    return headline;
  }

  double fontSizeOf(WidgetTester tester, Finder headline) =>
      tester.widget<Text>(headline).textScaler!.scale(38);

  testWidgets('passt jedes Wort, bleibt sie bei 38 pt', (tester) async {
    final headline = await pumpHeadline(tester, 'Bankdrücken');
    expect(fontSizeOf(tester, headline), 38);
  });

  testWidgets('ein zu breites Wort macht sie kleiner statt es zu trennen', (
    tester,
  ) async {
    const word = 'Schulterblattmobilisation';
    final headline = await pumpHeadline(tester, word);
    expect(fontSizeOf(tester, headline), lessThan(38));

    // Alle Zeichen des Wortes stehen in einer Zeile innerhalb der Karte.
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: headline, matching: find.byType(RichText)),
    );
    final boxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: word.length),
    );
    expect({for (final box in boxes) box.top}, hasLength(1));
    expect(boxes.last.right, lessThanOrEqualTo(paragraph.size.width));
  });
}
