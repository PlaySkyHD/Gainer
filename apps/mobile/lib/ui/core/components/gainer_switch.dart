import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Schalter der App (Spec 6.2), Hülle um `CupertinoSwitch`. Ersetzt jeden
/// direkten `CupertinoSwitch`.
///
/// - **An** ist eine Umkehrung: Spur in Textfarbe (`accent`), Knopf in
///   `onAccent`. Dunkel Papierspur mit Graphitknopf, hell Tintenspur mit
///   Papierknopf.
/// - **Aus**: Feldspur (`elevatedSurface`) mit Knopf in Steuerfarbe; mit
///   „Kontrast erhöhen“ zusätzlich 1 px `fieldBorder` um die Spur.
/// - **Kein Signal:** Ein Schalter ist Auswahl, keine Aktion.
/// - Die iOS-„Ein/Aus-Beschriftungen“ stehen in `onAccent` bzw.
///   `secondaryText`.
class GainerSwitch extends StatelessWidget {
  const GainerSwitch({required this.value, required this.onChanged, super.key});

  final bool value;

  /// `null` zeigt den Schalter deaktiviert.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return CupertinoSwitch(
      value: value,
      onChanged: onChanged,
      activeTrackColor: colors.accent,
      thumbColor: colors.onAccent,
      inactiveTrackColor: colors.elevatedSurface,
      inactiveThumbColor: colors.control,
      // Nur die Feldspur (aus) trägt eine Kontur: normal transparent, mit
      // „Kontrast erhöhen“ die Feldkontur.
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? null : colors.fieldBorder,
      ),
      trackOutlineWidth: const WidgetStatePropertyAll(1),
      onLabelColor: colors.onAccent,
      offLabelColor: colors.secondaryText,
    );
  }
}
