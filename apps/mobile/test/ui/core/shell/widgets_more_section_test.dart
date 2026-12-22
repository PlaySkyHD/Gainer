import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/native/today_widget_publisher.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/shell/widgets_more_section.dart';

import '../components/component_harness.dart';

/// Wie der echte Publisher: Scheitert das Schreiben, gilt wieder die alte
/// Wahl (geprüft in `today_widget_publisher_test.dart`).
class _Publisher implements TodayWidgetPublisher {
  bool fails = false;

  @override
  final ValueNotifier<bool> valuesVisible = ValueNotifier(true);

  @override
  Future<void> setValuesVisible(bool visible) async {
    final before = valuesVisible.value;
    valuesVisible.value = visible;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (!fails) return;
    valuesVisible.value = before;
    throw StateError('App Group nicht erreichbar');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  bool shown(WidgetTester tester) =>
      tester.widget<GainerSwitch>(find.byType(GainerSwitch)).value;

  testWidgets('scheitert das Umschalten, springt der Schalter zurück und der '
      'Fehler steht darunter', (tester) async {
    // Schmalstes iPhone mit doppelter Textgröße.
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final publisher = _Publisher()..fails = true;
    await tester.pumpWidget(
      componentHarness(
        textScale: 2,
        child: SingleChildScrollView(
          child: WidgetsMoreSection(publisher: publisher),
        ),
      ),
    );

    await tester.tap(find.byType(GainerSwitch));
    await tester.pump();
    expect(shown(tester), isFalse, reason: 'wirkt sofort');
    await tester.pumpAndSettle();
    expect(shown(tester), isTrue);
    expect(find.byType(GainerErrorText), findsOneWidget);
    expect(tester.takeException(), isNull);

    publisher.fails = false;
    await tester.tap(find.byType(GainerSwitch));
    await tester.pumpAndSettle();
    expect(shown(tester), isFalse);
    expect(find.byType(GainerErrorText), findsNothing);
  });
}
