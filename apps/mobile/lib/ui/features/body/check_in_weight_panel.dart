import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'check_in_scale.dart';

/// Trennzeichen, vor denen Ziffer und Zeichen in Mono zusammenrücken.
const _separators = {',', '.', ':'};

/// Ziffer vor `,`, `.` oder `:` und das Zeichen selbst bekommen [spacing]
/// (Spec 4.3, Punkt 6), damit das Komma in Geist Mono nicht in einer
/// eigenen Zelle steht („82 ,4“). Wie in `GainerReadout`.
TextSpan kernedReadoutSpan(String text, double spacing, {TextStyle? style}) {
  bool kerned(int index) {
    final next = index + 1 < text.length ? text[index + 1] : '';
    return _separators.contains(text[index]) || _separators.contains(next);
  }

  final spans = <TextSpan>[];
  final buffer = StringBuffer();
  bool? current;
  void flush() {
    if (buffer.isEmpty) return;
    spans.add(
      TextSpan(
        text: buffer.toString(),
        style: current! ? TextStyle(letterSpacing: spacing) : null,
      ),
    );
    buffer.clear();
  }

  for (var i = 0; i < text.length; i++) {
    final next = kerned(i);
    if (current != null && current != next) flush();
    current = next;
    buffer.write(text[i]);
  }
  flush();
  return TextSpan(style: style, children: spans);
}

/// Laufweite der Trennzeichen bei [style] in [context]: −0,16 × skalierte
/// Schriftgröße. Flutter skaliert `letterSpacing` nicht mit.
double readoutKerning(BuildContext context, TextStyle style) =>
    MediaQuery.textScalerOf(context).scale(style.fontSize ?? 17) *
    GainerReadout.separatorKerning;

/// Eingabe einer Anzeige: setzt den Text mit dem Trennzeichen-Kerning der
/// Anzeigen, damit „82,4“ im Feld genauso steht wie in einer Anzeige.
class ReadoutTextEditingController extends TextEditingController {
  ReadoutTextEditingController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    // Eine laufende Komposition (Diktat, IME) zeigt das System selbst an.
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    return kernedReadoutSpan(
      text,
      readoutKerning(context, style ?? GainerTypography.readoutHero),
      style: style,
    );
  }
}

