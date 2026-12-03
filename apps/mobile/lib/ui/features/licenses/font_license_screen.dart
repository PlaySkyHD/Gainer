import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Absatz des Lizenztexts: Überschrift („PREAMBLE“) oder Fließtext.
typedef LicenseBlock = ({String text, bool heading});

/// Zerlegt einen Lizenztext mit festen Zeilenumbrüchen (etwa `OFL.txt`) in
/// Absätze, die auf dem Bildschirm frei umbrechen. Leere Zeilen trennen
/// Absätze. Eine Zeile aus Versalien am Absatzanfang („DEFINITIONS“) wird
/// Überschrift, ebenso ein Text zwischen Linien aus `---`. Wortlaut,
/// Schreibung und Reihenfolge bleiben unverändert.
List<LicenseBlock> parseLicenseText(String text) => [
  for (final chunk in text.replaceAll('\r\n', '\n').split(_blankLine))
    ..._parseChunk(chunk),
];

/// Blöcke eines Absatzes: keiner, wenn er leer ist; eine Überschrift, wenn
/// er zwischen Linien steht; sonst Fließtext, davor gegebenenfalls die
/// Überschrift aus seiner ersten Zeile.
List<LicenseBlock> _parseChunk(String chunk) {
  final lines = [
    for (final line in chunk.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final content = [
    for (final line in lines)
      if (!_rule.hasMatch(line)) line,
  ];
  if (content.isEmpty) return const [];
  if (content.length < lines.length) {
    return [(text: content.join(' '), heading: true)];
  }
  var body = content;
  final blocks = <LicenseBlock>[];
  if (content.length > 1 && _isHeading(content.first)) {
    blocks.add((text: content.first, heading: true));
    body = content.sublist(1);
  }
  blocks.add((text: body.join(' '), heading: false));
  return blocks;
}

final _blankLine = RegExp(r'\n[ \t]*\n');
final _rule = RegExp(r'^-{3,}$');
final _headingLine = RegExp(r'^[A-Z][A-Z &]{3,29}$');

bool _isHeading(String line) => _headingLine.hasMatch(line);

/// Text der SIL Open Font License für Geist und Geist Mono (Spec 9.6). Liest
/// ihn aus dem Bundle (`geistLicenseAsset`), damit die Seite genau die
/// mitgelieferte Datei zeigt.
class FontLicenseScreen extends StatefulWidget {
  const FontLicenseScreen({this.loadText, super.key});

  /// Ersetzt das Laden aus dem Bundle, etwa in Tests.
  final Future<String> Function()? loadText;

  @override
  State<FontLicenseScreen> createState() => _FontLicenseScreenState();
}

class _FontLicenseScreenState extends State<FontLicenseScreen> {
  static const _loadError = 'Der Lizenztext konnte nicht geladen werden.';

  /// Ohne Cache: Die Datei ist klein, und ein zwischengespeicherter Future
  /// aus einer früheren Zone (Tests, Screenshot-Läufe) käme nie an.
  late final Future<String> _text =
      (widget.loadText ??
      () => rootBundle.loadString(geistLicenseAsset, cache: false))();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerScaffold(
      title: 'Geist und Geist Mono',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            0,
            GainerSpacing.m,
            GainerSpacing.xs,
          ),
          child: Text(
            'Originaltext der Lizenz, wie er den Schriften beiliegt.',
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ),
        FutureBuilder<String>(
          future: _text,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              // Kein Fehler aus einer eigenen Aktion: ohne Haptik.
              return const GainerErrorText(_loadError, haptic: false);
            }
            final text = snapshot.data;
            if (text == null) {
              return const Padding(
                padding: EdgeInsets.all(GainerSpacing.l),
                child: Center(child: CupertinoActivityIndicator()),
              );
            }
            return _LicenseText(blocks: parseLicenseText(text));
          },
        ),
      ],
    );
  }
}

/// Lizenztext im Panel: Überschriften wie Abschnittsköpfe (Kennung oder
/// Rückfall auf Geist) und für VoiceOver als Überschrift, Absätze in `meta`.
class _LicenseText extends StatelessWidget {
  const _LicenseText({required this.blocks});

  final List<LicenseBlock> blocks;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final paragraph = GainerTypography.meta.copyWith(color: colors.primaryText);
    return GainerCard(
      key: const ValueKey('font-license-text'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, block) in blocks.indexed) ...[
            if (index > 0)
              SizedBox(
                height: block.heading ? GainerSpacing.l : GainerSpacing.s,
              ),
            if (block.heading)
              Semantics(
                header: true,
                container: true,
                child: gainerSectionTitle(context, block.text),
              )
            else
              Text(block.text, style: paragraph),
          ],
        ],
      ),
    );
  }
}
