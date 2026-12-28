import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_entry_card.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_screen.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_share_card.dart';

import '../core/components/display_harness.dart';
import 'year_review_ui_test_support.dart';

const _names = [
  'tage',
  'schaetzung',
  'zeit',
  'reihenfolge',
  'muskeln',
  'gewicht',
  'uebung',
  'besondere_tage',
  'koerpergewicht',
  'abschluss',
];

void main() {
  Future<void> expectScreen(String name) => expectLater(
    find.byType(YearReviewScreen),
    matchesGoldenFile('goldens/year_review_$name.png'),
  );

  testWidgets('Karten', (tester) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput())),
    );
    for (final (index, name) in _names.indexed) {
      await expectScreen('karte_$name');
      if (name == 'schaetzung') {
        await tester.tap(find.byKey(const ValueKey('year-review-reveal')));
        await tester.pumpAndSettle();
        await expectScreen('karte_aufgeloest');
      }
      if (index < _names.length - 1) await goToCard(tester, 1);
    }
  }, tags: ['golden']);

  for (final brightness in Brightness.values) {
    testWidgets('Prüfseite ${brightness.name}', (tester) async {
      await pumpYearReview(
        tester,
        yearReviewFeature(
          FakeYearReviewSource(fullYearInput(oddRepetitions: [101])),
        ),
        brightness: brightness,
      );
      await expectScreen('pruefseite_${brightness.name}');
    }, tags: ['golden']);
  }

  testWidgets('Laden fehlgeschlagen', (tester) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(
        FakeYearReviewSource(smallYearInput())..failReads = true,
      ),
    );
    await expectScreen('fehler');
  }, tags: ['golden']);

  // Hell und dunkel gleich, bis auf die Seite darum.
  testWidgets('Karte in der Übersicht', (tester) async {
    tester.view.physicalSize = const Size(390, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      displayHarness(
        child: Align(
          alignment: Alignment.topCenter,
          child: YearReviewEntryCard(
            review: computeYearReview(fullYearInput()),
            onOpen: () {},
            onDismiss: () {},
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(YearReviewEntryCard),
      matchesGoldenFile('goldens/year_review_uebersicht.png'),
    );
  }, tags: ['golden']);

  testWidgets('Geteiltes Bild', (tester) async {
    tester.view.physicalSize = yearShareCardSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final closing =
        computeYearReview(fullYearInput()).cards.last as YearClosingCard;
    await tester.pumpWidget(
      displayHarness(
        padding: EdgeInsets.zero,
        textScale: 2,
        child: YearShareCard(year: 2026, card: closing),
      ),
    );
    await expectLater(
      find.byType(YearShareCard),
      matchesGoldenFile('goldens/year_review_bild.png'),
    );
  }, tags: ['golden']);
}
