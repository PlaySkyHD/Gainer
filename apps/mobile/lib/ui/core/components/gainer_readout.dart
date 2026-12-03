import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Größen einer Anzeige (Spec 4.2).
enum GainerReadoutSize {
  /// 64 pt: Gewicht im Check-in, Countdown im Pausentimer.
  hero,

  /// 44 pt: kcal übrig, Gewicht auf der Karte, Restpause.
  xl,

  /// 36 pt: Leitzahl im Kalorienbogen.
  l,

  /// 22 pt: eingetragene Satzwerte, Kacheln.
  m,

  /// 17 pt: „1.264 kcal gegessen“; skaliert voll mit der Textgröße.
  s,
}

/// Anzeige einer Leitzahl in Geist Mono mit fester Ziffernbreite und
/// Einheit auf der Grundlinie (Spec 4.3, 6.1). [value] ist schon deutsch
/// formatiert („82,4“, „1.136“, „1:24“).
///
/// - Ziffer vor `,`, `.` und `:` und das Zeichen selbst rücken zusammen, sonst
///   stünde das Trennzeichen in einer ganzen Mono-Zelle („82 ,4“).
/// - `hero`, `xl`, `l` und `m` wachsen höchstens auf das 1,3-Fache, die Einheit
///   mit; `s` skaliert voll.
/// - VoiceOver liest [semanticsLabel] als ein Element („82,4 Kilogramm“).
/// - Ein neuer Wert blendet in 120 ms über, ohne Hochzählen. Timer, die jede
///   Sekunde wechseln, setzen [animate] auf false.
class GainerReadout extends StatelessWidget {
  const GainerReadout({
    required this.value,
    required this.size,
    required this.semanticsLabel,
    this.unit,
    this.placeholder = false,
    this.color,
    this.align = TextAlign.start,
    this.animate = true,
    this.fontSize,
    super.key,
  });

  final String value;

  /// Einheit wie „kg“ oder „kcal“, immer klein (SI).
  final String? unit;
  final GainerReadoutSize size;

  /// Zahl mit ausgeschriebener Einheit, etwa „82,4 Kilogramm“.
  final String semanticsLabel;

  /// Vorwert statt Eingabe: Gewicht 400 in `placeholderText`.
  final bool placeholder;

  /// Farbe von Zahl und Einheit, etwa `warning` über dem Ziel. Ohne Angabe
  /// steht die Zahl in `primaryText`, die Einheit in `secondaryText`.
  final Color? color;

  /// Lage in einer breiteren Fläche.
  final TextAlign align;

  /// false für Timer: Der neue Wert steht sofort da.
  final bool animate;

  /// Eigene Schriftgröße statt der von [size], etwa 96 pt für den Puls im
  /// Cardio. Kappung und Einheit (40 %) folgen weiter [size].
  final double? fontSize;

  /// Laufweite von Ziffer und Trennzeichen je pt skalierter Schriftgröße.
  static const separatorKerning = -0.16;

  /// Höchste Textskalierung für `hero`, `xl`, `l` und `m`.
  static const maxTextScale = 1.3;

  /// Überblendung bei einem neuen Wert.
  static const switchDuration = Duration(milliseconds: 120);

  static const _separators = {',', '.', ':'};

  /// Schriftrolle einer Größe.
  static TextStyle styleOf(GainerReadoutSize size) => switch (size) {
    GainerReadoutSize.hero => GainerTypography.readoutHero,
    GainerReadoutSize.xl => GainerTypography.readoutXL,
    GainerReadoutSize.l => GainerTypography.readoutL,
    GainerReadoutSize.m => GainerTypography.readoutM,
    GainerReadoutSize.s => GainerTypography.readoutS,
  };

