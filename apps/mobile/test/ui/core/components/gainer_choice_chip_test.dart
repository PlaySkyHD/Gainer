import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';
import 'component_harness.dart';

BoxDecoration _chipFace(WidgetTester tester, String label) {
  final box = tester.widget<AnimatedContainer>(
    find.ancestor(
      of: find.text(label),
      matching: find.byType(AnimatedContainer),
    ),
  );
  return box.decoration! as BoxDecoration;
}

BoxDecoration _chipFrame(WidgetTester tester, String label) {
  final box = tester.widget<AnimatedContainer>(
    find.ancestor(
      of: find.text(label),
      matching: find.byType(AnimatedContainer),
    ),
  );
  return box.foregroundDecoration! as BoxDecoration;
}

Widget _dateChips({String? selected}) => Wrap(
  spacing: GainerSpacing.xs,
  runSpacing: GainerSpacing.xs,
  children: [
    for (final label in ['Heute', 'Gestern'])
      GainerChoiceChip(
        label: label,
        selected: label == selected,
        expand: false,
        onTap: () {},
      ),
    GainerChoiceChip(
      key: const ValueKey('body-checkin-date'),
      label: selected == 'Anderer Tag' ? 'Mo 30.11.' : 'Anderer Tag',
      leadingIcon: CupertinoIcons.calendar,
      selected: selected == 'Anderer Tag',
      expand: false,
      onTap: () {},
    ),
  ],
);

void main() {
  testWidgets('frei: Panelfläche mit Kante und Text in Textfarbe; gewählt: '
      'Auswahlform mit führendem Häkchen (R5 D.7)', (tester) async {
    await tester.pumpWidget(
      componentHarness(child: _dateChips(selected: 'Heute')),
    );
    const colors = GainerColors.light;

    final free = _chipFace(tester, 'Gestern');
    expect(free.color, colors.surface);
    expect((free.border! as Border).top.color, colors.edge);
    expect((free.border! as Border).top.width, 1);
    expect(free.borderRadius, BorderRadius.circular(GainerRadii.chip));
    expect(
      tester.widget<Text>(find.text('Gestern')).style?.color,
      colors.primaryText,
    );

    final chosen = _chipFace(tester, 'Heute');
    expect(chosen.color, colors.selectionFill);
    final frame = (_chipFrame(tester, 'Heute').border! as Border).top;
    expect(frame.color, colors.selectionFrame);
    expect(frame.width, 1.5);
    expect(
      tester.widget<Text>(find.text('Heute')).style?.color,
      colors.primaryText,
    );
    final check = find.descendant(
      of: find.ancestor(
        of: find.text('Heute'),
        matching: find.byType(GainerChoiceChip),
      ),
      matching: find.byIcon(CupertinoIcons.checkmark_alt),
    );
    expect(check, findsOneWidget);
    expect(tester.widget<Icon>(check).color, colors.primaryText);
    expect(
      tester.getTopLeft(check).dx,
      lessThan(tester.getTopLeft(find.text('Heute')).dx),
    );
    // Nie Signal: Auswahl ist Fläche mit Rahmen.
    expect(chosen.color, isNot(colors.signal));
  });

  testWidgets('36 pt Fläche in 44 pt Trefferfläche, Schrift buttonCompact', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      componentHarness(
        child: Align(
          alignment: Alignment.topLeft,
          child: GainerChoiceChip(
            label: 'Gestern',
            selected: false,
            expand: false,
            onTap: () => taps++,
          ),
        ),
      ),
    );
    final face = find.ancestor(
      of: find.text('Gestern'),
      matching: find.byType(AnimatedContainer),
    );
    expect(tester.getSize(face).height, 36);
    final chip = tester.getRect(find.byType(GainerChoiceChip));
    expect(chip.height, greaterThanOrEqualTo(44));
    final style = tester.widget<Text>(find.text('Gestern')).style!;
    expect(style.fontSize, GainerTypography.buttonCompact.fontSize);
    expect(style.fontWeight, FontWeight.w600);
    // Der Rand oberhalb der Fläche gehört zur Trefferfläche.
    await tester.tapAt(Offset(chip.center.dx, chip.top + 2));
    expect(taps, 1);
  });

  testWidgets('führendes Symbol wie der Kalender bei „Anderer Tag“', (
    tester,
  ) async {
    await tester.pumpWidget(componentHarness(child: _dateChips()));
    final icon = find.byIcon(CupertinoIcons.calendar);
    expect(icon, findsOneWidget);
    expect(
      tester.getTopLeft(icon).dx,
      lessThan(tester.getTopLeft(find.text('Anderer Tag')).dx),
    );
  });

  testWidgets('VoiceOver: ausgewählt und in einer exklusiven Gruppe', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      componentHarness(child: _dateChips(selected: 'Heute')),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Heute')),
      isSemantics(
        label: 'Heute',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Gestern')),
      isSemantics(
        label: 'Gestern',
        isButton: true,
        hasSelectedState: true,
        isSelected: false,
        isInMutuallyExclusiveGroup: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('ohne Auswahlzustand ist der Chip eine Taste mit Symbol', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      componentHarness(
        child: GainerChoiceChip(
          label: 'Notiz',
          leadingIcon: CupertinoIcons.text_bubble,
          selected: null,
          expand: false,
          onTap: () {},
        ),
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('Notiz'));
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
    expect(node.flagsCollection.isSelected, Tristate.none);
    expect(find.byIcon(CupertinoIcons.checkmark_alt), findsNothing);
    semantics.dispose();
  });

  testWidgets('Panel-Chip ohne Aktion: Fläche und Kante wie frei, Text in '
      'Textfarbe, keine Taste', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      componentHarness(
        child: const GainerChoiceChip.panel(
          label: 'Trainingstag',
          leadingIcon: CupertinoIcons.bolt_fill,
        ),
      ),
    );
    const colors = GainerColors.light;
    final face = _chipFace(tester, 'Trainingstag');
    expect(face.color, colors.surface);
    expect((face.border! as Border).top.color, colors.edge);
    expect(
      tester.widget<Text>(find.text('Trainingstag')).style?.color,
      colors.primaryText,
    );
    expect(
      tester.widget<Icon>(find.byIcon(CupertinoIcons.bolt_fill)).color,
      colors.primaryText,
    );
    expect(find.byType(CupertinoButton), findsNothing);
    final node = tester.getSemantics(find.bySemanticsLabel('Trainingstag'));
    expect(node.flagsCollection.isButton, isFalse);
    expect(node.flagsCollection.isEnabled, Tristate.none);
    expect(node.flagsCollection.isSelected, Tristate.none);
    semantics.dispose();
  });

  group('Überlauf der Datums-Chips auf 320 pt', () {
    setUpAll(loadGainerFonts);
    for (final scale in [1.3, 2.0]) {
      for (final selected in [null, 'Anderer Tag']) {
        testWidgets('Textgröße $scale, gewählt: $selected', (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            componentHarness(
              textScale: scale,
              child: _dateChips(selected: selected),
            ),
          );
          expect(tester.takeException(), isNull);
          for (final chip in tester.widgetList<GainerChoiceChip>(
            find.byType(GainerChoiceChip),
          )) {
            final rect = tester.getRect(find.byWidget(chip));
            expect(rect.right, lessThanOrEqualTo(320 - GainerSpacing.m));
          }
        });
      }
    }
  });
}
