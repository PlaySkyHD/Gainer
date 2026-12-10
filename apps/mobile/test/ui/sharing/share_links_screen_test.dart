import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/german_date_time.dart';
import 'package:gainer_mobile/ui/features/sharing/share_links_screen.dart';

import 'share_link_test_support.dart';

const _pushId = '20000000-0000-4000-8000-000000000011';
const _dayId = '20000000-0000-4000-8000-000000000012';

List<ShareLinkSummary> twoLinks() => [
  shareSummary(
    id: _pushId,
    title: 'Push A',
    contents: const ShareLinkContents(notes: true, meals: false),

    createdAt: DateTime.utc(2026, 12, 8, 12),
    expiresAt: DateTime.utc(2027, 1, 9, 12),
    displayName: 'Testname',
  ),
  shareSummary(
    id: _dayId,
    title: 'Tag · Mo., 7. Dez.',
    target: const ShareLinkTarget.day('2026-12-07'),
    contents: const ShareLinkContents(heartRate: false),
    createdAt: DateTime.utc(2026, 12, 7, 12),
  ),
];

Finder _row(String id) => find.byKey(ValueKey('share-link-row-$id'));

/// „Beenden“ im Bestätigungsdialog, nicht der Text hinter der Zeile.
Finder _confirmEnd() => find.descendant(
  of: find.byType(GainerStackedDialog<bool>),
  matching: find.text('Beenden'),
);

