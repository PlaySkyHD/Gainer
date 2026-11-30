import 'package:flutter/widgets.dart';

/// Scrollt nach dem nächsten Frame das Widget mit [key] ins Bild, etwa ein
/// Ergebnis, das nach einer Aktion außerhalb des sichtbaren Bereichs
/// erscheint. Bei reduzierter Bewegung springt die Seite ohne Animation.
///
/// [alignmentPolicy] `keepVisibleAtStart` bzw. `keepVisibleAtEnd` scrollt nur,
/// wenn das Ziel nicht schon sichtbar ist.
void scrollIntoViewAfterFrame(
  State state,
  GlobalKey key, {
  ScrollPositionAlignmentPolicy alignmentPolicy =
      ScrollPositionAlignmentPolicy.explicit,
}) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final target = key.currentContext;
    if (!state.mounted || target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: MediaQuery.disableAnimationsOf(state.context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      alignmentPolicy: alignmentPolicy,
    );
  });
}
