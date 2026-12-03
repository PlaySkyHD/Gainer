import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_toolbar_button.dart';

/// Suchfeld mit Lupe (Spec 6.1): Feld mit Radius 8, Fokus als 2-pt-Rand in
/// Textfarbe, mit „Kontrast erhöhen“ 1 px Feldkontur. Mit [onScanBarcode]
/// steht rechts daneben eine Werkzeugtaste „Barcode scannen“.
class GainerSearchField extends StatefulWidget {
  const GainerSearchField({
    this.controller,
    this.placeholder = 'Suchen',
    this.onChanged,
    this.onSubmitted,
    this.onScanBarcode,
    this.focusNode,
    super.key,
  });

  final TextEditingController? controller;
  final String placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Öffnet den Barcode-Scanner; ohne Wert gibt es keine Werkzeugtaste.
  final VoidCallback? onScanBarcode;

  /// Fokus von außen, etwa um die Suche sofort tippbereit zu machen.
  final FocusNode? focusNode;

  @override
  State<GainerSearchField> createState() => _GainerSearchFieldState();
}

class _GainerSearchFieldState extends State<GainerSearchField> {
  FocusNode? _own;

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
  }

  @override
  void didUpdateWidget(GainerSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    (oldWidget.focusNode ?? _own)?.removeListener(_changed);
    _focus.addListener(_changed);
  }

  @override
  void dispose() {
    _focus.removeListener(_changed);
    _own?.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.field);
    final field = GainerFieldFrame(
      focused: _focus.hasFocus,
      borderRadius: radius,
      child: CupertinoSearchTextField(
        controller: widget.controller,
        focusNode: _focus,
        placeholder: widget.placeholder,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        backgroundColor: colors.elevatedSurface,
        borderRadius: radius,
        itemColor: colors.secondaryText,
        style: GainerTypography.body.copyWith(color: colors.primaryText),
        placeholderStyle: GainerTypography.body.copyWith(
          color: colors.placeholderText,
        ),
      ),
    );
    final scan = widget.onScanBarcode;
    if (scan == null) return field;
    return Row(
      children: [
        Expanded(child: field),
        const SizedBox(width: GainerSpacing.xs),
        GainerToolbarButton(
          icon: CupertinoIcons.barcode_viewfinder,
          semanticLabel: 'Barcode scannen',
          onPressed: scan,
        ),
      ],
    );
  }
}

/// Rahmen eines Felds (Spec 6.1): mit Fokus 2 pt in `primaryText` ohne
/// Schein, mit „Kontrast erhöhen“ in Ruhe 1 px `fieldBorder`, sonst keiner.
/// Liegt über dem Feld, damit sich beim Fokus nichts verschiebt.
class GainerFieldFrame extends StatelessWidget {
  const GainerFieldFrame({
    required this.focused,
    required this.child,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(GainerRadii.field),
    ),
    super.key,
  });

  final bool focused;
  final BorderRadius borderRadius;
  final Widget child;

  /// Breite des Fokusrands.
  static const focusWidth = 2.0;

  Border? _border(GainerColors colors) {
    if (focused) {
      return Border.all(color: colors.primaryText, width: focusWidth);
    }
    return colors.fieldBorder.a > 0
        ? Border.all(color: colors.fieldBorder)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final border = _border(GainerDesign.colorsOf(context));
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(border: border, borderRadius: borderRadius),
      child: child,
    );
  }
}