/// Gewichtsfeld des Check-ins als Anzeige (Spec 9.2): 84 pt hoch, Radius 10,
/// Feldfläche mit 2-pt-Fokusrand. Die Eingabe steht in Geist Mono 64 pt
/// (bis 1,3 gekappt), die Einheit folgt direkt auf die Zahl. Leer steht der
/// Vorwert als Platzhalter in 400 und Platzhalterfarbe, ohne Vorwert
/// „Eintragen“. VoiceOver liest „Gewicht in Kilogramm“ mit dem Vorwert als
/// Hinweis.
class CheckInWeightField extends StatefulWidget {
  const CheckInWeightField({
    required this.controller,
    required this.focusNode,
    required this.unit,
    required this.spokenUnit,
    this.placeholder,
    this.fieldKey,
    this.enabled = true,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// „kg“ oder „lbs“.
  final String unit;

  /// „Kilogramm“ oder „Pfund“.
  final String spokenUnit;

  /// Vorwert ohne Einheit, etwa „82,5“; `null` zeigt „Eintragen“.
  final String? placeholder;

  /// Schlüssel des Eingabefelds, damit Tests es direkt finden.
  final Key? fieldKey;
  final bool enabled;

  /// Höhe des Felds bei Textgröße 1.
  static const double height = 84;

  /// Höchste Textskalierung von Zahl und Einheit (wie `GainerReadout`).
  static const double maxTextScale = GainerReadout.maxTextScale;

  @override
  State<CheckInWeightField> createState() => _CheckInWeightFieldState();
}

class _CheckInWeightFieldState extends State<CheckInWeightField> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_changed);
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(CheckInWeightField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_changed);
      widget.focusNode.addListener(_changed);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_changed);
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Rand innen links und rechts.
  static const double _inset = GainerSpacing.m;

  /// Platz, den das Feld am Ende für den Cursor freihält.
  static const double _caretRoom = 4;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.readoutField);
    final focused = widget.focusNode.hasFocus;
    final style = GainerTypography.readoutHero.copyWith(
      color: widget.enabled ? colors.primaryText : colors.disabledText,
    );
    final unitStyle = GainerTypography.unit(GainerTypography.readoutHero)
        .copyWith(color: colors.secondaryText);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: CheckInWeightField.maxTextScale,
      child: GestureDetector(
        // Ein Tipp irgendwo ins Feld setzt den Cursor, nicht nur auf die Zahl.
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.focusNode.requestFocus : null,
        child: GainerFieldFrame(
          focused: focused,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: CheckInWeightField.height,
            ),
            padding: const EdgeInsets.symmetric(horizontal: _inset),
            decoration: BoxDecoration(
              color: colors.elevatedSurface,
              borderRadius: radius,
            ),
            alignment: Alignment.centerLeft,
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _line(context, colors, style, unitStyle, constraints),
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(
    BuildContext context,
    GainerColors colors,
    TextStyle style,
    TextStyle unitStyle,
    BoxConstraints constraints,
  ) {
    final text = widget.controller.text;
    final scaler = MediaQuery.textScalerOf(context);
    final unitWidth = _measure(
      TextSpan(text: widget.unit, style: unitStyle),
      scaler,
    );
    final unitGap = scaler.scale(style.fontSize ?? 64) * 0.12;
    final room = math.max(
      _caretRoom,
      constraints.maxWidth - unitWidth - unitGap,
    );
    // Das Feld ist so breit wie die Zahl, damit die Einheit direkt folgt;
    // längere Eingaben scrollen im Feld.
    final textWidth = text.isEmpty
        ? 0.0
        : _measure(
            kernedReadoutSpan(
              text,
              readoutKerning(context, style),
              style: style,
            ),
            scaler,
          );
    final fieldWidth = math.min(room, textWidth + _caretRoom);
    final spoken = 'Gewicht in ${widget.spokenUnit}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        SizedBox(
          width: fieldWidth,
          child: Semantics(
            label: spoken,
            hint: switch (widget.placeholder) {
              final value? when text.isEmpty => 'zuletzt $value',
              _ => null,
            },
            child: CupertinoTextField(
              key: widget.fieldKey,
              controller: widget.controller,
              focusNode: widget.focusNode,
              enabled: widget.enabled,
              decoration: null,
              padding: EdgeInsets.zero,
              style: style,
              cursorColor: colors.primaryText,
              cursorWidth: 2,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              scrollPadding: const EdgeInsets.all(GainerSpacing.l),
            ),
          ),
        ),
        if (text.isEmpty) Flexible(child: _placeholder(context, colors, style)),
        SizedBox(width: unitGap),
        ExcludeSemantics(
          child: Text(widget.unit, style: unitStyle, softWrap: false),
        ),
      ],
    );
  }

  /// Vorwert als Platzhalter („82,5“ in 400) oder „Eintragen“.
  Widget _placeholder(
    BuildContext context,
    GainerColors colors,
    TextStyle style,
  ) {
    final value = widget.placeholder;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: value == null
            ? Text(
                'Eintragen',
                key: const ValueKey('body-checkin-weight-placeholder'),
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: GainerTypography.titleMedium.copyWith(
                  color: colors.placeholderText,
                  fontWeight: FontWeight.w400,
                ),
              )
            : Text.rich(
                kernedReadoutSpan(value, readoutKerning(context, style)),
                key: const ValueKey('body-checkin-weight-placeholder'),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: style.copyWith(
                  fontWeight: FontWeight.w400,
                  color: colors.placeholderText,
                ),
              ),
      ),
    );
  }

  static double _measure(TextSpan span, TextScaler scaler) {
    final painter = TextPainter(
      text: span,
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
  }
}

