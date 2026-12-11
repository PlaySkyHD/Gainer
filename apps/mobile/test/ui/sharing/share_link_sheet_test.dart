import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_status.dart';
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

String _displayName(WidgetTester tester) => tester
    .widget<CupertinoTextField>(
      find.byKey(const ValueKey('share-link-display-name')),
    )
    .controller!
    .text;

GainerPillButton _createButton(WidgetTester tester) =>
    tester.widget<GainerPillButton>(_create());

void main() {
  group('Standard', () {
    testWidgets('Training: Schalter aus, 30 Tage', (tester) async {
      final bed = ShareLinkTestBed();
      await openShareSheet(tester, bed);

      expect(_switchValue(tester, 'share-link-notes'), isFalse);
      expect(_switchValue(tester, 'share-link-body-weight'), isFalse);
      // Geschätzte Energie verrät das Körpergewicht und fehlt ohne es (#930).
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('share-link-body-weight')),
          matching: find.text(ShareLinkTexts.estimatedEnergyHidden),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('share-link-meals')), findsNothing);
      expect(find.byKey(const ValueKey('share-link-heart-rate')), findsNothing);
      expect(
        tester
            .widget<GainerSegmentedControl<ShareLinkExpiry>>(
              find.byKey(const ValueKey('share-link-expiry')),
            )
            .value,
        ShareLinkExpiry.thirtyDays,
      );
      expect(_createButton(tester).onPressed, isNotNull);
      expect(find.text(ShareLinkTexts.offline), findsNothing);
      // Das Sheet stößt beim Öffnen den Sync an.
      expect(bed.syncCalls, 1);
    });

    testWidgets('Tag: Mahlzeiten an, Notizen und Körpergewicht aus', (
      tester,
    ) async {
      final bed = ShareLinkTestBed();
      await openShareSheet(tester, bed, day: true);

      expect(_switchValue(tester, 'share-link-notes'), isFalse);
      expect(_switchValue(tester, 'share-link-body-weight'), isFalse);
      expect(_switchValue(tester, 'share-link-meals'), isTrue);
      expect(find.text(ShareLinkTexts.estimatedEnergyHidden), findsOneWidget);
    });

    testWidgets('VoiceOver liest jeden Schalter mit Beschriftung', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final bed = ShareLinkTestBed();
      await openShareSheet(tester, bed, day: true);

      for (final (key, label, on) in [
        ('share-link-notes', 'Notizen', false),
        // Der Hinweis zur geschätzten Energie gehört zum Schalter (#930).
        (
          'share-link-body-weight',
          'Körpergewicht\n${ShareLinkTexts.estimatedEnergyHidden}',
          false,
        ),
        ('share-link-meals', 'Mahlzeiten', true),
      ]) {
        expect(
          tester.getSemantics(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(CupertinoSwitch),
            ),
          ),
          isSemantics(label: label, hasToggledState: true, isToggled: on),
          reason: label,
        );
      }
      semantics.dispose();
    });
  });

  group('Puls', () {
    Finder heartRateRow() =>
        find.byKey(const ValueKey('share-link-heart-rate'));

    testWidgets('Training mit Pulsreihe: Schalter an', (tester) async {
      final bed = ShareLinkTestBed(heartRate: true);
      await openShareSheet(tester, bed);

      expect(bed.heartRateTargets.single.workoutId, shareWorkoutId);
      expect(heartRateRow(), findsOneWidget);
      expect(_switchValue(tester, 'share-link-heart-rate'), isTrue);
      await tapCreate(tester);

      final draft = bed.repository.drafts.single;
      expect(draft.contents.heartRate, isTrue);
    });

    testWidgets('ausgeschaltet sendet Puls aus', (tester) async {
      final bed = ShareLinkTestBed(heartRate: true);
      await openShareSheet(tester, bed);

      await tester.tap(
        find.descendant(
          of: heartRateRow(),
          matching: find.byType(GainerSwitch),
        ),
      );
      await tester.pumpAndSettle();
      expect(_switchValue(tester, 'share-link-heart-rate'), isFalse);
      await tapCreate(tester);

      expect(bed.repository.drafts.single.contents.heartRate, isFalse);
    });

    testWidgets('ohne Pulsreihe kein Schalter und Puls aus', (tester) async {
      final bed = ShareLinkTestBed(heartRate: false);
      await openShareSheet(tester, bed);

      expect(bed.heartRateTargets, hasLength(1));
      expect(heartRateRow(), findsNothing);
      await tapCreate(tester);

      expect(bed.repository.drafts.single.contents.heartRate, isFalse);
    });

    testWidgets('Tag mit Pulsreihe: Schalter an', (tester) async {
      final bed = ShareLinkTestBed(heartRate: true);
      await openShareSheet(tester, bed, day: true);

      expect(bed.heartRateTargets.single.localDate, isNotNull);
      expect(_switchValue(tester, 'share-link-heart-rate'), isTrue);
    });

    testWidgets('Woche und Monat fragen nicht nach Puls', (tester) async {
      final bed = ShareLinkTestBed(heartRate: true);
      await openShareSheet(tester, bed, kind: ShareLinkKind.week);

      expect(bed.heartRateTargets, isEmpty);
      expect(heartRateRow(), findsNothing);
    });
  });

  testWidgets('sendet die Wahl und zeigt den Link mit drei Tasten', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    final copied = captureClipboard(tester);
    await openShareSheet(tester, bed);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('share-link-notes')),
        matching: find.byType(GainerSwitch),
      ),
    );
    await tester.tap(find.text('7 Tage'));
    await tester.enterText(
      find.byKey(const ValueKey('share-link-display-name')),
      'Testname',
    );
    await tester.pumpAndSettle();
    await tapCreate(tester);

    final draft = bed.repository.drafts.single;
    expect(draft.target.kind, ShareLinkKind.workout);
    expect(draft.target.workoutId, shareWorkoutId);
    expect(draft.expiry, ShareLinkExpiry.sevenDays);
    expect(draft.contents.notes, isTrue);
    expect(draft.contents.bodyWeight, isFalse);
    expect(draft.normalizedDisplayName, 'Testname');

    await tester.tap(find.byKey(const ValueKey('share-link-share')));
    await tester.pumpAndSettle();
    expect(bed.share.urls, [Uri.parse('$shareOrigin$sharePath')]);

    await tester.tap(find.byKey(const ValueKey('share-link-open')));
    await tester.pumpAndSettle();
    expect(bed.externalUrls.urls, [Uri.parse('$shareOrigin$sharePath')]);

    await tester.tap(find.byKey(const ValueKey('share-link-copy')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(copied, ['$shareOrigin$sharePath']);
    expect(find.text('Kopiert'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('Anzeigename: 40 UTF-16-Einheiten wie der Server', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    await openShareSheet(tester, bed);
    final field = find.byKey(const ValueKey('share-link-display-name'));

    await tester.enterText(field, '💪' * 25);
    await tester.pump();
    expect(_displayName(tester), '💪' * 20);

    await tester.enterText(field, '');
    await tester.enterText(field, '${'a' * 39}💪');
    await tester.pump();
    expect(_displayName(tester), 'a' * 39, reason: 'kein halbes Emoji');

    await tester.enterText(field, '');
    await tester.enterText(field, 'x' * 41);
    await tester.pump();
    expect(_displayName(tester), 'x' * 40);
  });

  group('Utf16LengthLimitingFormatter', () {
    const formatter = Utf16LengthLimitingFormatter(40);

    TextEditingValue at(String text, int offset) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );

    test('Einfügen in der Mitte, das nicht passt: nichts geht verloren', () {
      final before = at('a' * 39, 5);
      final typed = at('${'a' * 5}💪${'a' * 34}', 7);

      final result = formatter.formatEditUpdate(before, typed);

      expect(result.text, 'a' * 39);
      expect(result.selection, const TextSelection.collapsed(offset: 5));
    });

    test('Einfügen in der Mitte, das passt: Cursor bleibt dahinter', () {
      final result = formatter.formatEditUpdate(
        at('a' * 38, 5),
        at('${'a' * 5}💪${'a' * 33}', 7),
      );

      expect(result.text, '${'a' * 5}💪${'a' * 33}');
      expect(result.selection, const TextSelection.collapsed(offset: 7));
    });

    test('langes Einfügen in der Mitte: nur der eingefügte Teil wird kurz', () {
      final result = formatter.formatEditUpdate(
        at('${'a' * 10}${'b' * 10}', 10),
        at('${'a' * 10}${'💪' * 15}${'b' * 10}', 40),
      );

      expect(result.text, '${'a' * 10}${'💪' * 10}${'b' * 10}');
      expect(result.selection, const TextSelection.collapsed(offset: 30));
    });

    test('laufende Komposition darf kurz über die Grenze', () {
      final composing = TextEditingValue(
        text: '${'a' * 39}にほ',
        selection: const TextSelection.collapsed(offset: 41),
        composing: const TextRange(start: 39, end: 41),
      );
      expect(composing.text.length, greaterThan(40));

      expect(
        formatter.formatEditUpdate(at('a' * 39, 39), composing),
        composing,
      );
    });

    test('beendete Komposition in der Mitte: nur sie wird kurz', () {
      final composing = TextEditingValue(
        text: '${'a' * 19}にほん${'b' * 19}',
        selection: const TextSelection.collapsed(offset: 22),
        composing: const TextRange(start: 19, end: 22),
      );
      final committed = TextEditingValue(
        text: composing.text,
        selection: const TextSelection.collapsed(offset: 22),
      );

      final result = formatter.formatEditUpdate(composing, committed);

      expect(result.text, '${'a' * 19}にほ${'b' * 19}');
      expect(result.selection, const TextSelection.collapsed(offset: 21));
    });

    test('von außen zu langer Text: der Anfang bleibt', () {
      final result = formatter.formatEditUpdate(
        at('x' * 45, 45),
        at('x' * 46, 46),
      );

      expect(result.text, 'x' * 40);
      expect(result.selection, const TextSelection.collapsed(offset: 40));
    });
  });

  testWidgets('ohne Ablauf: „Gültig bis du ihn beendest“', (tester) async {
    final bed = ShareLinkTestBed();
    bed.repository.created = CreatedShareLink(
      id: '20000000-0000-4000-8000-000000000002',
      url: Uri.parse('$shareOrigin$sharePath'),
      title: 'Tag',
    );
    await openShareSheet(tester, bed, day: true);
    await tester.tap(find.text('Bis beendet'));
    await tester.pumpAndSettle();
    await tapCreate(tester);

    final draft = bed.repository.drafts.single;
    expect(draft.target.localDate, '2026-12-08');
    expect(draft.expiry, ShareLinkExpiry.untilRevoked);
    expect(draft.contents.meals, isTrue);
    expect(find.text('Gültig bis du ihn beendest'), findsOneWidget);
  });

  testWidgets(
    'ohne Verbindung ist „Link erstellen“ aus und der Grund steht da',
    (tester) async {
      final bed = ShareLinkTestBed(online: false);
      await openShareSheet(tester, bed);

      expect(_createButton(tester).onPressed, isNull);
      expect(find.text(ShareLinkTexts.offline), findsOneWidget);
      await tapCreate(tester);
      expect(bed.repository.drafts, isEmpty);
      expect(bed.syncCalls, 0);
    },
  );

  testWidgets('nach dem Sync offene Änderungen fehlen im Link', (tester) async {
    final bed = ShareLinkTestBed(pending: 2);
    await openShareSheet(tester, bed);
    expect(bed.syncCalls, 1);
    expect(find.text(ShareLinkTexts.pending), findsOneWidget);

    // Ist danach alles gesendet, verschwindet der Hinweis.
    bed.status.value = const SyncStatus();
    await tester.pumpAndSettle();
    expect(find.text(ShareLinkTexts.pending), findsNothing);
  });

  group('Fehler', () {
    Future<void> expectFailure(
      WidgetTester tester,
      ShareLinkFailure failure,
      String message, {
      bool day = false,
      bool retry = true,
    }) async {
      final bed = ShareLinkTestBed();
      bed.repository.createFailure = failure;
      await openShareSheet(tester, bed, day: day);
      await tapCreate(tester);

      expect(find.byKey(const ValueKey('share-link-error')), findsOneWidget);
      expect(find.text(message), findsOneWidget);
      // Das Sheet bleibt im Formular; ein neuer Versuch ist möglich, außer
      // er kann nicht klappen.
      expect(_createButton(tester).onPressed, retry ? isNotNull : isNull);
      expect(find.text('Teilen …'), findsNothing);
    }

    testWidgets('Training noch nicht beim Server (404)', (tester) async {
      await expectFailure(
        tester,
        ShareLinkFailure.notFound,
        'Das Training ist noch nicht beim Server. Bitte gleich noch einmal '
        'versuchen.',
      );
    });

    testWidgets('leerer Tag (404): Grund statt neuem Versuch', (tester) async {
      await expectFailure(
        tester,
        ShareLinkFailure.emptyDay,
        'An diesem Tag gibt es nichts zu teilen: kein Training, keine '
        'Einträge, kein Wasser und keine Aktivität.',
        day: true,
        retry: false,
      );
    });

    testWidgets('leerer Tag mit ungesendeten Änderungen: neuer Versuch', (
      tester,
    ) async {
      final bed = ShareLinkTestBed(pending: 1);
      bed.repository.createFailure = ShareLinkFailure.emptyDay;
      await openShareSheet(tester, bed, day: true);
      await tapCreate(tester);

      // Der Tag ist nur beim Server leer, der Eintrag liegt noch auf dem Gerät.
      expect(find.text(ShareLinkTexts.dayMissing), findsOneWidget);
      expect(find.text(ShareLinkTexts.dayEmpty), findsNothing);
      expect(_createButton(tester).onPressed, isNotNull);
    });

    testWidgets('leerer Tag mit nur einem Konflikt: kein nutzloser Versuch', (
      tester,
    ) async {
      final bed = ShareLinkTestBed();
      bed.status.value = const SyncStatus(conflictCount: 1);
      bed.repository.createFailure = ShareLinkFailure.emptyDay;
      await openShareSheet(tester, bed, day: true);
      await tapCreate(tester);

      // Ein Konflikt löst sich nicht durch einen neuen Versuch.
      expect(find.text(ShareLinkTexts.dayEmpty), findsOneWidget);
      expect(find.text(ShareLinkTexts.dayMissing), findsNothing);
      expect(_createButton(tester).onPressed, isNull);
    });

    testWidgets('leerer Tag: neuer Sync-Stand gibt die Taste wieder frei', (
      tester,
    ) async {
      final bed = ShareLinkTestBed();
      bed.repository.createFailure = ShareLinkFailure.emptyDay;
      await openShareSheet(tester, bed, day: true);
      await tapCreate(tester);
      expect(find.text(ShareLinkTexts.dayEmpty), findsOneWidget);
      expect(_createButton(tester).onPressed, isNull);

      bed.status.value = const SyncStatus(pendingCount: 1);
      await tester.pump();

      expect(find.text(ShareLinkTexts.dayEmpty), findsNothing);
      expect(find.byKey(const ValueKey('share-link-error')), findsNothing);
      expect(_createButton(tester).onPressed, isNotNull);

      bed.repository.createFailure = null;
      await tapCreate(tester);
      expect(find.text('Seite ansehen'), findsOneWidget);
    });

    testWidgets('Obergrenze erreicht (409)', (tester) async {
      await expectFailure(
        tester,
        ShareLinkFailure.limitReached,
        'Du hast 50 aktive Links. Beende einen unter Mehr › Geteilte Links.',
      );
    });
  });

  testWidgets('Laden: Aktivitätsanzeige, kein zweiter Link, nicht schließbar', (
    tester,
  ) async {
    final bed = ShareLinkTestBed();
    final gate = Completer<void>();
    bed.repository.createGate = gate;
    await openShareSheet(tester, bed);
    await tester.ensureVisible(_create());
    await tester.pumpAndSettle();

    await tester.tap(_create());
    await tester.tap(_create(), warnIfMissed: false);
    await tester.pump();
    expect(bed.repository.drafts, hasLength(1));
    expect(_createButton(tester).isLoading, isTrue);
    expect(
      find.descendant(
        of: _create(),
        matching: find.byType(CupertinoActivityIndicator),
      ),
      findsOneWidget,
    );

    // Wischen nach unten und Tippen auf den Hintergrund schließen nicht.
    await tester.fling(
      find.byType(GainerSheetHeader),
      const Offset(0, 500),
      2000,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(const Offset(195, 20));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.byType(ShareLinkSheet), findsOneWidget);
    final close = tester.widget<GainerToolbarButton>(
      find.byKey(const ValueKey('share-link-close')),
    );
    expect(close.onPressed, isNull);

    gate.complete();
    await tester.pumpAndSettle();
    expect(bed.repository.drafts, hasLength(1));
    expect(find.text('Teilen …'), findsOneWidget);

    // Danach schließt Wischen das Sheet wieder.
    await tester.fling(
      find.byType(GainerSheetHeader),
      const Offset(0, 500),
      2000,
    );
    await tester.pumpAndSettle();
    expect(find.byType(ShareLinkSheet), findsNothing);
  });

  group('große Schrift', () {
    for (final scale in [1.5, 2.0]) {
      testWidgets('$scale: Formular und Ergebnis ohne Überlauf', (
        tester,
      ) async {
        final bed = ShareLinkTestBed(pending: 1, heartRate: true);
        bed.repository.createFailure = ShareLinkFailure.limitReached;
        await openShareSheet(tester, bed, day: true, textScale: scale);
        expect(
          find.byKey(const ValueKey('share-link-heart-rate')),
          findsOneWidget,
        );
        await tapCreate(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(ShareLinkTexts.limitReached), findsOneWidget);
        // Lange Texte brechen um statt zu kürzen.
        final note = tester.widget<Text>(find.text(ShareLinkTexts.publicNote));
        expect(note.maxLines, isNull);
        expect(note.overflow, isNot(TextOverflow.ellipsis));

        bed.repository.createFailure = null;
        await tapCreate(tester);
        expect(find.text('Seite ansehen'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Woche und Monat', () {
    testWidgets('Woche: Eiweißquellen an, Körpergewicht aus, keine Notizen', (
      tester,
    ) async {
      final bed = ShareLinkTestBed();
      await openShareSheet(tester, bed, kind: ShareLinkKind.week);

      expect(find.byKey(const ValueKey('share-link-notes')), findsNothing);
      expect(_switchValue(tester, 'share-link-meals'), isTrue);
      expect(_switchValue(tester, 'share-link-body-weight'), isFalse);
      // Das Sheet der Woche nennt keine Energie, also auch keinen Hinweis (#930).
      expect(find.text(ShareLinkTexts.estimatedEnergyHidden), findsNothing);

      await tapCreate(tester);

      final draft = bed.repository.drafts.single;
      expect(draft.target.kind, ShareLinkKind.week);
      expect(draft.target.localDate, '2026-11-30');
      expect(draft.target.workoutId, isNull);
      expect(draft.contents.meals, isTrue);
      expect(draft.contents.notes, isFalse);
      expect(find.text('Seite ansehen'), findsOneWidget);
    });

    testWidgets('Monat: erster Tag als Ziel', (tester) async {
      final bed = ShareLinkTestBed();
      await openShareSheet(tester, bed, kind: ShareLinkKind.month);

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

      testWidgets(
        'leerer Zeitraum mit ungesendeten Änderungen: neuer Versuch',
        (tester) async {
          final bed = ShareLinkTestBed(pending: 1);
          bed.repository.createFailure = ShareLinkFailure.emptyPeriod;
          await openShareSheet(tester, bed, kind: ShareLinkKind.week);
          await tapCreate(tester);

          expect(find.text(ShareLinkTexts.periodMissing), findsOneWidget);
          expect(find.text(ShareLinkTexts.periodEmpty), findsNothing);
          expect(
            tester.widget<GainerPillButton>(_create()).onPressed,
            isNotNull,
          );
        },
      );
    });

    test(
      'Inhalte nennen Eiweißquellen und bei Woche und Monat nie Notizen',
      () {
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
      },
    );
  });
}
