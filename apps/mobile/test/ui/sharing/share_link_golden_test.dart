import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/sharing/share_links_screen.dart';

import 'share_link_test_support.dart';

/// Teilen-Sheet (Standard, Woche, Monat, erstellt, Fehler) und Verwaltung
/// (Liste, leer) mit festem Zeitpunkt mittags. Hoch genug, damit das ganze
/// Sheet passt.
void main() {
  const height = 1200.0;

  Future<void> expectSheet(WidgetTester tester, String name) async {
    await expectLater(
      find.byType(GainerSheetFrame),
      matchesGoldenFile('goldens/share_link_sheet_$name.png'),
    );
    expect(tester.takeException(), isNull);
  }

  testWidgets('Teilen-Sheet Standard (Tag)', (tester) async {
    final bed = ShareLinkTestBed();
    await openShareSheet(tester, bed, day: true, height: height);
    await expectSheet(tester, 'default');
  }, tags: ['golden']);

  testWidgets('Teilen-Sheet Training mit Puls', (tester) async {
    final bed = ShareLinkTestBed(heartRate: true);
    await openShareSheet(tester, bed, height: height);
    await expectSheet(tester, 'heart_rate');
  }, tags: ['golden']);

  testWidgets('Teilen-Sheet Woche', (tester) async {
    final bed = ShareLinkTestBed();
    await openShareSheet(tester, bed, kind: ShareLinkKind.week, height: height);
    await expectSheet(tester, 'week');
  }, tags: ['golden']);

  testWidgets('Teilen-Sheet Monat', (tester) async {
    final bed = ShareLinkTestBed();
    await openShareSheet(
      tester,
      bed,
      kind: ShareLinkKind.month,
      height: height,
    );
    await expectSheet(tester, 'month');
  }, tags: ['golden']);

  testWidgets('Teilen-Sheet erstellt', (tester) async {
    final bed = ShareLinkTestBed();
    await openShareSheet(tester, bed, height: height);
    await tapCreate(tester);
    await expectSheet(tester, 'created');
  }, tags: ['golden']);

  testWidgets('Teilen-Sheet Fehler (409)', (tester) async {
    final bed = ShareLinkTestBed(pending: 1);
    bed.repository.createFailure = ShareLinkFailure.limitReached;
    await openShareSheet(tester, bed, height: height);
    await tapCreate(tester);
    await expectSheet(tester, 'error');
  }, tags: ['golden']);

  testWidgets('Geteilte Links: Liste', (tester) async {
    final bed = ShareLinkTestBed();
    bed.repository.links = [
      shareSummary(
        id: '20000000-0000-4000-8000-000000000021',
        title: 'Push A',
        createdAt: DateTime.utc(2026, 12, 8, 12),
        expiresAt: DateTime.utc(2027, 1, 9, 12),
      ),
      shareSummary(
        id: '20000000-0000-4000-8000-000000000022',
        title: 'Tag · Mo., 7. Dez.',
        target: const ShareLinkTarget.day('2026-12-07'),
        createdAt: DateTime.utc(2026, 12, 7, 12),
      ),
    ];
    await openShareLinks(tester, bed);
    await expectLater(
      find.byType(ShareLinksScreen),
      matchesGoldenFile('goldens/share_links_list.png'),
    );
    expect(tester.takeException(), isNull);
  }, tags: ['golden']);

  testWidgets('Geteilte Links: leer', (tester) async {
    final bed = ShareLinkTestBed();
    await openShareLinks(tester, bed);
    await expectLater(
      find.byType(ShareLinksScreen),
      matchesGoldenFile('goldens/share_links_empty.png'),
    );
    expect(tester.takeException(), isNull);
  }, tags: ['golden']);
}