void main() {
  testWidgets('Liste: Titel, Art und Gültigkeit, neueste zuerst', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    bed.repository.links = twoLinks();
    await openShareLinks(tester, bed);

    expect(find.text('Geteilte Links'), findsWidgets);
    expect(find.text('Push A'), findsOneWidget);
    expect(find.text('Krafttraining · bis 9. Jan. 2027'), findsOneWidget);
    expect(find.text('Tag · Mo., 7. Dez.'), findsOneWidget);
    expect(find.text('Tag · bis beendet'), findsOneWidget);
    expect(
      tester.getTopLeft(_row(_pushId)).dy,
      lessThan(tester.getTopLeft(_row(_dayId)).dy),
    );
  });

  testWidgets('leer: Hinweis auf „Weitere Aktionen“', (tester) async {
    final bed = ShareLinkTestBed();
    await openShareLinks(tester, bed);

    expect(find.text('Noch keine geteilten Links.'), findsOneWidget);
    expect(
      find.text('Teile ein Training oder einen Tag über ‚Weitere Aktionen‘.'),
      findsOneWidget,
    );
  });

  testWidgets('offline: Hinweis und „Erneut versuchen“ lädt neu', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    bed.repository
      ..links = twoLinks()
      ..listFailure = ShareLinkFailure.offline;
    await openShareLinks(tester, bed);

    expect(
      find.text('Geteilte Links sind ohne Verbindung nicht verfügbar.'),
      findsOneWidget,
    );
    expect(find.text('Push A'), findsNothing);

    bed.repository.listFailure = null;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();
    expect(bed.repository.listCalls, 2);
    expect(find.text('Push A'), findsOneWidget);
  });

  testWidgets('ohne Verbindung des Kontos ist „Erneut versuchen“ aus', (
    tester,
  ) async {
    final bed = ShareLinkTestBed(online: false);
    bed.repository.listFailure = ShareLinkFailure.offline;
    await openShareLinks(tester, bed);

    expect(
      find.text('Geteilte Links sind ohne Verbindung nicht verfügbar.'),
      findsOneWidget,
    );
    final retry = tester.widget<GainerListRow>(
      find.byKey(const ValueKey('share-links-retry')),
    );
    expect(retry.enabled, isFalse);
  });

  testWidgets('Wischen nach links fragt nach und beendet den Link', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    bed.repository.links = twoLinks();
    await openShareLinks(tester, bed);

    await tester.drag(find.text('Push A'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Link beenden?'), findsOneWidget);
    expect(
      find.text(
        'Wer den Link öffnet, sieht danach nur ‚Link nicht mehr gültig‘.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(bed.repository.revoked, isEmpty);
    expect(find.text('Push A'), findsOneWidget);

    await tester.drag(find.text('Push A'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(_confirmEnd());
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(bed.repository.revoked, [_pushId]);
    expect(find.text('Push A'), findsNothing);
    expect(find.text('Link beendet'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Tag · Mo., 7. Dez.'), findsOneWidget);
  });

  testWidgets('VoiceOver erreicht „Beenden“ als Aktion der Zeile', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final bed = ShareLinkTestBed();
    bed.repository.links = twoLinks();
    await openShareLinks(tester, bed);

    const action = CustomSemanticsAction(label: 'Beenden');
    final node = tester.getSemantics(find.text('Push A'));
    expect(node, isSemantics(customActions: [action]));
    node.owner!.performAction(
      node.id,
      SemanticsAction.customAction,
      CustomSemanticsAction.getIdentifier(action),
    );
    await tester.pumpAndSettle();
    await tester.tap(_confirmEnd());
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(bed.repository.revoked, [_pushId]);
    expect(find.text('Push A'), findsNothing);
    semantics.dispose();
  });

  testWidgets('Detail-Sheet zeigt Inhalte, Erstellt, Gültig bis und beendet', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    bed.repository.links = twoLinks();
    await openShareLinks(tester, bed);

    await tester.tap(find.text('Push A'));
    await tester.pumpAndSettle();
    expect(find.byType(ShareLinkDetailSheet), findsOneWidget);
    expect(
      find.text(
        'Sätze, Gewichte, Muskelübersicht, Vergleich, Energie, Notizen, Puls',
      ),
      findsOneWidget,
    );
    expect(find.text('Testname'), findsOneWidget);
    expect(find.text('Erstellt'), findsOneWidget);
    expect(
      find.text(
        formatGermanDateTime(DateTime.utc(2026, 12, 8, 12), today: shareNow),
      ),
      findsOneWidget,
    );
    expect(find.text('Gültig bis'), findsOneWidget);
    expect(find.text('9. Jan. 2027'), findsOneWidget);

    await tester.tap(find.text('Link beenden'));
    await tester.pumpAndSettle();
    expect(find.text('Link beenden?'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(find.byType(ShareLinkDetailSheet), findsOneWidget);
    expect(bed.repository.revoked, isEmpty);

    await tester.tap(find.text('Link beenden'));
    await tester.pumpAndSettle();
    await tester.tap(_confirmEnd());
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(ShareLinkDetailSheet), findsNothing);
    expect(bed.repository.revoked, [_pushId]);
    expect(find.text('Push A'), findsNothing);
  });

  testWidgets('Detail-Sheet eines Tags ohne Ablauf', (tester) async {
    final bed = ShareLinkTestBed();
    bed.repository.links = twoLinks();
    await openShareLinks(tester, bed);

    await tester.tap(find.text('Tag · Mo., 7. Dez.').first);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Sätze, Gewichte, Muskelübersicht, Vergleich, Energie, Kalorien, '
        'Makros, Wasser, Koffein, Schritte, Mahlzeiten',
      ),
      findsOneWidget,
    );
    expect(find.text('du ihn beendest'), findsOneWidget);
  });

  testWidgets('scheitert das Beenden, kommt der Link zurück', (tester) async {
    final bed = ShareLinkTestBed();
    bed.repository
      ..links = twoLinks()
      ..revokeFailure = ShareLinkFailure.offline;
    await openShareLinks(tester, bed);

    await tester.drag(find.text('Push A'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(_confirmEnd());
    await tester.pumpAndSettle();

    expect(find.text(ShareLinksTexts.endOffline), findsOneWidget);
    expect(find.text('Push A'), findsOneWidget);
  });

  group('große Schrift', () {
    for (final scale in [1.3, 1.5, 2.0]) {
      testWidgets('$scale: Liste und Detail ohne Überlauf', (tester) async {
        final bed = ShareLinkTestBed();
        bed.repository.links = twoLinks();
        await openShareLinks(tester, bed, textScale: scale);
        expect(tester.takeException(), isNull);
        expect(find.text('Krafttraining · bis 9. Jan. 2027'), findsOneWidget);

        await tester.tap(find.text('Push A'));
        await tester.pumpAndSettle();
        expect(find.text('Link beenden'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
