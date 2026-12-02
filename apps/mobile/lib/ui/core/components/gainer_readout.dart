import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Größen einer Anzeige (Spec 4.2).
enum GainerReadoutSize {
  /// 64 pt: Gewicht im Check-in, Countdown im Pausentimer.
  hero,

  /// 44 pt: kcal übrig, Gewicht auf der Karte, Restpause.
  xl,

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
/// - `hero`, `xl` und `m` wachsen höchstens auf das 1,3-Fache, die Einheit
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

  /// Laufweite von Ziffer und Trennzeichen je pt skalierter Schriftgröße.
  static const separatorKerning = -0.16;

  /// Höchste Textskalierung für `hero`, `xl` und `m`.
  static const maxTextScale = 1.3;

  /// Überblendung bei einem neuen Wert.
  static const switchDuration = Duration(milliseconds: 120);

  static const _separators = {',', '.', ':'};

  /// Schriftrolle einer Größe.
  static TextStyle styleOf(GainerReadoutSize size) => switch (size) {
    GainerReadoutSize.hero => GainerTypography.readoutHero,
    GainerReadoutSize.xl => GainerTypography.readoutXL,
    GainerReadoutSize.m => GainerTypography.readoutM,
    GainerReadoutSize.s => GainerTypography.readoutS,
  };

  bool get _capped => size != GainerReadoutSize.s;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final base = styleOf(size);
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
      builder: (context) {
        final scaled = MediaQuery.textScalerOf(context)
            .scale(base.fontSize ?? 17);
        final number = Text.rich(
          _kerned(value, scaled * separatorKerning),
          key: ValueKey(value),
          style: numberStyle,
          softWrap: false,
        );
        final animated =
            animate && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
        return Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: switch (align) {
            TextAlign.center => MainAxisAlignment.center,
            TextAlign.right || TextAlign.end => MainAxisAlignment.end,
            _ => MainAxisAlignment.start,
          },
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            if (animated)
              AnimatedSwitcher(
                duration: switchDuration,
                layoutBuilder: (current, previous) => Stack(
                  alignment: switch (align) {
                    TextAlign.center => Alignment.center,
                    TextAlign.right ||
                    TextAlign.end => AlignmentDirectional.centerEnd,
                    _ => AlignmentDirectional.centerStart,
                  },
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
      },
    );
    return Semantics(
      container: true,
      label: semanticsLabel,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: switch (align) {
          TextAlign.center => Alignment.center,
          TextAlign.right || TextAlign.end => AlignmentDirectional.centerEnd,
          _ => AlignmentDirectional.centerStart,
        },
        child: _capped
            ? MediaQuery.withClampedTextScaling(
                maxScaleFactor: maxTextScale,
                child: readout,
              )
            : readout,
      ),
    );
  }

  /// Teilt [text] in Abschnitte: Ziffer vor einem Trennzeichen und das
  /// Zeichen selbst bekommen [spacing], der Rest nicht.
  static TextSpan _kerned(String text, double spacing) {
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
      final char = text[i];
      final next = i + 1 < text.length ? text[i + 1] : '';
      final kerned = _separators.contains(char) || _separators.contains(next);
      if (current != null && current != kerned) flush();
      current = kerned;
      buffer.write(char);
    }
    flush();
    return TextSpan(children: spans);
  }
}
