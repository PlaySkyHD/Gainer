import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

/// Gezeichnete Symbole einer Art unter [of].
Iterable<GainerGlyphIcon> _glyphs(
  WidgetTester tester,
  GainerGlyph glyph, {
  Finder? of,
}) => tester
    .widgetList<GainerGlyphIcon>(
      of == null
          ? find.byType(GainerGlyphIcon)
          : find.descendant(of: of, matching: find.byType(GainerGlyphIcon)),
    )
    .where((icon) => icon.glyph == glyph);

/// Zeichnet Zwischenablage und Haptik auf; `failCopy` lässt das Kopieren
/// scheitern wie auf einer Plattform, die die Zwischenablage verweigert.
class _Platform {
  _Platform(WidgetTester tester, {this.failCopy = false}) {
    const codec = JSONMethodCodec();
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      SystemChannels.platform.name,
      (message) async {
        final call = codec.decodeMethodCall(message);
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments as String);
        }
        if (call.method == 'Clipboard.setData') {
          if (failCopy) return codec.encodeErrorEnvelope(code: 'clipboard');
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return codec.encodeSuccessEnvelope(null);
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        SystemChannels.platform.name,
        null,
      ),
    );
  }

  final bool failCopy;
  final haptics = <String>[];
  String? clipboard;
}

Widget _reducedMotion(Widget child) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child,
  ),
);

/// Hervorhebung der ersten tippbaren Fläche: die über den Inhalt gemischte
/// `highlight`-Fläche.
BoxDecoration _highlight(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(GainerPressable),
        matching: find.byType(DecoratedBox),
      ),
    )
    .map((box) => box.decoration)
    .whereType<BoxDecoration>()
    .firstWhere((decoration) => decoration.backgroundBlendMode != null);

/// Deckkraft der Hervorhebung der ersten tippbaren Fläche.
double _highlightAlpha(WidgetTester tester) => _highlight(tester).color?.a ?? 0;

/// Bis der Druck voll steht: ein Bild zum Start, dann 80 ms.
Future<void> _pressed(WidgetTester tester) async {
  await tester.pump(kPressTimeout);
  await tester.pump(GainerPressFeedback.pressIn);
}

/// Fläche des Segments mit [label], wie sie gerade gezeichnet wird.
Color _segmentFill(WidgetTester tester, String label) {
  final face = find.ancestor(
    of: find.text(label),
    matching: find.byType(AnimatedContainer),
  );
  // Die Fläche liegt hinten; vorne liegt der Auswahlrahmen (R5 D.7).
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: face,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.background,
          ),
        )
        .first,
  );
  return (box.decoration as BoxDecoration).color!;
}

double _opacityIn(WidgetTester tester, Finder of) {
  final opacities = tester.widgetList<Opacity>(
    find.descendant(of: of, matching: find.byType(Opacity)),
  );
  return opacities.isEmpty ? 1 : opacities.first.opacity;
}

