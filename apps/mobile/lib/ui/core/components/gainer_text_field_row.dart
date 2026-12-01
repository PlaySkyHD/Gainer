import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Formularzeile für gruppierte Karten: Beschriftung links, Eingabe rechts
/// ohne eigenen Rahmen, optional mit Einheit dahinter.
class GainerTextFieldRow extends StatelessWidget {
  const GainerTextFieldRow({
    required this.label,
    this.controller,
    this.placeholder,
    this.unit,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.errorText,
    this.textAlign = TextAlign.right,
    this.fieldKey,
    this.maxLines = 1,
    this.minLines = 1,
    this.focusNode,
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
  final TextAlign textAlign;

  /// Schlüssel des Eingabefelds, damit Tests es direkt finden.
  final Key? fieldKey;

  /// Mehr als eine Zeile stapelt die Beschriftung über ein wachsendes Feld,
  /// z. B. für diktierte Beschreibungen.
  final int maxLines;

  /// Mindestzahl sichtbarer Zeilen eines mehrzeiligen Felds.
  final int minLines;

  /// Fokus von außen, etwa um ein Feld beim Öffnen eines Sheets sofort
  /// tippbereit zu machen.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final error = errorText;
    // Bei sehr großer Schrift steht die Beschriftung über der Eingabe.
    final stacked =
        maxLines > 1 || MediaQuery.textScalerOf(context).scale(1) > 1.5;
    final labelText = Text(
      label,
      style: GainerTypography.body.copyWith(color: colors.primaryText),
    );
    final alignedEnd =
        !stacked &&
        (textAlign == TextAlign.right || textAlign == TextAlign.end);
    final field = CupertinoTextField.borderless(
      focusNode: focusNode,
      key: fieldKey,
      controller: controller,
      // Rechtsbündig blinkt der Cursor am rechten Rand des leeren Felds und
      // läge sonst über dem letzten Zeichen des Platzhalters. Ein geschütztes
      // Leerzeichen hält Abstand; ein normales ignoriert der Zeilenumbruch.
      placeholder: switch (placeholder) {
        final text? when alignedEnd => '$text\u00A0',
        final text => text,
      },
      keyboardType:
          keyboardType ?? (maxLines > 1 ? TextInputType.multiline : null),
      minLines: minLines,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      textAlign: stacked ? TextAlign.start : textAlign,
      padding: const EdgeInsets.symmetric(vertical: 6),
      style: GainerTypography.body.copyWith(color: colors.primaryText),
      placeholderStyle: GainerTypography.body.copyWith(
        color: colors.placeholderText,
      ),
      // Die Einheit gehört zum Feld und steht immer am rechten Rand.
      suffix: switch (unit) {
        final suffix? => Padding(
          padding: const EdgeInsets.only(left: GainerSpacing.xxs),
          child: Text(
            suffix,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
        ),
        null => null,
      },
    );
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
            field,
          ] else
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              // Die Beschriftung nimmt höchstens die halbe Breite, die Eingabe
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
              padding: const EdgeInsets.only(bottom: GainerSpacing.xxs),
              child: Text(
                error,
                style: GainerTypography.label.copyWith(
                  color: colors.destructive,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