  bool get _capped => size != GainerReadoutSize.s;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final base = styleOf(size).copyWith(fontSize: fontSize);
    final numberStyle = base.copyWith(
      fontWeight: placeholder ? FontWeight.w400 : null,
      color:
          color ?? (placeholder ? colors.placeholderText : colors.primaryText),
    );
    final unitStyle = GainerTypography.unit(base)
        .copyWith(color: color ?? colors.secondaryText);
    // Kerning und Abstand aus der gekappten Skalierung: Flutter skaliert
    // `letterSpacing` nicht mit der Textgröße.
    final readout = Builder(
      builder: (context) => _scaledReadout(
        context,
        base: base,
        numberStyle: numberStyle,
        unitStyle: unitStyle,
      ),
    );
    return Semantics(
      container: true,
      label: semanticsLabel,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: _alignmentOf(align),
        child: _capped
            ? MediaQuery.withClampedTextScaling(
                maxScaleFactor: maxTextScale,
                child: readout,
              )
            : readout,
      ),
    );
  }

  /// Zahl und Einheit in der Skalierung von [context], also unter der
  /// Kappung.
  Widget _scaledReadout(
    BuildContext context, {
    required TextStyle base,
    required TextStyle numberStyle,
    required TextStyle unitStyle,
  }) {
    final scaled = MediaQuery.textScalerOf(context).scale(base.fontSize ?? 17);
    final spacing = scaled * separatorKerning;
    final text = Text.rich(
      kernedSpan(value, spacing),
      style: numberStyle,
      softWrap: false,
    );
    // Beginnt die Zeile mit einem gekernten Zeichen („1:24“), rückt der Text
    // um die halbe Laufweite vor seinen Anfang; zurückschieben, damit die
    // Ziffern bündig mit anderen Anzeigen stehen.
    final number = KeyedSubtree(
      key: ValueKey(value),
      child: _isKerned(value, 0)
          ? Transform.translate(offset: Offset(-spacing / 2, 0), child: text)
          : text,
    );
    final animated =
        animate && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: _mainAxisOf(align),
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (animated)
          AnimatedSwitcher(
            duration: switchDuration,
            layoutBuilder: (current, previous) => Stack(
              alignment: _alignmentOf(align),
              children: [...previous, ?current],
            ),
            child: number,
          )
        else
          number,
        if (unit case final unit?) ...[
          SizedBox(width: scaled * 0.2),
          Text(unit, style: unitStyle, softWrap: false),
        ],
      ],
    );
  }

  /// Lage der Zeile für [align].
  static MainAxisAlignment _mainAxisOf(TextAlign align) => switch (align) {
    TextAlign.center => MainAxisAlignment.center,
    TextAlign.right || TextAlign.end => MainAxisAlignment.end,
    _ => MainAxisAlignment.start,
  };

  /// Lage in einer breiteren Fläche für [align].
  static AlignmentGeometry _alignmentOf(TextAlign align) => switch (align) {
    TextAlign.center => Alignment.center,
    TextAlign.right || TextAlign.end => AlignmentDirectional.centerEnd,
    _ => AlignmentDirectional.centerStart,
  };

  /// Laufweite der Trennzeichen für eine eigene Anzeige in [style]:
  /// −0,16 × skalierte Schriftgröße. Flutter skaliert `letterSpacing` nicht
  /// mit der Textgröße.
  static double kerningFor(BuildContext context, TextStyle style) =>
      MediaQuery.textScalerOf(context).scale(style.fontSize ?? 17) *
      separatorKerning;

  /// Teilt [text] in Abschnitte: Ziffer vor einem Trennzeichen und das
  /// Zeichen selbst bekommen [spacing], der Rest nicht (Spec 4.3, Punkt 6).
  /// Für eigene Anzeigen und Eingaben, die wie [GainerReadout] stehen.
  static TextSpan kernedSpan(String text, double spacing, {TextStyle? style}) {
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
      final kerned = _isKerned(text, i);
      if (current != null && current != kerned) flush();
      current = kerned;
      buffer.write(text[i]);
    }
    flush();
    return TextSpan(style: style, children: spans);
  }

  /// Ob das Zeichen an [index] ein Trennzeichen ist oder davor steht.
  static bool _isKerned(String text, int index) {
    if (index >= text.length) return false;
    final next = index + 1 < text.length ? text[index + 1] : '';
    return _separators.contains(text[index]) || _separators.contains(next);
  }
}

/// Eingabe einer Anzeige: setzt den Text mit dem Trennzeichen-Kerning von
/// [GainerReadout], damit „82,4“ im Feld genauso steht wie in einer Anzeige.
class GainerReadoutTextController extends TextEditingController {
  GainerReadoutTextController({super.text});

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
    return GainerReadout.kernedSpan(
      text,
      GainerReadout.kerningFor(context, style ?? GainerTypography.readoutHero),
      style: style,
    );
  }
}
