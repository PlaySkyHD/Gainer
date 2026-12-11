import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_tab_scaffold.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/core/view_models/mobile_shell_view_model.dart';

void main() {
  testWidgets('Tab wechseln', (tester) async {
    final semantics = tester.ensureSemantics();
    final model = MobileShellViewModel();
    addTearDown(model.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: MobileTabScaffold(
          model: model,
          tabBuilder: (context, area) => CupertinoPageScaffold(
            child: Center(child: Text('Inhalt ${area.label}')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inhalt Übersicht'), findsOneWidget);
    expect(find.text('Inhalt Training'), findsNothing);
    expect(_isSelected(tester, 'Übersicht'), isTrue);

    await tester.tap(find.text('Training'));
    await tester.pumpAndSettle();

    expect(model.selectedArea, MobileArea.training);
    expect(find.text('Inhalt Training'), findsOneWidget);
    expect(find.text('Inhalt Übersicht'), findsNothing);
    expect(_isSelected(tester, 'Training'), isTrue);
    expect(_isSelected(tester, 'Übersicht'), isFalse);
    semantics.dispose();
  });

  testWidgets('reservierter Slot liegt über der Tableiste', (tester) async {
    final model = MobileShellViewModel();
    addTearDown(model.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: MobileTabScaffold(
          model: model,
          compactTrainingBar: const Text('Trainingsleiste'),
          tabBuilder: (context, area) => const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final slot = tester.getTopLeft(find.text('Trainingsleiste'));
    final tabBar = tester.getTopLeft(find.text('Übersicht'));
    expect(slot.dy, lessThan(tabBar.dy));
  });

  testWidgets('Tastatur verdeckt Inhalt nur bis zur Tableiste', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final model = MobileShellViewModel();
    addTearDown(model.dispose);
    final field = GlobalKey();
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        home: MobileTabScaffold(
          model: model,
          tabBuilder: (context, area) => CupertinoPageScaffold(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: CupertinoTextField(key: field, placeholder: 'Eingabe'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fieldBottom = tester.getBottomLeft(find.byKey(field)).dy;
    final tabBarTop = tester.getTopLeft(find.text('Übersicht')).dy;
    const keyboardTop = 844 - 300;
    expect(fieldBottom, closeTo(keyboardTop, 0.5));
    expect(tabBarTop, greaterThan(keyboardTop));
  });

  testWidgets(
    'Leiste erscheint bei offener Tastatur, Inset stimmt nach dem Frame',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final model = MobileShellViewModel();
      addTearDown(model.dispose);
      final showBar = ValueNotifier<bool>(false);
      addTearDown(showBar.dispose);
      double? inset;

      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.light,
          home: MobileTabScaffold(
            model: model,
            compactTrainingBar: ValueListenableBuilder<bool>(
              valueListenable: showBar,
              builder: (context, visible, child) =>
                  SizedBox(height: visible ? 80 : 0),
            ),
            tabBuilder: (context, area) {
              inset = MediaQuery.of(context).viewInsets.bottom;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final withoutBar = inset!;

      showBar.value = true;
      await tester.pumpAndSettle();
      expect(inset, withoutBar - 80);

      showBar.value = false;
      await tester.pumpAndSettle();
      expect(inset, withoutBar);
      expect(tester.takeException(), isNull);
    },
  );
}

bool _isSelected(WidgetTester tester, String label) {
  final node = tester.getSemantics(find.bySemanticsLabel(label));
  return node.flagsCollection.isSelected == Tristate.isTrue;
}
