import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';
import '../theme/color_math.dart';

/// Bestätigung mit Aktion, etwa „Rückgängig“ nach schnellem Hinzufügen:
/// Text-Taste mit Fläche (≥ 44 pt), mindestens 5 s sichtbar, greift höchstens
/// einmal und bleibt nach einem Fehlschlag für einen weiteren Versuch,
/// VoiceOver nennt sie. Ohne Aktion bleibt alles wie bisher.
void main() {
  setUpAll(loadGainerFonts);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  const message = 'Skyr natur · 250 g zu den Snacks hinzugefügt.';
  final undoKey = find.byKey(gainerConfirmationActionKey);

  group('ohne Aktion', () {
    testWidgets('bleibt nicht antippbar, ohne Taste und verschwindet nach '
        '1,6 s', (tester) async {
      final context = await _pumpPage(tester);
      showGainerConfirmation(context, message);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text(message), findsOneWidget);
      expect(undoKey, findsNothing);
      expect(
        find.ancestor(
          of: find.text(message),
          matching: find.byType(IgnorePointer),
        ),
        findsWidgets,
      );
      expect(find.text(message).hitTestable(), findsNothing);
      expect(tester.takeAnnouncements().single.message, message);

      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
    });
  });

  group('mit Aktion', () {
    testWidgets('zeigt eine tonale Text-Taste ≥ 44 pt und steht mindestens '
        '5 s', (tester) async {
      final context = await _pumpPage(tester);
      showGainerConfirmation(
        context,
        message,
        action: GainerConfirmationAction(
          label: 'Rückgängig',
          onPressed: () async => true,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(undoKey, findsOneWidget);
      expect(
        find.descendant(of: undoKey, matching: find.text('Rückgängig')),
        findsOneWidget,
      );
      final pill = tester.widget<GainerPillButton>(
        find.descendant(of: undoKey, matching: find.byType(GainerPillButton)),
      );
      expect(pill.variant, GainerPillVariant.tonal);
      final size = tester.getSize(undoKey);
      expect(size.height, greaterThanOrEqualTo(GainerSizes.minHit));
      expect(size.width, greaterThanOrEqualTo(GainerSizes.minHit));
      expect(undoKey.hitTestable(), findsOneWidget);
      // Nur die Taste nimmt Tipps an; Text und Zeichen bleiben durchlässig.
      expect(find.text(message).hitTestable(), findsNothing);
      // Keine Signalfläche für die Taste (Signalbudget).
      expect(
        find.descendant(
          of: undoKey,
          matching: find.byType(GainerSignalSurface),
        ),
        findsNothing,
      );

      expect(gainerConfirmationActionDuration, const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 4700));
      expect(find.text(message), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
    });

    testWidgets('eine längere Dauer gilt weiter', (tester) async {
      final context = await _pumpPage(tester);
      showGainerConfirmation(
        context,
        message,
        duration: const Duration(seconds: 8),
        action: GainerConfirmationAction(
          label: 'Rückgängig',
          onPressed: () async => true,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 7));
      expect(find.text(message), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
    });

    testWidgets('löst bei Doppeltipp genau einmal aus und blendet aus', (
      tester,
    ) async {
      final context = await _pumpPage(tester);
      var calls = 0;
      showGainerConfirmation(
        context,
        message,
        action: GainerConfirmationAction(
          label: 'Rückgängig',
          onPressed: () async {
            calls++;
            return true;
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(undoKey);
      await tester.pump();
      await tester.tap(undoKey, warnIfMissed: false);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(calls, 1);
      expect(find.text(message), findsNothing);
    });

    testWidgets('greift die Aktion nicht, bleibt die Taste für einen '
        'weiteren Versuch und die Wartezeit beginnt neu', (tester) async {
      final context = await _pumpPage(tester);
      var calls = 0;
      var result = false;
      showGainerConfirmation(
        context,
        message,
        action: GainerConfirmationAction(
          label: 'Rückgängig',
          onPressed: () async {
            calls++;
            return result;
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      await tester.tap(undoKey);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect(calls, 1);
      expect(undoKey.hitTestable(), findsOneWidget);
      expect(find.text(message), findsOneWidget);

      result = true;
      await tester.tap(undoKey);
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text(message), findsNothing);
    });

    testWidgets('ein Tipp beim Ausblenden holt die Kapsel zurück; greift die '
        'Aktion nicht, bleibt die Taste sichtbar', (tester) async {
      final context = await _pumpPage(tester);
      var calls = 0;
      showGainerConfirmation(
        context,
        message,
        action: GainerConfirmationAction(
          label: 'Rückgängig',
          onPressed: () async {
            calls++;
            return false;
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      // Die Wartezeit läuft ab, die Kapsel blendet in 150 ms aus.
      await tester.pump(gainerConfirmationActionDuration);
      await tester.pump(const Duration(milliseconds: 50));
      double opacity() => tester
          .widget<Opacity>(
            find.ancestor(of: undoKey, matching: find.byType(Opacity)).first,
          )
          .opacity;
      expect(opacity(), lessThan(1));

      await tester.tap(undoKey);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, 1);
      expect(find.text(message), findsOneWidget);
      expect(undoKey.hitTestable(), findsOneWidget);
      expect(opacity(), moreOrLessEquals(1));

      // Die Wartezeit beginnt neu; danach blendet sie wie gewohnt aus.
      await tester.pump(gainerConfirmationActionDuration);
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
    });

    testWidgets('ein Tipp, während die Aktion läuft, löst sie nicht erneut '
        'aus', (tester) async {
      final context = await _pumpPage(tester);
      var calls = 0;
      final pending = Completer<bool>();
      showGainerConfirmation(
        context,
        message,
        action: GainerConfirmationAction(
          label: 'Rückgängig',
          onPressed: () {
            calls++;
            return pending.future;
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(undoKey);
      await tester.pump();
      await tester.tap(undoKey);
      await tester.pump();
      expect(calls, 1);

      pending.complete(false);
      await tester.pump();
      await tester.tap(undoKey);
      await tester.pump();
      expect(calls, 2, reason: 'Nach dem Fehlschlag ist ein Versuch frei.');
      await tester.pumpAndSettle();
    });

    testWidgets('VoiceOver nennt die Aktion und findet die Taste', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final context = await _pumpPage(tester);
      var calls = 0;
      showGainerConfirmation(
        context,
        message,
        action: GainerConfirmationAction(
          label: 'Rückgängig',
          onPressed: () async {
            calls++;
            return true;
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final announcement = tester.takeAnnouncements().single;
      expect(announcement.message, '$message Rückgängig möglich.');
      expect(announcement.assertiveness, Assertiveness.polite);
      expect(
        tester.getSemantics(
          find.descendant(of: undoKey, matching: find.byType(GainerPillButton)),
        ),
        isSemantics(
          label: 'Rückgängig',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      expect(find.bySemanticsLabel(message), findsOneWidget);

      tester.semantics.tap(find.semantics.byLabel('Rückgängig'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      handle.dispose();
    });

    testWidgets('im Sheet mit Kopf steht sie unter dem Kopf und bleibt '
        'antippbar', (tester) async {
      final page = await _pumpPage(tester);
      late BuildContext sheet;
      showGainerSheet<void>(
        context: page,
        builder: (context) {
          sheet = context;
          return const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GainerSheetHeader(title: 'Hinzufügen'),
              SizedBox(height: 300),
            ],
          );
        },
      );
      await tester.pumpAndSettle();
      var calls = 0;
      showGainerConfirmation(
        sheet,
        message,
        action: GainerConfirmationAction(
          label: 'Rückgängig',
          onPressed: () async {
            calls++;
            return true;
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final header = tester.getRect(find.byType(GainerSheetHeader));
      expect(tester.getRect(undoKey).top, greaterThan(header.bottom));
      await tester.tap(undoKey);
      await tester.pumpAndSettle();
      expect(calls, 1);
    });
  });

  group('große Schrift', () {
    // Breite, Textgröße und ob die Taste unter dem Text stehen muss; null:
    // je nach Platz, aber nie mit gebrochenem Wort.
    for (final (width, scale, stacked) in [
      (320.0, 1.0, null),
      (320.0, 1.29, null),
      (320.0, 1.3, true),
      (320.0, 2.0, true),
      (390.0, 1.0, false),
      (390.0, 1.29, false),
    ]) {
      testWidgets('${width.round()} pt bei Textgröße $scale: nichts läuft '
          'über, kein Wort bricht, die Taste bleibt ganz', (tester) async {
        final context = await _pumpPage(
          tester,
          size: Size(width, 640),
          scale: scale,
        );
        showGainerConfirmation(
          context,
          message,
          action: GainerConfirmationAction(
            label: 'Rückgängig',
            onPressed: () async => true,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(tester.takeException(), isNull);
        final key = tester.getRect(undoKey);
        expect(key.height, greaterThanOrEqualTo(GainerSizes.minHit));
        expect(key.left, greaterThanOrEqualTo(0));
        expect(key.right, lessThanOrEqualTo(width));
        // Die Beschriftung der Taste steht in einer Zeile.
        final label = find.descendant(
          of: undoKey,
          matching: find.text('Rückgängig'),
        );
        expect(
          tester.getSize(label).height,
          lessThan(2 * GainerTypography.buttonCompact.fontSize! * scale),
        );
        // Die feste Kopftaste schneidet die Beschriftung nicht ab.
        final labelText = tester.renderObject<RenderParagraph>(label);
        expect(labelText.didExceedMaxLines, isFalse);
        expect(
          labelText.size.height,
          greaterThanOrEqualTo(labelText.textSize.height - 0.5),
        );
        expect(
          labelText.size.width,
          greaterThanOrEqualTo(labelText.textSize.width - 0.5),
        );
        // Die Meldung bricht nur zwischen Wörtern um.
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(message),
        );
        expect(
          paragraph.size.width,
          greaterThanOrEqualTo(
            paragraph.getMinIntrinsicWidth(double.infinity) - 0.5,
          ),
        );
        final text = tester.getRect(find.text(message));
        final below = key.top >= text.bottom;
        if (stacked != null) expect(below, stacked);
        if (scale >= gainerConfirmationActionStackFrom) expect(below, isTrue);
        if (!below) expect(key.left, greaterThanOrEqualTo(text.right));
      });
    }
  });

  group('Kontrast über Rollen', () {
    for (final world in GainerColorWorlds.all) {
      for (final highContrast in [false, true]) {
        test('${world.id}${highContrast ? ' HC' : ''}: Beschriftung der '
            'Taste im Anzeigefenster ≥ 4,5:1', () {
          final colors = world.window(highContrast: highContrast);
          expect(
            contrast(colors.primaryText, colors.elevatedSurface),
            greaterThanOrEqualTo(4.5),
          );
          // Die Fläche hebt sich vom Fenster ab.
          expect(colors.elevatedSurface, isNot(colors.background));
        });
      }
    }
  });
}

/// Seite in der Standardwelt, dunkel; liefert den Kontext für die
/// Bestätigung. Schriftgröße und Design liegen wie in der App über dem
/// Navigator, damit auch die Kapsel im Overlay sie erbt.
Future<BuildContext> _pumpPage(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  late BuildContext context;
  const world = GainerColorWorlds.standard;
  await tester.pumpWidget(
    CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: GainerTheme.forWorld(world, Brightness.dark),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          platformBrightness: Brightness.dark,
          textScaler: TextScaler.linear(scale),
        ),
        child: GainerDesign(colorWorld: world, child: child!),
      ),
      home: Builder(
        builder: (page) {
          context = page;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  return context;
}
