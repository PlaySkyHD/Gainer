import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'gainer_glyphs.dart';
import 'gainer_search_field.dart';

/// Formularzeile für gruppierte Karten (Spec 6.1): Beschriftung links, rechts
/// ein Feld (`elevatedSurface`, Radius 8) mit Vorwert als Platzhalter und
/// optional mit Einheit. Fokus zeigt ein 2-pt-Rand in Textfarbe, „Kontrast
/// erhöhen“ zusätzlich 1 px Feldkontur in Ruhe. Bei sehr großer Schrift oder
/// mehrzeilig steht die Beschriftung in `meta` über dem Feld.
class GainerTextFieldRow extends StatefulWidget {
  const GainerTextFieldRow({
    required this.label,
    this.controller,
    this.placeholder,
    this.unit,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.errorText,
    this.hintText,
    this.textAlign = TextAlign.right,
    this.fieldKey,
    this.maxLines = 1,
    this.minLines = 1,
    super.key,
  });

  final String label;
  final TextEditingController? controller;
  final String? placeholder;
  final String? unit;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final String? errorText;

  /// Ruhiger Hinweis unter dem Feld, nach einem Fehlertext. VoiceOver liest
  /// ihn mit dem Eingabefeld.
  final String? hintText;
  final TextAlign textAlign;

  /// Schlüssel des Eingabefelds, damit Tests es direkt finden.
  final Key? fieldKey;

  /// Mehr als eine Zeile stapelt die Beschriftung über ein wachsendes Feld,
  /// z. B. für diktierte Beschreibungen.
  final int maxLines;

  /// Mindestzahl sichtbarer Zeilen eines mehrzeiligen Felds.
  final int minLines;

  /// Ab dieser Textgröße steht die Beschriftung über dem Feld.
  static const stackAbove = 1.5;

  @override
  State<GainerTextFieldRow> createState() => _GainerTextFieldRowState();
}

class _GainerTextFieldRowState extends State<GainerTextFieldRow> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final error = widget.errorText;
    final hint = widget.hintText;
    // Bei sehr großer Schrift steht die Beschriftung über der Eingabe.
    final stacked =
        widget.maxLines > 1 ||
        MediaQuery.textScalerOf(context).scale(1) >
            GainerTextFieldRow.stackAbove;
    final labelText = Text(
      widget.label,
      style: stacked
          ? GainerTypography.meta.copyWith(color: colors.secondaryText)
          : GainerTypography.body.copyWith(color: colors.primaryText),
    );
    final alignedEnd =
        !stacked &&
        (widget.textAlign == TextAlign.right ||
            widget.textAlign == TextAlign.end);
    final radius = BorderRadius.circular(GainerRadii.field);
    final frame = GainerFieldFrame(
      focused: _focus.hasFocus,
      borderRadius: radius,
      child: CupertinoTextField(
        focusNode: _focus,
        key: widget.fieldKey,
        controller: widget.controller,
        decoration: BoxDecoration(
          color: colors.elevatedSurface,
          borderRadius: radius,
        ),
        // Rechtsbündig blinkt der Cursor am rechten Rand des leeren Felds
        // und läge sonst über dem letzten Zeichen des Platzhalters. Ein
        // geschütztes Leerzeichen hält Abstand; ein normales ignoriert der
        // Zeilenumbruch.
        placeholder: switch (widget.placeholder) {
          final text? when alignedEnd => '$text ',
          final text => text,
        },
        keyboardType:
            widget.keyboardType ??
            (widget.maxLines > 1 ? TextInputType.multiline : null),
        minLines: widget.minLines,
        maxLines: widget.maxLines,
        inputFormatters: widget.inputFormatters,
        onChanged: widget.onChanged,
        textAlign: stacked ? TextAlign.start : widget.textAlign,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        cursorColor: colors.primaryText,
        style: GainerTypography.body.copyWith(color: colors.primaryText),
        placeholderStyle: GainerTypography.body.copyWith(
          color: colors.placeholderText,
        ),
        // Die Einheit gehört zum Feld und steht immer am rechten Rand.
        suffix: switch (widget.unit) {
          final suffix? => Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(
              suffix,
              style: GainerTypography.body.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
          null => null,
        },
      ),
    );
    // Immer im Baum, damit das Feld seinen Fokus behält, wenn der Hinweis
    // beim Tippen kommt oder geht.
    final field = Semantics(label: hint, child: frame);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: GainerSpacing.xxs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (stacked) ...[
            labelText,
            const SizedBox(height: GainerSpacing.xxs),
            field,
          ] else
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              // Die Beschriftung nimmt höchstens die halbe Breite, das Feld
              // füllt den Rest bis zum rechten Rand.
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth / 2,
                      ),
                      child: labelText,
                    ),
                    const SizedBox(width: GainerSpacing.s),
                    Expanded(child: field),
                  ],
                ),
              ),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(
                top: GainerSpacing.xxs,
                bottom: GainerSpacing.xxs,
              ),
              // Fehler in Rot mit Achteck (Spec 3.4).
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: GainerGlyphIcon(
                      GainerGlyph.error,
                      size: GainerDesign.glyph(context, 16),
                      color: colors.destructive,
                    ),
                  ),
                  const SizedBox(width: GainerSpacing.xs),
                  Expanded(
                    child: Text(
                      error,
                      style: GainerTypography.label.copyWith(
                        color: colors.destructive,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: GainerSpacing.xxs),
              child: ExcludeSemantics(
                child: Text(
                  hint,
                  style: GainerTypography.label.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
