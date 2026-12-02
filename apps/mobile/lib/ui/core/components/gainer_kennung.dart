import 'package:flutter/cupertino.dart';

import '../theme.dart';

final _letter = RegExp(r'\p{L}', unicode: true);
final _space = RegExp(r'\s+');

/// Ob [text] als Kennung taugt (Spec 4.3): höchstens zwei Wörter aus
/// Buchstaben (Zahlen, „·“, „&“ und „:“ zählen nicht), höchstens 20 Zeichen,
/// kein Zeilenumbruch. Assert, Rückfall der Abschnittsköpfe und der
/// Lint-Test nutzen diese eine Definition.
bool kennungFits(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty || trimmed.length > 20 || text.contains('\n')) {
    return false;
  }
  final words = trimmed.split(_space).where(_letter.hasMatch).length;
  return words <= 2;
}

/// Versalien einer Kennung. „ß“ wird vorher zu „SS“, weil Dart es in
/// `toUpperCase()` stehen lässt („GRÖßE“).
String kennungCase(String text) => text.replaceAll('ß', 'SS').toUpperCase();

/// Gesprochene Fassung: „Heute · Training“ liest VoiceOver als „Heute,
/// Training“.
String _spoken(String text) => text.replaceAll(' · ', ', ');

/// Kennung: kleine Beschriftung in Geist Mono und Versalien, etwa
/// „ERNÄHRUNG“ oder „SATZ 3 VON 3“ (Spec 4.3). VoiceOver liest die normale
/// Schreibung, nie buchstabenweise Versalien.
///
/// Nie Fließtext, nie die einzige Beschriftung eines Felds, nie eine Aktion.
/// Ab Textgröße 1,5 darf sie zweizeilig werden, sie kürzt nie mit „…“.
/// Abschnittsköpfe prüfen vorher mit [kennungFits] und fallen sonst auf
/// Geist zurück (`GainerSectionHeader`).
class GainerKennung extends StatelessWidget {
  const GainerKennung(
    this.text, {
    this.semanticsLabel,
    this.color,
    this.textAlign,
    super.key,
  });

  /// Text in normaler Schreibung; die Versalien setzt die Kennung selbst.
  final String text;

  /// Ersetzt die gesprochene Fassung von [text].
  final String? semanticsLabel;

  /// Standard ist `secondaryText`.
  final Color? color;

  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    assert(
      kennungFits(text),
      'Kennung „$text“ ist zu lang: höchstens zwei Wörter und 20 Zeichen '
      '(Spec 4.3).',
    );
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      label: semanticsLabel ?? _spoken(text),
      child: ExcludeSemantics(
        child: Text(
          kennungCase(text),
          textAlign: textAlign,
          style: GainerTypography.kennung.copyWith(
            color: color ?? colors.secondaryText,
          ),
        ),
      ),
    );
  }
}