/// Tippfehler-Rückfrage unter der Waagen-Skala (Spec 9.2): Hinweis in
/// Warnfarbe mit Warnsymbol, darunter zwei tonale Tasten. „82,4 kg
/// meinen?“ übernimmt nur ins Feld, „824 kg ist richtig“ bestätigt und
/// sichert. Ohne passende Kommaverschiebung steht nur die Bestätigung.
class CheckInOutlierHint extends StatelessWidget {
  const CheckInOutlierHint({
    required this.message,
    required this.suggestion,
    required this.confirmLabel,
    required this.onSuggest,
    required this.onConfirm,
    super.key,
  });

  final String message;

  /// „82,4 kg meinen?“; null, wenn keine Kommaverschiebung passt.
  final String? suggestion;
  final String confirmLabel;
  final VoidCallback? onSuggest;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerWarningText(
          message,
          style: GainerTypography.label.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: GainerSpacing.s),
        // Untereinander und gleich breit: zwei gleichwertige Wege, beide als
        // Taste mit Fläche (Spec 3.4).
        if (suggestion case final label?) ...[
          GainerPillButton(
            key: const ValueKey('body-checkin-outlier-fix'),
            label: label,
            variant: GainerPillVariant.tonal,
            expand: true,
            onPressed: onSuggest,
          ),
          const SizedBox(height: GainerSpacing.xs),
        ],
        GainerPillButton(
          key: const ValueKey('body-checkin-outlier-confirm'),
          label: confirmLabel,
          variant: GainerPillVariant.tonal,
          expand: true,
          onPressed: onConfirm,
        ),
      ],
    );
  }
}

/// Panel „Gewicht“ im Check-in (Spec 9.2): Kennung mit dem jüngsten Vorwert
/// rechts („zuletzt 82,5 kg · gestern“), darunter das Anzeigefeld, ein
/// Feldfehler, die Waagen-Skala und die Ausreißer-Rückfrage.
class CheckInWeightPanel extends StatelessWidget {
  const CheckInWeightPanel({
    required this.field,
    required this.value,
    required this.reference,
    this.referenceLabel,
    this.error,
    this.outlier,
    this.footer,
    super.key,
  });

  /// Das Anzeigefeld ([CheckInWeightField]).
  final Widget field;

  /// Eingabe und Vorwert in der Kontoeinheit für die Skala.
  final double? value;
  final double? reference;

  /// „zuletzt 82,5 kg · gestern“; `null` ohne Vorwert.
  final String? referenceLabel;

  /// Feldfehler, etwa „Gewicht ist erforderlich.“.
  final Widget? error;

  /// Ausreißer-Rückfrage unter der Skala.
  final Widget? outlier;

  /// Herkunft, etwa „Gewicht aus Apple Health“.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerCard(
          key: const ValueKey('body-checkin-weight-panel'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _header(context, colors),
              const SizedBox(height: GainerSpacing.xs),
              field,
              if (error case final widget?) ...[
                const SizedBox(height: GainerSpacing.xs),
                widget,
              ],
              const SizedBox(height: GainerSpacing.xs),
              CheckInScale(value: value, reference: reference),
              if (outlier case final widget?) ...[
                const SizedBox(height: GainerSpacing.s),
                widget,
              ],
            ],
          ),
        ),
        if (footer case final text?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              0,
            ),
            child: Text(
              text,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
      ],
    );
  }

  /// „GEWICHT“ links, der Vorwert rechts; bei großer Schrift bricht der
  /// Vorwert um, statt die Kennung zu verdrängen.
  Widget _header(BuildContext context, GainerColors colors) {
    final label = referenceLabel;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        const GainerKennung('Gewicht'),
        if (label != null) ...[
          const SizedBox(width: GainerSpacing.s),
          Expanded(
            child: Text(
              label,
              key: const ValueKey('body-checkin-reference'),
              textAlign: TextAlign.end,
              style: GainerTypography.meta.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
