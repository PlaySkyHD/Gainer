/// Signal-Zählung (Spec 12.1, Punkt 4): Jeder Haupt-Screen zeigt im
/// Standardzustand höchstens vier Signalgruppen und höchstens eine
/// Signaltaste.
///
/// Skalen und Segmentbalken zeichnen im `CustomPaint`, deshalb zählt die
/// Hilfe keine Farben, sondern Markierungen: Jede Signalfläche steckt in
/// einer `GainerSignalSurface`. Gezählt werden nur Flächen, deren Rechteck
/// im sichtbaren Bild liegt; Listen bauen per `cacheExtent` auch Elemente
/// außerhalb. Flächen mit gleichem `group` zählen einmal.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

/// Ergebnis von [countSignalSurfaces].
final class SignalBudget {
  const SignalBudget(this.groupsByKind);

  /// Signalgruppen je Art. Eine Gruppe ist eine Fläche ohne `group` oder
  /// alle sichtbaren Flächen mit demselben `group`.
  final Map<GainerSignalKind, int> groupsByKind;

  /// Alle Signalgruppen auf dem Bild.
  int get groups => groupsByKind.values.fold(0, (sum, count) => sum + count);

  /// Signaltasten (`GainerSignalKind.key`), etwa die gefüllte Hauptaktion.
  int get keys => groupsByKind[GainerSignalKind.key] ?? 0;

  /// Laufender Fortschritt: Leitskala, Pausenbalken.
  int get progress => groupsByKind[GainerSignalKind.progress] ?? 0;

  /// Was gerade läuft: aktueller Satz, erledigte Haken, Bestätigung.
  int get running => groupsByKind[GainerSignalKind.running] ?? 0;

  @override
  String toString() =>
      'SignalBudget($groups Gruppen: $keys Tasten, $progress Fortschritt, '
      '$running laufend)';
}

/// Zählt die sichtbaren Signalgruppen im aktuellen Bild.
///
/// Sichtbar heißt: Das Rechteck der Fläche überschneidet das Bild der
/// Testansicht mit positiver Fläche, und die Fläche liegt nicht in einem
/// versteckten `Offstage` (etwa eine verdeckte Route).
SignalBudget countSignalSurfaces(WidgetTester tester) {
  final view = tester.view;
  final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
  final groups = <Object, GainerSignalKind>{};
  var ungrouped = 0;
  final counts = <GainerSignalKind, int>{};
  for (final element in find.byType(GainerSignalSurface).evaluate()) {
    final surface = element.widget as GainerSignalSurface;
    final box = element.renderObject;
    if (box is! RenderBox || !box.hasSize || !box.attached) continue;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final visible = rect.intersect(screen);
    if (visible.width <= 0 || visible.height <= 0) continue;
    final group = surface.group;
    if (group == null) {
      ungrouped++;
      counts.update(surface.kind, (count) => count + 1, ifAbsent: () => 1);
      continue;
    }
    if (groups.containsKey(group)) continue;
    groups[group] = surface.kind;
    counts.update(surface.kind, (count) => count + 1, ifAbsent: () => 1);
  }
  assert(ungrouped + groups.length == counts.values.fold(0, (a, b) => a + b));
  return SignalBudget(Map.unmodifiable(counts));
}

/// Eingeschaltete Glow-Flächen (`GainerGlow` mit `enabled`). Ausgeschaltete
/// stehen nur für einen stabilen Baum da und zählen nicht (#816).
final Finder enabledGlows = find.byWidgetPredicate(
  (widget) => widget is GainerGlow && widget.enabled,
  description: 'eingeschalteter GainerGlow',
);

/// Zählt die sichtbaren Glow-Flächen (`GainerGlow`) im aktuellen Bild
/// (R5 C.5): höchstens eine je Screen. Gezählt wird die eingeschaltete
/// Markierung, auch in Welten ohne Glow, damit die Regel in Graphit und
/// Mitternacht gleich gilt.
int countGlows(WidgetTester tester) {
  final view = tester.view;
  final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
  var count = 0;
  for (final element in enabledGlows.evaluate()) {
    final box = element.renderObject;
    if (box is! RenderBox || !box.hasSize || !box.attached) continue;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final visible = rect.intersect(screen);
    if (visible.width > 0 && visible.height > 0) count++;
  }
  return count;
}

/// Prüft das Signal-Budget eines Haupt-Screens: höchstens [maxGroups]
/// Signalgruppen und höchstens [maxKeys] Signaltasten.
void expectSignalBudget(
  WidgetTester tester, {
  int maxGroups = 4,
  int maxKeys = 1,
  String? reason,
}) {
  final budget = countSignalSurfaces(tester);
  expect(
    budget.groups,
    lessThanOrEqualTo(maxGroups),
    reason: '${reason ?? 'Signalgruppen'}: $budget',
  );
  expect(
    budget.keys,
    lessThanOrEqualTo(maxKeys),
    reason: '${reason ?? 'Signaltasten'}: $budget',
  );
}