void main() {
  group('Druck-Feedback', () {
    testWidgets('Listenzeile hebt sich beim Aufsetzen hervor, nicht erst beim '
        'Loslassen, und blendet danach aus', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        componentHarness(
          child: GainerListRow(title: 'Wasserziel', onTap: () => taps++),
        ),
      );
      expect(_highlightAlpha(tester), 0);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Wasserziel')),
      );
      await _pressed(tester);
      expect(_highlightAlpha(tester), 1);
      expect(taps, 0);

      await gesture.up();
      await tester.pump();
      expect(taps, 1);
      await tester.pump(GainerPressFeedback.pressOut ~/ 2);
      expect(_highlightAlpha(tester), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_highlightAlpha(tester), 0);
    });

    for (final brightness in Brightness.values) {
      testWidgets('Hervorhebung färbt die Fläche, nicht den Text '
          '(${brightness.name})', (tester) async {
        await tester.pumpWidget(
          componentHarness(
            brightness: brightness,
            child: GainerListRow(title: 'Wasserziel', onTap: () {}),
          ),
        );
        final colors = GainerColors.forBrightness(brightness);
        final highlight = _highlight(tester);
        expect(highlight.color, colors.highlight.withValues(alpha: 0));
        // Dunkel ist `highlight` heller als Panel und dunkler als Text:
        // aufhellen; hell umgekehrt.
        expect(
          highlight.backgroundBlendMode,
          brightness == Brightness.dark ? BlendMode.lighten : BlendMode.darken,
        );
        final overlay = tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byType(GainerPressable),
                matching: find.byType(DecoratedBox),
              ),
            )
            .firstWhere(
              (box) =>
                  (box.decoration as BoxDecoration).backgroundBlendMode != null,
            );
        expect(overlay.position, DecorationPosition.foreground);
      });
    }

    testWidgets('Wegziehen nimmt die Hervorhebung ohne Aktion zurück', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        componentHarness(
          child: GainerListRow(title: 'Wasserziel', onTap: () => taps++),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Wasserziel')),
      );
      await _pressed(tester);
      expect(_highlightAlpha(tester), 1);
      await gesture.moveBy(const Offset(0, 80));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 0);
      expect(_highlightAlpha(tester), 0);
    });

    testWidgets('Taste wird beim Aufsetzen dunkler, nicht blasser', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: Center(
            child: GainerPillButton(label: 'Speichern', onPressed: () {}),
          ),
        ),
      );
      final colors = GainerColors.light;
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Speichern')),
      );
      await _pressed(tester);
      final button = tester.widget<CupertinoButton>(
        find.byType(CupertinoButton),
      );
      expect(
        button.color,
        GainerPressFeedback.pressedFill(colors.signal, colors.pressShade, 1),
      );
      final fade = tester.widget<FadeTransition>(
        find
            .descendant(
              of: find.byType(CupertinoButton),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, 1);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('Kachel über deckender Fläche hebt sich hervor, gibt nicht '
        'nach, auch bei reduzierter Bewegung', (tester) async {
      Future<void> pressTile({required bool reduced}) async {
        final tile = GainerPressable(
          effect: GainerPressEffect.highlight,
          onTap: () {},
          child: Builder(
            // Deckende Fläche wie ein Panel: Die Hervorhebung muss
            // trotzdem sichtbar sein.
            builder: (context) => ColoredBox(
              color: GainerDesign.colorsOf(context).surface,
              child: const SizedBox(width: 120, height: 80, child: Text('A')),
            ),
          ),
        );
        await tester.pumpWidget(
          componentHarness(
            child: Center(child: reduced ? _reducedMotion(tile) : tile),
          ),
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('A')),
        );
        await _pressed(tester);
        expect(_highlightAlpha(tester), 1);
        // Die Hervorhebung liegt über dem Inhalt und mischt sich ein.
        final overlay = tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byType(GainerPressable),
                matching: find.byType(DecoratedBox),
              ),
            )
            .firstWhere(
              (box) =>
                  (box.decoration as BoxDecoration).backgroundBlendMode != null,
            );
        expect(overlay.position, DecorationPosition.foreground);
        expect(
          find.descendant(
            of: find.byType(GainerPressable),
            matching: find.byType(Transform),
          ),
          findsNothing,
        );
        await gesture.up();
        await tester.pumpAndSettle();
        expect(_highlightAlpha(tester), 0);
      }

      await pressTile(reduced: false);
      await pressTile(reduced: true);
    });

    testWidgets('Hervorhebung folgt der eigenen Rundung', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: Center(
            child: GainerPressable(
              borderRadius: BorderRadius.circular(GainerRadii.panel),
              onTap: () {},
              child: const GainerCard(child: Text('Panel')),
            ),
          ),
        ),
      );
      expect(
        _highlight(tester).borderRadius,
        BorderRadius.circular(GainerRadii.panel),
      );
    });

    for (final reduced in [false, true]) {
      testWidgets('Pressable als Taste: Fläche 8 % dunkler'
          '${reduced ? ', ohne Versatz' : ' und 1 pt tiefer'}', (tester) async {
        final colors = GainerColors.light;
        final key = GainerPressable(
          effect: GainerPressEffect.press,
          fill: colors.elevatedSurface,
          border: Border.all(color: colors.fieldBorder),
          borderRadius: BorderRadius.circular(GainerRadii.toolKey),
          semanticLabel: 'Mehr',
          onTap: () {},
          child: const Icon(CupertinoIcons.ellipsis),
        );
        await tester.pumpWidget(
          componentHarness(
            child: Center(child: reduced ? _reducedMotion(key) : key),
          ),
        );
        BoxDecoration face() => tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byType(GainerPressable),
                matching: find.byType(DecoratedBox),
              ),
            )
            .map((box) => box.decoration as BoxDecoration)
            .firstWhere((decoration) => decoration.color != null);
        double shift() => tester
            .widget<Transform>(
              find.descendant(
                of: find.byType(GainerPressable),
                matching: find.byType(Transform),
              ),
            )
            .transform
            .getTranslation()
            .y;
        expect(face().color, colors.elevatedSurface);
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(GainerPressable)),
        );
        await _pressed(tester);
        expect(
          face().color,
          Color.lerp(colors.elevatedSurface, colors.pressShade, 0.08),
        );
        expect(shift(), reduced ? 0 : 1);
        await gesture.up();
        await tester.pump();
        await tester.pump(GainerPressFeedback.pressOut);
        expect(face().color, colors.elevatedSurface);
        expect(shift(), 0);
      });
    }

    testWidgets('Tab wird beim Aufsetzen blasser', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GainerFloatingTabBar(
              items: const [
                GainerTabItem(label: 'Training', icon: CupertinoIcons.flame),
                GainerTabItem(label: 'Ernährung', icon: CupertinoIcons.cart),
              ],
              currentIndex: 0,
              onTap: (_) {},
            ),
          ),
        ),
      );
      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Ernährung')),
        isSemantics(label: 'Ernährung', tooltip: 'Ernährung', isButton: true),
      );
      semantics.dispose();
      final tab = find.ancestor(
        of: find.text('Ernährung'),
        matching: find.byType(GainerPressable),
      );
      final gesture = await tester.startGesture(tester.getCenter(tab));
      await tester.pump(kPressTimeout);
      expect(_opacityIn(tester, tab), GainerPressFeedback.pressedOpacity);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_opacityIn(tester, tab), 1);
    });

    testWidgets('Zeile im Aktions-Sheet hebt sich beim Aufsetzen hervor', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: const GainerActionSheet<String>(
            title: 'Eintrag',
            groups: [
              [
                GainerSheetAction(
                  label: 'Verschieben',
                  icon: CupertinoIcons.arrow_up_arrow_down,
                  value: 'move',
                ),
              ],
            ],
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Verschieben')),
      );
      await _pressed(tester);
      expect(_highlightAlpha(tester), 1);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    group('Segment-Steuerung', () {
      Widget control(List<int> selections) => GainerSegmentedControl<int>(
        options: const {0: 'Tagebuch', 1: 'Pläne'},
        value: 0,
        onChanged: selections.add,
      );

      testWidgets('Segment zeigt den Druckschatten beim Aufsetzen und wählt '
          'erst beim Loslassen; Abbrechen nimmt ihn ohne Wahl zurück', (
        tester,
      ) async {
        final selections = <int>[];
        await tester.pumpWidget(componentHarness(child: control(selections)));
        final colors = GainerColors.light;
        expect(_segmentFill(tester, 'Pläne').a, 0);

        var gesture = await tester.startGesture(
          tester.getCenter(find.text('Pläne')),
        );
        await tester.pump(kPressTimeout);
        await tester.pumpAndSettle();
        expect(
          _segmentFill(tester, 'Pläne'),
          isSameColorAs(
            GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
          ),
        );
        expect(selections, isEmpty);

        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(_segmentFill(tester, 'Pläne').a, 0);
        expect(selections, isEmpty);

        gesture = await tester.startGesture(
          tester.getCenter(find.text('Pläne')),
        );
        await tester.pump(kPressTimeout);
        expect(selections, isEmpty);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(selections, [1]);
        expect(_segmentFill(tester, 'Pläne').a, 0);
      });

      testWidgets('bei reduzierter Bewegung steht der Druck sofort', (
        tester,
      ) async {
        await tester.pumpWidget(
          componentHarness(child: _reducedMotion(control([]))),
        );
        final colors = GainerColors.light;
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Pläne')),
        );
        // Ein Bild nach dem Aufsetzen, ohne Zwischenstufen.
        await tester.pump(kPressTimeout);
        expect(
          _segmentFill(tester, 'Pläne'),
          isSameColorAs(
            GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
          ),
        );
        await gesture.up();
        await tester.pumpAndSettle();
      });
    });
  });

  group('GainerPressable', () {
    testWidgets('ist ein benannter Button mit Optionen-Aktion und 44 pt', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final platform = _Platform(tester);
      var taps = 0;
      var longPresses = 0;
      await tester.pumpWidget(
        componentHarness(
          child: Center(
            child: GainerPressable(
              semanticLabel: 'Satz 1',
              onTap: () => taps++,
              onLongPress: () => longPresses++,
              child: const Text('1'),
            ),
          ),
        ),
      );

      final size = tester.getSize(find.byType(GainerPressable));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));

      final node = tester.getSemantics(find.byType(GainerPressable));
      expect(
        node,
        matchesSemantics(
          label: 'Satz 1',
          isButton: true,
          hasTapAction: true,
          customActions: const [CustomSemanticsAction(label: 'Optionen')],
        ),
      );

      final id = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Optionen'),
      );
      node.owner!.performAction(node.id, SemanticsAction.customAction, id);
      await tester.pump();
      expect(longPresses, 1);
      expect(platform.haptics, ['HapticFeedbackType.lightImpact']);

      await tester.longPress(find.byType(GainerPressable));
      await tester.pumpAndSettle();
      expect(longPresses, 2);
      expect(taps, 0);
      semantics.dispose();
    });
  });

  group('GainerListRow', () {
    testWidgets('deaktiviert: blass, nicht tippbar, für VoiceOver gedimmt', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        componentHarness(
          child: GainerListRow(
            title: 'Jetzt synchronisieren',
            leadingIcon: CupertinoIcons.arrow_2_circlepath,
            enabled: false,
            onTap: () => taps++,
          ),
        ),
      );
      await tester.tap(find.text('Jetzt synchronisieren'));
      await tester.pump();
      expect(taps, 0);
      expect(find.byType(GainerPressable), findsNothing);
      final title = tester.widget<Text>(find.text('Jetzt synchronisieren'));
      expect(title.style?.color, GainerColors.light.disabledText);
      expect(
        tester.getSemantics(find.byType(GainerListRow)),
        matchesSemantics(
          label: 'Jetzt synchronisieren',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      semantics.dispose();
    });

    testWidgets('destruktiv: Titel und Icon rot', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: GainerListRow(
            title: 'Abmelden',
            leadingIcon: CupertinoIcons.square_arrow_right,
            isDestructive: true,
            onTap: () {},
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('Abmelden')).style?.color,
        GainerColors.light.destructive,
      );
      expect(
        tester
            .widget<Icon>(find.byIcon(CupertinoIcons.square_arrow_right))
            .color,
        GainerColors.light.destructive,
      );
    });

    testWidgets('Auswahlzeile zeigt Haken und meldet „ausgewählt“', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        componentHarness(
          child: Column(
            children: [
              GainerListRow(title: 'Kilogramm', selected: true, onTap: () {}),
              GainerListRow(title: 'Pfund', selected: false, onTap: () {}),
            ],
          ),
        ),
      );
      expect(find.byIcon(CupertinoIcons.checkmark_alt), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Kilogramm')),
        matchesSemantics(
          label: 'Kilogramm',
          isButton: true,
          hasTapAction: true,
          hasSelectedState: true,
          isSelected: true,
        ),
      );
      expect(
        tester.getSemantics(find.text('Pfund')),
        matchesSemantics(
          label: 'Pfund',
          isButton: true,
          hasTapAction: true,
          hasSelectedState: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('Zeile mit eigener Aktion und Bedienelement bleibt getrennt', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        componentHarness(
          child: GainerListRow(
            title: 'Montag',
            onTap: () {},
            trailing: CupertinoButton(
              onPressed: () {},
              child: const Icon(
                CupertinoIcons.bars,
                semanticLabel: 'Verschieben',
              ),
            ),
          ),
        ),
      );
      final row = tester.getSemantics(find.text('Montag'));
      final handle = tester.getSemantics(find.bySemanticsLabel('Verschieben'));
      expect(row.id, isNot(handle.id));
      expect(row.label, 'Montag');
      expect(handle.label, 'Verschieben');
      semantics.dispose();
    });

    testWidgets('deaktivierte Infozeile ohne Aktion ist kein Button', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        componentHarness(
          child: const GainerListRow(title: 'Letzter Sync', enabled: false),
        ),
      );
      expect(
        tester.getSemantics(find.byType(GainerListRow)),
        matchesSemantics(
          label: 'Letzter Sync',
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      semantics.dispose();
    });

    testWidgets('Karte schneidet nur mit tippbaren Zeilen zu', (tester) async {
      Finder clipIn(String title) =>
          find.ancestor(of: find.text(title), matching: find.byType(ClipRRect));
      await tester.pumpWidget(
        componentHarness(
          child: Column(
            children: [
              const GainerGroupedSection(
                children: [GainerListRow(title: 'Info')],
              ),
              GainerGroupedSection(
                children: [GainerListRow(title: 'Öffnen', onTap: () {})],
              ),
            ],
          ),
        ),
      );
      expect(clipIn('Info'), findsNothing);
      expect(clipIn('Öffnen'), findsOneWidget);
    });

    testWidgets('Zeile mit Switch ist ein VoiceOver-Element', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        componentHarness(
          child: GainerListRow(
            title: 'Erinnerungen',
            trailing: GainerSwitch(value: true, onChanged: (_) {}),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.byType(CupertinoSwitch)),
        isSemantics(label: 'Erinnerungen', isToggled: true),
      );
      semantics.dispose();
    });
  });

  group('GainerSwipeToDelete', () {
    testWidgets('VoiceOver löscht über die Aktion „Entfernen“', (tester) async {
      final semantics = tester.ensureSemantics();
      final platform = _Platform(tester);
      final deleted = <String>[];
      await tester.pumpWidget(
        componentHarness(
          child: GainerSwipeToDelete(
            dismissKey: const ValueKey('passkey'),
            label: 'Entfernen',
            confirm: () async => true,
            onDeleted: () => deleted.add('passkey'),
            child: const SizedBox(height: 60, child: Text('iPhone')),
          ),
        ),
      );
      const action = CustomSemanticsAction(label: 'Entfernen');
      final node = tester.getSemantics(find.text('iPhone'));
      expect(node, isSemantics(label: 'iPhone', customActions: [action]));
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(action),
      );
      await tester.pumpAndSettle();
      expect(deleted, ['passkey']);
      expect(platform.haptics, ['HapticFeedbackType.mediumImpact']);
      semantics.dispose();
    });
  });

  group('Bestätigung', () {
    testWidgets('zeigt eine Pille, gibt Haptik, sagt an und verschwindet', (
      tester,
    ) async {
      final platform = _Platform(tester);
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showGainerConfirmation(context, 'Gespeichert'),
              child: const Text('Speichern'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Speichern'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Gespeichert'), findsOneWidget);
      // Kapsel im Anzeigefenster: dunkel auch auf heller Seite, Radius 12,
      // 44 hoch, Text in Fenster-Primärtext.
      final window = find.ancestor(
        of: find.text('Gespeichert'),
        matching: find.byType(GainerDisplayWindow),
      );
      expect(window, findsOneWidget);
      expect(
        tester.widget<GainerDisplayWindow>(window).radius,
        GainerRadii.panel,
      );
      expect(
        tester.getSize(window).height,
        greaterThanOrEqualTo(GainerSizes.minHit),
      );
      expect(
        tester.widget<Text>(find.text('Gespeichert')).style?.color,
        GainerColors.window.primaryText,
      );
      // Links ein 20 × 20-Quadrat in Signal mit Tintenhaken.
      final mark = tester.widget<GainerSignalSurface>(
        find.byType(GainerSignalSurface),
      );
      expect(mark.kind, GainerSignalKind.running);
      final square = find.descendant(
        of: find.byType(GainerSignalSurface),
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getSize(square.first), const Size.square(20));
      expect(
        (tester.widget<DecoratedBox>(square.first).decoration as BoxDecoration)
            .color,
        GainerColors.window.signal,
      );
      expect(
        _glyphs(tester, GainerGlyph.squareCheck).single.color,
        GainerColors.window.onSignal,
      );
      expect(platform.haptics, ['HapticFeedbackType.lightImpact']);
      final announcements = tester.takeAnnouncements();
      expect(announcements.single.message, 'Gespeichert');
      expect(announcements.single.assertiveness, Assertiveness.polite);

      // Steht 1,6 s.
      expect(gainerConfirmationDuration, const Duration(milliseconds: 1600));
      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
      expect(find.text('Gespeichert'), findsNothing);
    });

    testWidgets('Fehler und Löschen haben eigene Haptik und Symbole', (
      tester,
    ) async {
      final platform = _Platform(tester);
      late BuildContext context;
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      showGainerConfirmation(
        context,
        'Gelöscht',
        kind: GainerConfirmationKind.deleted,
      );
      await tester.pump();
      expect(find.byIcon(CupertinoIcons.trash_fill), findsOneWidget);

      // Eine neue Bestätigung ersetzt die sichtbare.
      showGainerConfirmation(
        context,
        'Speichern fehlgeschlagen',
        kind: GainerConfirmationKind.error,
      );
      await tester.pump();
      expect(find.text('Gelöscht'), findsNothing);
      expect(find.text('Speichern fehlgeschlagen'), findsOneWidget);
      // Fehler: Achteck in Rot statt Signalquadrat.
      expect(
        _glyphs(tester, GainerGlyph.error).single.color,
        GainerColors.window.destructive,
      );
      expect(find.byType(GainerSignalSurface), findsNothing);
      expect(platform.haptics, [
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.errorNotification',
      ]);
      expect(
        tester.takeAnnouncements().last.assertiveness,
        Assertiveness.assertive,
      );
      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
    });

    testWidgets('bei reduzierter Bewegung nur Einblenden', (tester) async {
      _Platform(tester);
      late BuildContext context;
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pump();
      showGainerConfirmation(context, 'Hinzugefügt');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Hinzugefügt'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('Hinzugefügt'),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
    });
  });

  group('Kopieren', () {
    testWidgets('copyWithFeedback kopiert und bestätigt mit „Kopiert“', (
      tester,
    ) async {
      final platform = _Platform(tester);
      bool? result;
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () async =>
                  result = await copyWithFeedback(context, 'abc'),
              child: const Text('Kopieren'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Kopieren'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(result, isTrue);
      expect(platform.clipboard, 'abc');
      expect(find.text('Kopiert'), findsOneWidget);
      expect(platform.haptics, ['HapticFeedbackType.lightImpact']);
      expect(tester.takeAnnouncements().single.message, 'Kopiert');
      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
      expect(find.text('Kopiert'), findsNothing);
    });

    testWidgets('copyWithFeedback meldet einen Fehler', (tester) async {
      final platform = _Platform(tester, failCopy: true);
      bool? result;
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () async =>
                  result = await copyWithFeedback(context, 'abc'),
              child: const Text('Kopieren'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Kopieren'));
      await tester.pump();
      expect(result, isFalse);
      expect(find.text('Kopiert'), findsNothing);
      expect(find.text('Kopieren fehlgeschlagen'), findsOneWidget);
      expect(platform.haptics, ['HapticFeedbackType.errorNotification']);
      final announcement = tester.takeAnnouncements().single;
      expect(announcement.message, 'Kopieren fehlgeschlagen');
      expect(announcement.assertiveness, Assertiveness.assertive);
      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'Kopierzeile zeigt „Kopiert“ im Untertitel und springt zurück',
      (tester) async {
        final platform = _Platform(tester);
        await tester.pumpWidget(
          componentHarness(
            child: const GainerCopyRow(
              title: 'https://example.test/mcp',
              text: 'https://example.test/mcp',
              subtitle: GainerCopyText.idle,
            ),
          ),
        );
        await tester.tap(find.text('https://example.test/mcp'));
        await tester.pump();
        expect(platform.clipboard, 'https://example.test/mcp');
        expect(find.text('Kopiert'), findsOneWidget);
        expect(find.text(GainerCopyText.idle), findsNothing);
        expect(find.byIcon(CupertinoIcons.checkmark_alt), findsOneWidget);
        expect(tester.takeAnnouncements().single.message, 'Kopiert');

        await tester.pump(gainerCopyStatusDuration);
        expect(find.text('Kopiert'), findsNothing);
        expect(find.text(GainerCopyText.idle), findsOneWidget);
        expect(find.byIcon(CupertinoIcons.doc_on_doc), findsOneWidget);
      },
    );

    testWidgets('Kopierzeile ohne Untertitel zeigt den Status rechts', (
      tester,
    ) async {
      _Platform(tester, failCopy: true);
      await tester.pumpWidget(
        componentHarness(
          child: const GainerCopyRow(
            title: 'Einladungslink kopieren',
            text: 'https://example.test/join',
          ),
        ),
      );
      final before = tester.getSize(find.byType(GainerListRow));
      await tester.tap(find.text('Einladungslink kopieren'));
      await tester.pump();
      expect(find.text('Kopieren fehlgeschlagen'), findsOneWidget);
      // Fehler tragen das Achteck, Warnungen das Dreieck.
      expect(
        find.byIcon(CupertinoIcons.exclamationmark_octagon),
        findsOneWidget,
      );
      expect(tester.getSize(find.byType(GainerListRow)), before);
      await tester.pump(gainerCopyStatusDuration);
      expect(find.text('Kopieren fehlgeschlagen'), findsNothing);
    });
  });

  group('GainerErrorText', () {
    testWidgets('sagt den Fehler genau einmal an und gibt Fehler-Haptik', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final platform = _Platform(tester);
      await tester.pumpWidget(
        componentHarness(child: const GainerErrorText('Ungültige E-Mail')),
      );
      await tester.pump();
      expect(platform.haptics, ['HapticFeedbackType.errorNotification']);
      final announcement = tester.takeAnnouncements().single;
      expect(announcement.message, 'Ungültige E-Mail');
      expect(announcement.assertiveness, Assertiveness.assertive);
      expect(
        tester.getSemantics(find.byType(GainerErrorText)),
        // Nur die Ansage, keine Live-Region, sonst liest VoiceOver doppelt.
        matchesSemantics(label: 'Ungültige E-Mail'),
      );
      // Fehler in Rot mit Achteck.
      final colors = GainerColors.light;
      expect(
        _glyphs(tester, GainerGlyph.error).single.color,
        colors.destructive,
      );
      expect(
        tester.widget<Text>(find.text('Ungültige E-Mail')).style?.color,
        colors.destructive,
      );

      // Gleicher Text: keine zweite Meldung; neuer Text: neue Meldung.
      await tester.pumpWidget(
        componentHarness(child: const GainerErrorText('Ungültige E-Mail')),
      );
      await tester.pump();
      expect(tester.takeAnnouncements(), isEmpty);
      await tester.pumpWidget(
        componentHarness(
          child: const GainerErrorText(
            'Server nicht erreichbar',
            haptic: false,
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.takeAnnouncements().single.message,
        'Server nicht erreichbar',
      );
      expect(platform.haptics, hasLength(1));
      semantics.dispose();
    });

    testWidgets('derselbe Fehler meldet sich mit neuem occurrence erneut', (
      tester,
    ) async {
      final platform = _Platform(tester);
      Future<void> show(int occurrence) async {
        await tester.pumpWidget(
          componentHarness(
            child: GainerErrorText('Offline', occurrence: occurrence),
          ),
        );
        await tester.pump();
      }

      await show(1);
      await show(1);
      expect(tester.takeAnnouncements(), hasLength(1));
      await show(2);
      expect(tester.takeAnnouncements().single.message, 'Offline');
      expect(platform.haptics, hasLength(2));
    });
  });

  group('GainerWarningText', () {
    testWidgets('Warnung mit Dreieck in Warnfarbe, ohne Haptik und Ansage', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final platform = _Platform(tester);
      await tester.pumpWidget(
        componentHarness(child: const GainerWarningText('12 g über Ziel')),
      );
      await tester.pump();
      final colors = GainerColors.light;
      expect(_glyphs(tester, GainerGlyph.warning).single.color, colors.warning);
      expect(_glyphs(tester, GainerGlyph.error), isEmpty);
      expect(
        tester.widget<Text>(find.text('12 g über Ziel')).style?.color,
        colors.warning,
      );
      expect(find.bySemanticsLabel('12 g über Ziel'), findsOneWidget);
      expect(platform.haptics, isEmpty);
      expect(tester.takeAnnouncements(), isEmpty);
      semantics.dispose();
    });
  });

  group('Reduzierte Bewegung im Sheet', () {
    testWidgets('kurzes Ziehen springt ohne Federweg zurück', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: _reducedMotion(
            GainerSwipeToDismiss(
              child: Container(
                height: 300,
                color: GainerColors.light.surface,
                child: const Text('Inhalt'),
              ),
            ),
          ),
        ),
      );
      final start = tester.getTopLeft(find.text('Inhalt'));
      await tester.timedDrag(
        find.text('Inhalt'),
        const Offset(0, 30),
        const Duration(milliseconds: 400),
      );
      await tester.pump();
      expect(tester.getTopLeft(find.text('Inhalt')), start);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
