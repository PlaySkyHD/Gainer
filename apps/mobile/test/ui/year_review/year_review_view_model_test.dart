import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_source.dart';
import 'package:gainer_mobile/domain/models/training/set_outliers.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_view_model.dart';

import 'year_review_ui_test_support.dart';

List<String> _openIds(YearReviewViewModel model) => [
  for (final outlier in model.openSets) confirmationOf(outlier.set).setId,
];

void main() {
  late FakeYearReviewSource source;
  late YearReviewViewModel model;
  late SetOutlier a;
  late SetOutlier b;

  setUp(() async {
    source = FakeYearReviewSource(fullYearInput(oddRepetitions: [101, 95]));
    model = YearReviewViewModel(source: source, year: 2026);
    addTearDown(model.dispose);
    await model.load();
    a = model.openSets.firstWhere(
      (outlier) => confirmationOf(outlier.set).setId == 'odd-0',
    );
    b = model.openSets.firstWhere(
      (outlier) => confirmationOf(outlier.set).setId == 'odd-1',
    );
  });

  /// Bestätigt B; [change] trifft währenddessen ein, danach scheitert B.
  Future<bool> failConfirmingB(Future<void> Function() change) async {
    final gate = Completer<void>();
    source.writeGate = gate.future;
    final result = model.confirm(b);
    source.writeGate = null;
    await change();
    source.failWrites = true;
    gate.complete();
    final saved = await result;
    await pumpEventQueue();
    return saved;
  }

  test(
    'zeigt ein fremdes „Stimmt so“, wenn die eigene Änderung scheitert',
    () async {
      final saved = await failConfirmingB(
        () => source.confirm(2026, confirmationOf(a.set)),
      );

      expect(saved, isFalse);
      expect(_openIds(model), ['odd-1']);
    },
  );

  test(
    'zeigt ein fremdes „Rückgängig“, wenn die eigene Änderung scheitert',
    () async {
      await model.confirm(a);
      expect(_openIds(model), ['odd-1']);

      final saved = await failConfirmingB(
        () => source.revoke(2026, confirmationOf(a.set)),
      );

      expect(saved, isFalse);
      expect(_openIds(model), ['odd-0', 'odd-1']);
    },
  );

  test(
    'ein älteres Ladeergebnis überschreibt eine Bestätigung nicht',
    () async {
      final gate = Completer<void>();
      source.readGate = gate.future;
      final loading = model.load();
      source.readGate = null;

      expect(await model.confirm(a), isTrue);
      gate.complete();
      await loading;
      await pumpEventQueue();

      expect(_openIds(model), ['odd-1']);
    },
  );

  test('lädt nach einem Fehler ohne überlappende Änderung nicht neu', () async {
    source.failWrites = true;
    expect(await model.confirm(a), isFalse);
    source.failWrites = false;
    expect(await model.confirm(a), isTrue);
    source.failWrites = true;
    expect(await model.confirm(b), isFalse);
    await pumpEventQueue();

    expect(source.reads, 1);
    expect(_openIds(model), ['odd-1']);
  });
}
