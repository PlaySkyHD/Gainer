import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Länge eines Texts, wie der Server sie prüft: UTF-16-Einheiten nach Trim.
/// Ein Emoji zählt meist doppelt. Für Servergrenzen statt `maxLength`, das
/// Grapheme zählt und Eingefügtes still kürzt.
int serverTextLength(String text) => text.trim().length;

/// Längenhinweis unter einem Textfeld mit Servergrenze. Unter 80 % von
/// [limit] unsichtbar, ab 80 % „245 / 300“, darüber rot „312 / 300, bitte
/// kürzen“. Nur ein Hinweis; die Sperre der Aktion setzt der Aufrufer mit
/// [isOverLimit].
class GainerLengthHint extends StatelessWidget {
  const GainerLengthHint({super.key, required this.count, required this.limit});

  /// Länge nach [serverTextLength].
  final int count;
  final int limit;

  /// Ob der Text zu lang zum Senden ist.
  static bool isOverLimit(int count, int limit) => count > limit;

  @override
  Widget build(BuildContext context) {
    // Ganzzahlig: count / limit >= 0,8.
    if (count * 5 < limit * 4) return const SizedBox.shrink();
    final colors = GainerDesign.colorsOf(context);
    final tooLong = isOverLimit(count, limit);
    // Eigener Knoten, damit VoiceOver den Hinweis nicht mit der folgenden
    // Taste zu einem Element zusammenzieht.
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.only(top: GainerSpacing.xs),
        child: Text(
          tooLong ? '$count / $limit, bitte kürzen' : '$count / $limit',
          textAlign: TextAlign.end,
          semanticsLabel: tooLong
              ? '$count von $limit Zeichen, bitte kürzen'
              : '$count von $limit Zeichen',
          style: GainerTypography.caption.copyWith(
            color: tooLong ? colors.destructive : colors.secondaryText,
          ),
        ),
      ),
    );
  }
}
