import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'component_harness.dart';

void main() {
  testWidgets('Ladezustand deaktiviert den Button und zeigt einen Spinner', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      componentHarness(
        child: GainerPillButton(
          label: 'Speichern',
          isLoading: true,
          onPressed: () => taps++,
        ),
      ),
    );
    await tester.pump();

    final button = tester.widget<CupertinoButton>(find.byType(CupertinoButton));
    expect(button.onPressed, isNull);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Speichern, lädt'), findsOneWidget);
    await tester.tap(find.byType(CupertinoButton), warnIfMissed: false);
    expect(taps, 0);
    semantics.dispose();
  });

  testWidgets('VoiceOver liest das Label eines bereiten Buttons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      componentHarness(
        child: GainerPillButton(
          label: 'Speichern',
          icon: CupertinoIcons.checkmark,
          onPressed: () => taps++,
        ),
      ),
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Speichern'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Speichern'));
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('Ladezustand behält die Größe des Buttons', (tester) async {
    Future<Size> sizeOf({required bool loading}) async {
      await tester.pumpWidget(
        componentHarness(
          child: GainerPillButton(
            label: 'Speichern',
            icon: CupertinoIcons.checkmark,
            isLoading: loading,
            onPressed: () {},
          ),
        ),
      );
      await tester.pump();
      return tester.getSize(find.byType(CupertinoButton));
    }

    final idle = await sizeOf(loading: false);
    final loading = await sizeOf(loading: true);
    expect(loading, idle);
  });

  testWidgets('langer Wert bleibt auf 60 Prozent begrenzt', (tester) async {
    const long =
        'Ein sehr langer Wert, der umbrechen muss statt die Zeile zu sprengen';
    await tester.pumpWidget(
      componentHarness(
        child: const GainerListRow(title: 'Titel', value: long),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final rowWidth = tester.getSize(find.byType(GainerListRow)).width;
    expect(
      tester.getSize(find.text(long)).width,
      lessThanOrEqualTo(rowWidth * 0.6),
    );
  });

  group('Listenzeile', () {
    testWidgets('aufklappbar: Chevron dreht sich, VoiceOver meldet den '
        'Zustand', (tester) async {
      final semantics = tester.ensureSemantics();
      Widget row({required bool expanded}) => componentHarness(
        child: GainerListRow(
          title: 'Zu Bett',
          value: '23:00',
          expanded: expanded,
          onTap: () {},
        ),
      );
      await tester.pumpWidget(row(expanded: false));
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        0,
      );
      expect(
        tester.getSemantics(find.text('Zu Bett')),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );

      await tester.pumpWidget(row(expanded: true));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        0.25,
      );
      expect(
        tester.getSemantics(find.text('Zu Bett')),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      semantics.dispose();
    });
  });
}
