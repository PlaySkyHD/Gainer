import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/sharing/share_link_sheet.dart';

import 'share_link_test_support.dart';

Finder _create() => find.byKey(const ValueKey('share-link-create'));

bool _switchValue(WidgetTester tester, String key) => tester
    .widget<GainerSwitch>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(GainerSwitch),
      ),
    )
    .value;

void main() {
  testWidgets('Woche: Zeitraum, Eiweißquellen an, Körpergewicht aus, keine '
      'Notizen', (tester) async {
    final bed = ShareLinkTestBed();
    await openShareSheet(tester, bed, kind: ShareLinkKind.week);

    expect(find.text('Woche · 30. Nov.–6. Dez.'), findsOneWidget);
    expect(
      find.text('Training, Kalorien, Makros, Muskelübersicht, Einheiten'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('share-link-notes')), findsNothing);
    expect(find.text('Notizen'), findsNothing);
    expect(find.text('Eiweißquellen'), findsOneWidget);
    expect(_switchValue(tester, 'share-link-meals'), isTrue);
    expect(_switchValue(tester, 'share-link-body-weight'), isFalse);
    // Das Sheet der Woche nennt keine Energie, also auch keinen Hinweis (#930).
    expect(find.text(ShareLinkTexts.estimatedEnergyHidden), findsNothing);
    // Eiweißquellen steht vor Körpergewicht, wie im Entwurf.
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('share-link-meals'))).dy,
      lessThan(
        tester
            .getTopLeft(find.byKey(const ValueKey('share-link-body-weight')))
            .dy,
      ),
    );

    await tapCreate(tester);

    final draft = bed.repository.drafts.single;
    expect(draft.target.kind, ShareLinkKind.week);
    expect(draft.target.localDate, '2026-11-30');
    expect(draft.target.workoutId, isNull);
    expect(draft.contents.meals, isTrue);
    expect(draft.contents.notes, isFalse);
    expect(find.text('Seite ansehen'), findsOneWidget);
  });

  testWidgets('Monat: Monatsname, erster Tag als Ziel', (tester) async {
    final bed = ShareLinkTestBed();
    await openShareSheet(tester, bed, kind: ShareLinkKind.month);

    expect(find.text('Monat · November 2026'), findsOneWidget);
    expect(
      find.text('Kalender, Volumen, Grundübungen, Ernährung'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('share-link-notes')), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('share-link-meals')),
        matching: find.byType(CupertinoSwitch),
      ),
    );
    await tester.pumpAndSettle();
    await tapCreate(tester);

    final draft = bed.repository.drafts.single;
    expect(draft.target.kind, ShareLinkKind.month);
    expect(draft.target.localDate, '2026-11-01');
    expect(draft.contents.meals, isFalse);
  });

  testWidgets('VoiceOver liest „Eiweißquellen“ mit Zustand', (tester) async {
    final semantics = tester.ensureSemantics();
    final bed = ShareLinkTestBed();
    await openShareSheet(tester, bed, kind: ShareLinkKind.week);

    expect(
      tester.getSemantics(
        find.descendant(
          of: find.byKey(const ValueKey('share-link-meals')),
          matching: find.byType(CupertinoSwitch),
        ),
      ),
      isSemantics(
        label: 'Eiweißquellen',
        hasToggledState: true,
        isToggled: true,
      ),
    );
    semantics.dispose();
  });

  group('Fehler', () {
    testWidgets('leerer Zeitraum (404): Grund statt neuem Versuch', (
      tester,
    ) async {
      final bed = ShareLinkTestBed();
      bed.repository.createFailure = ShareLinkFailure.emptyPeriod;
      await openShareSheet(tester, bed, kind: ShareLinkKind.month);
      await tapCreate(tester);

      expect(
        find.text('In diesem Zeitraum gibt es nichts zu teilen.'),
        findsOneWidget,
      );
      expect(tester.widget<GainerPillButton>(_create()).onPressed, isNull);
    });

    testWidgets('leerer Zeitraum mit ungesendeten Änderungen: neuer Versuch', (
      tester,
    ) async {
      final bed = ShareLinkTestBed(pending: 1);
      bed.repository.createFailure = ShareLinkFailure.emptyPeriod;
      await openShareSheet(tester, bed, kind: ShareLinkKind.week);
      await tapCreate(tester);

      expect(find.text(ShareLinkTexts.periodMissing), findsOneWidget);
      expect(find.text(ShareLinkTexts.periodEmpty), findsNothing);
      expect(tester.widget<GainerPillButton>(_create()).onPressed, isNotNull);
    });

    testWidgets('zu groß: Eiweißquellen ausblenden', (tester) async {
      final bed = ShareLinkTestBed();
      bed.repository.createFailure = ShareLinkFailure.tooLarge;
      await openShareSheet(tester, bed, kind: ShareLinkKind.week);
      await tapCreate(tester);

      expect(find.text(ShareLinkTexts.periodTooLarge), findsOneWidget);
    });
  });

  test('Inhalte nennen Eiweißquellen und bei Woche und Monat nie Notizen', () {
    const contents = ShareLinkContents(notes: true, bodyWeight: true);

    expect(
      contents.describe(ShareLinkKind.week),
      'Training, Kalorien, Makros, Muskelübersicht, Einheiten, '
      'Körpergewicht, Eiweißquellen',
    );
    expect(
      const ShareLinkContents(meals: false).describe(ShareLinkKind.month),
      'Kalender, Volumen, Grundübungen, Ernährung',
    );
    expect(
      contents.describe(ShareLinkKind.day),
      endsWith(
        'Energie, Kalorien, Makros, Wasser, Koffein, Schritte, '
        'Notizen, Körpergewicht, Mahlzeiten, Puls',
      ),
    );
    expect(
      const ShareLinkContents(
        meals: false,
        heartRate: false,
      ).describe(ShareLinkKind.workout),
      'Sätze, Gewichte, Muskelübersicht, Vergleich, Energie',
    );
    expect(
      const ShareLinkContents().describe(ShareLinkKind.month),
      isNot(contains('Puls')),
      reason: 'Woche und Monat zeigen keinen Puls',
    );
    expect(ShareLinkKind.fromWire('week'), ShareLinkKind.week);
    expect(ShareLinkKind.fromWire('month'), ShareLinkKind.month);
  });
}
