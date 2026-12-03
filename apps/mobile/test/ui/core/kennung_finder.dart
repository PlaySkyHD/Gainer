/// Testhelfer für Kennungen (Spec 6.2). Eine Kennung steht in Versalien auf
/// dem Bildschirm („KENNZAHLEN“), `find.text('Kennzahlen')` findet sie also
/// nicht mehr. [findKennung] sucht mit der normalen Schreibung.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

/// Findet eine Kennung über ihren Text in normaler Schreibung oder über ihr
/// Semantik-Label, auch ohne eingeschaltete Semantik:
///
/// - `GainerKennung` mit diesem Text oder Semantik-Label
/// - ein `Text` mit den Versalien (`kennungCase(text)`) außerhalb einer
///   `GainerKennung`
/// - ein Abschnittstitel (`GainerSectionTitle`, auch in
///   `GainerSectionHeader` und `GainerGroupedSection`): seit R5 (D.3) immer
///   Geist in normaler Schreibung
/// - ein Panelkopf (`GainerPanelHeader`), der auf Geist zurückgefallen ist,
///   weil der Text die Kennungsregel nicht erfüllt
Finder findKennung(String text) {
  final upper = kennungCase(text);
  return find.byElementPredicate((element) {
    final widget = element.widget;
    if (widget is GainerKennung) {
      return widget.text == text || widget.semanticsLabel == text;
    }
    if (widget is! Text) return false;
    if (element.findAncestorWidgetOfExactType<GainerKennung>() != null) {
      return false;
    }
    final data = widget.data;
    if (data == upper) return true;
    if (data != text) return false;
    return element.findAncestorWidgetOfExactType<GainerSectionTitle>() !=
            null ||
        (!kennungFits(text) &&
            element.findAncestorWidgetOfExactType<GainerPanelHeader>() != null);
  }, description: 'Kennung „$text“');
}
