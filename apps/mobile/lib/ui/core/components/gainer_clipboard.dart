import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'gainer_confirmation.dart';
import 'gainer_list_row.dart';

/// Texte der Kopier-Rückmeldung.
abstract final class GainerCopyText {
  static const copied = 'Kopiert';
  static const failed = 'Kopieren fehlgeschlagen';
  static const idle = 'Tippen zum Kopieren';
}

/// Wie lange eine Kopierzeile „Kopiert“ zeigt, bevor sie zurückspringt.
const gainerCopyStatusDuration = Duration(seconds: 2);

/// Einziger Weg in die Zwischenablage: kopiert [text] und bestätigt es über
/// [showGainerConfirmation] (Haptik, VoiceOver-Ansage und, mit [showHud],
/// eine kurze Pille „Kopiert“). Scheitert das Kopieren, meldet sie
/// „Kopieren fehlgeschlagen“. Liefert, ob kopiert wurde.
Future<bool> copyWithFeedback(
  BuildContext context,
  String text, {
  String confirmation = GainerCopyText.copied,
  bool showHud = true,
}) async {
  var copied = true;
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } catch (_) {
    copied = false;
  }
  if (!context.mounted) return copied;
  unawaited(
    showGainerConfirmation(
      context,
      copied ? confirmation : GainerCopyText.failed,
      kind: copied
          ? GainerConfirmationKind.success
          : GainerConfirmationKind.error,
      showHud: showHud,
    ),
  );
  return copied;
}

/// Zeile, die [text] beim Tippen kopiert und das Ergebnis selbst zeigt:
/// Das Symbol wird zum Haken (oder Fehler-Achteck), und „Kopiert“ bzw.
/// „Kopieren fehlgeschlagen“ steht für [gainerCopyStatusDuration] im
/// Untertitel, ohne Untertitel rechts als Wert. So verschiebt sich das Layout
/// nicht. Haptik und VoiceOver-Ansage kommen aus [copyWithFeedback].
class GainerCopyRow extends StatefulWidget {
  const GainerCopyRow({
    required this.title,
    required this.text,
    this.subtitle,
    this.semanticHint,
    this.rowKey,
    super.key,
  });

  final String title;

  /// Was kopiert wird; darf vom Titel abweichen.
  final String text;

  /// Ruhetext unter dem Titel, etwa „Tippen zum Kopieren“.
  final String? subtitle;

  /// VoiceOver-Hinweis, etwa „Adresse kopieren“.
  final String? semanticHint;

  /// Schlüssel der eigentlichen Zeile, je Screen eindeutig.
  final Key? rowKey;

  @override
  State<GainerCopyRow> createState() => _GainerCopyRowState();
}

class _GainerCopyRowState extends State<GainerCopyRow> {
  bool? _copied;
  Timer? _reset;

  Future<void> _copy() async {
    final copied = await copyWithFeedback(context, widget.text, showHud: false);
    if (!mounted) return;
    setState(() => _copied = copied);
    _reset?.cancel();
    _reset = Timer(gainerCopyStatusDuration, () {
      if (mounted) setState(() => _copied = null);
    });
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = switch (_copied) {
      true => GainerCopyText.copied,
      false => GainerCopyText.failed,
      null => null,
    };
    final inSubtitle = widget.subtitle != null;
    final row = GainerListRow(
      key: widget.rowKey,
      title: widget.title,
      subtitle: inSubtitle ? status ?? widget.subtitle : null,
      value: inSubtitle ? null : status,
      leadingIcon: switch (_copied) {
        true => CupertinoIcons.checkmark_alt,
        // Fehler tragen das Achteck, Warnungen das Dreieck.
        false => CupertinoIcons.exclamationmark_octagon,
        null => CupertinoIcons.doc_on_doc,
      },
      onTap: _copy,
    );
    final hint = widget.semanticHint;
    return hint == null ? row : Semantics(hint: hint, child: row);
  }
}
