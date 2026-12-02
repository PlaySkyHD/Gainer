import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pressable.dart';

/// Eine Aktion für Toolbar-Buttons; `semanticLabel` ist Pflicht, weil Icons allein nicht sprechen.
final class GainerToolbarAction {
  const GainerToolbarAction({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
}

/// Werkzeugtaste (Spec 6.2): Feld 44 × 44 mit Radius 12 und Symbol in
/// Textfarbe, für X, „…“, „+“, ⌄ und Timer. Mit „Kontrast erhöhen“ trägt
/// das Feld seine Kontur.
///
/// [compact] zeigt ein 36-pt-Feld (Radius 8) in derselben 44-pt
/// Trefferfläche, etwa „…“ im Kopf eines Panels.
class GainerToolbarButton extends StatelessWidget {
  const GainerToolbarButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.compact = false,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final action = GainerToolbarAction(
      icon: icon,
      semanticLabel: semanticLabel,
      onPressed: onPressed,
    );
    final side = compact ? GainerSizes.headerKey : GainerSizes.toolKey;
    final radius = compact ? GainerRadii.headerKey : GainerRadii.toolKey;
    return _toolKey(
      action: action,
      colors: colors,
      glyphSize: compact ? 20 : 22,
      // Taste mit eigenem Feld: Das Feld geht beim Drücken 8 % zum
      // Druckschatten und rückt 1 pt nach unten (Spec 6.1).
      face: (context, icon, pressed) => Transform.translate(
        offset: GainerPressFeedback.pressedOffset(context, pressed),
        child: Container(
          key: _faceKey,
          width: side,
          height: side,
          alignment: Alignment.center,
          decoration: _field(colors, radius, pressed: pressed),
          foregroundDecoration: _fieldBorder(colors, radius),
          child: icon,
        ),
      ),
    );
  }
}

/// Mehrere Werkzeugtasten in einem gemeinsamen Feld (Radius 12), getrennt
/// durch Haarlinien, etwa Timer und „…“ im Trainingskopf.
class GainerToolbarGroup extends StatelessWidget {
  const GainerToolbarGroup({required this.actions, super.key});

  final List<GainerToolbarAction> actions;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Container(
      key: _faceKey,
      decoration: _field(colors, GainerRadii.toolKey),
      foregroundDecoration: _fieldBorder(colors, GainerRadii.toolKey),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, action) in actions.indexed) ...[
            if (index > 0)
              Container(width: 0.5, height: 24, color: colors.separator),
            _toolKey(action: action, colors: colors, glyphSize: 22),
          ],
        ],
      ),
    );
  }
}

/// Fläche einer Werkzeugtaste, für Tests auffindbar.
const _faceKey = ValueKey('gainer-tool-key-face');

/// Feldfläche einer Werkzeugtaste, beim Druckanteil [pressed] zum
/// Druckschatten verschoben.
BoxDecoration _field(
  GainerColors colors,
  double radius, {
  double pressed = 0,
}) => BoxDecoration(
  color: GainerPressFeedback.pressedFill(
    colors.elevatedSurface,
    colors.pressShade,
    pressed,
  ),
  borderRadius: BorderRadius.circular(radius),
);

/// Kontur des Felds: normal transparent, mit „Kontrast erhöhen“ sichtbar.
/// Sie liegt über der Fläche und ändert die Größe nicht.
BoxDecoration _fieldBorder(GainerColors colors, double radius) => BoxDecoration(
  border: Border.all(color: colors.fieldBorder),
  borderRadius: BorderRadius.circular(radius),
);

/// Werkzeugtaste mit Druckeffekt (Spec 6.1): Den Druck liefert
/// [GainerKeyPress], die Geste verarbeitet weiter der `CupertinoButton`.
/// Ohne [face] steht die Taste in einem gemeinsamen Feld
/// ([GainerToolbarGroup]); dann geht nur ihr eigenes Feldstück zum
/// Druckschatten.
Widget _toolKey({
  required GainerToolbarAction action,
  required GainerColors colors,
  required double glyphSize,
  Widget Function(BuildContext context, Widget icon, double pressed)? face,
}) {
  final enabled = action.onPressed != null;
  final icon = Icon(
    action.icon,
    size: glyphSize,
    color: enabled ? colors.accent : colors.disabledText,
  );
  return Semantics(
    button: true,
    enabled: enabled,
    label: action.semanticLabel,
    excludeSemantics: true,
    onTap: action.onPressed,
    child: GainerKeyPress(
      enabled: enabled,
      builder: (context, pressed, _) => CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(GainerSizes.toolKey),
        pressedOpacity: null,
        onPressed: action.onPressed,
        child:
            face?.call(context, icon, pressed) ??
            GainerKeyFace(
              pressed: pressed,
              borderRadius: BorderRadius.circular(GainerRadii.toolKey),
              child: SizedBox.square(
                dimension: GainerSizes.toolKey,
                child: Center(child: icon),
              ),
            ),
      ),
    ),
  );
}
