import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Schritt-für-Schritt-Anleitung, wie ChatGPT oder Claude per MCP-Adresse
/// mit Gainer verbunden wird.
class ConnectorGuideScreen extends StatelessWidget {
  const ConnectorGuideScreen({required this.mcpUrl, super.key});

  final String mcpUrl;

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: 'Anleitung',
      children: [
        GainerGroupedSection(
          header: 'Adresse',
          footer: 'Diese Adresse fügst du im Assistenten als URL ein.',
          children: [
            ConnectorUrlRow(
              url: mcpUrl,
              rowKey: const ValueKey('connector-guide-mcp-url'),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        const GainerGroupedSection(
          header: 'ChatGPT',
          footer:
              'Je nach Version heißt der Punkt auch „Connectors“ oder liegt '
              'unter „Erweitert“.',
          children: [
            _Step(1, 'Öffne die Einstellungen und dort „Apps & Connectors“.'),
            _Step(
              2,
              'Fehlt „Erstellen“, schalte unter „Erweitert“ den '
              'Entwicklermodus ein.',
            ),
            _Step(
              3,
              'Tippe auf „Erstellen“: Name „Gainer“, URL die Adresse oben, '
              'Authentifizierung „OAuth“.',
            ),
            _Step(4, 'Bestätige und tippe auf „Verbinden“.'),
            _Step(5, 'Melde dich auf der Gainer-Seite mit deinem Passkey an.'),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        const GainerGroupedSection(
          header: 'Claude',
          footer:
              'Je nach Version heißt der Punkt auch „Connectors“ oder '
              '„Integrationen“.',
          children: [
            _Step(1, 'Öffne die Einstellungen und dort „Konnektoren“.'),
            _Step(2, 'Tippe auf „Benutzerdefinierten Konnektor hinzufügen“.'),
            _Step(
              3,
              'Name „Gainer“, URL die Adresse oben. Client-ID und '
              'Secret bleiben leer.',
            ),
            _Step(4, 'Tippe beim neuen Konnektor auf „Verbinden“.'),
            _Step(5, 'Melde dich auf der Gainer-Seite mit deinem Passkey an.'),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        // Was der Assistent darf und wie die Freigabe endet; als Kennung
        // kurz genug (Spec 4.3).
        const GainerGroupedSection(
          header: 'Zugriff',
          children: [
            GainerListRow(
              title: 'Lesen',
              subtitle: 'Der Assistent sieht nur deine eigenen Daten.',
              leadingIcon: CupertinoIcons.eye,
            ),
            GainerListRow(
              title: 'Eintragen nur mit Freigabe',
              subtitle:
                  'Anlegen, ändern und löschen kann er nur, wenn du es beim '
                  'Verbinden auf der Passkey-Seite erlaubst.',
              leadingIcon: CupertinoIcons.square_pencil,
            ),
            GainerListRow(
              title: 'Passkey nötig',
              subtitle:
                  'Ohne Passkey lässt sich die Verbindung nicht bestätigen.',
              leadingIcon: CupertinoIcons.lock_shield,
            ),
            GainerListRow(
              title: 'Jederzeit trennen',
              subtitle: 'Unter „Verbundene Apps“ endet der Zugriff sofort.',
              leadingIcon: CupertinoIcons.xmark_circle,
            ),
          ],
        ),
      ],
    );
  }
}

/// Zeile mit der MCP-Adresse, die sie beim Tippen in die Zwischenablage
/// kopiert und „Kopiert“ zeigt.
class ConnectorUrlRow extends StatelessWidget {
  const ConnectorUrlRow({required this.url, this.rowKey, super.key});

  final String url;

  /// Schlüssel der eigentlichen Zeile, je Screen eindeutig.
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    return GainerCopyRow(
      rowKey: rowKey,
      title: url,
      text: url,
      subtitle: GainerCopyText.idle,
      semanticHint: 'Adresse kopieren',
    );
  }
}

/// Nummerierter Schritt einer Anleitung.
class _Step extends StatelessWidget {
  const _Step(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // VoiceOver liest Nummer und Text als ein Element.
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: 11,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 22),
            child: Text(
              '$number',
              style: GainerTypography.body.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: GainerSpacing.s),
          Expanded(
            child: Text(
              text,
              style: GainerTypography.body.copyWith(color: colors.primaryText),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: 'Schritt $number: $text',
      excludeSemantics: true,
      child: content,
    );
  }
}
