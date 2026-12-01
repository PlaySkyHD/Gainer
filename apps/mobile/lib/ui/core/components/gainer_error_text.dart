import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_confirmation.dart';
import 'gainer_haptics.dart';

/// Fehlermeldung in Rot mit Warnsymbol, etwa unter einem Formular oder in
/// einer Karte. Erscheint sie, ändert sich der Text oder [occurrence], gibt
/// sie Fehler-Haptik und VoiceOver sagt sie einmal sofort an (nur per
/// Ansage, keine Live-Region, sonst käme sie doppelt).
class GainerErrorText extends StatefulWidget {
  const GainerErrorText(
    this.message, {
    this.haptic = true,
    this.occurrence,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final String message;

  /// false für Fehler, die nicht durch eine eigene Aktion entstehen, etwa
  /// beim Laden eines Screens.
  final bool haptic;

  /// Zähler oder Token je Auftreten. Tritt derselbe Fehler nach einem neuen
  /// Versuch wieder auf, erhöht der Screen ihn, damit Haptik und Ansage
  /// erneut kommen; ohne Wert zählt nur ein geänderter Text.
  final Object? occurrence;
  final EdgeInsetsGeometry padding;

  @override
  State<GainerErrorText> createState() => _GainerErrorTextState();
}

class _GainerErrorTextState extends State<GainerErrorText> {
  @override
  void initState() {
    super.initState();
    _report();
  }

  @override
  void didUpdateWidget(GainerErrorText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message ||
        oldWidget.occurrence != widget.occurrence) {
      _report();
    }
  }

  void _report() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.haptic) GainerHaptics.error();
      gainerAnnounce(context, widget.message, assertive: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      container: true,
      label: widget.message,
      excludeSemantics: true,
      child: Padding(
        padding: widget.padding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                CupertinoIcons.exclamationmark_circle_fill,
                size: GainerDesign.glyph(context, 18),
                color: colors.destructive,
              ),
            ),
            const SizedBox(width: GainerSpacing.xs),
            Expanded(
              child: Text(
                widget.message,
                style: GainerTypography.label.copyWith(
                  color: colors.destructive,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
