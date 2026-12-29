import 'package:flutter/cupertino.dart';

import '../../../data/services/api/api_client.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'passkeys_screen.dart';

/// Pfad des MCP-Endpunkts, den externe Assistenten wie ChatGPT aufrufen.
const connectorMcpPath = '/api/v1/mcp';

/// Text, den der Nutzer seinem Assistenten samt Screenshots schickt.
const assistantImportText =
    'Ich wechsle von einer anderen Trainings-App zu Gainer. Die Screenshots '
    'zeigen meine Trainingspläne und das letzte Training je Plan. Zeig mir '
    'zuerst, welche Übungen, Sätze, Gewichte und Wiederholungen du erkennst, '
    'und frag nach, wenn etwas unklar ist. Lege die Pläne und Trainings erst '
    'in Gainer an, wenn ich zustimme.';

/// Adresse, die der Nutzer im Assistenten einträgt.
String connectorMcpUrl(MobileAppConfiguration configuration) =>
    '${ApiConfiguration.canonicalOrigin(configuration.api)}$connectorMcpPath';

/// Öffnet die Anleitung im Navigator von [context]; endet mit der Rückkehr.
Future<void> openConnectorGuide(
  BuildContext context,
  MobileAuthController controller,
) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    builder: (_) => ConnectorGuideScreen(controller: controller),
  ),
);

/// Schritt-für-Schritt-Anleitung, wie ChatGPT oder Claude per MCP-Adresse
/// mit Gainer verbunden wird. Ohne Passkey steht dessen Anlage ganz oben.
class ConnectorGuideScreen extends StatefulWidget {
  const ConnectorGuideScreen({required this.controller, super.key});

  final MobileAuthController controller;

  @override
  State<ConnectorGuideScreen> createState() => _ConnectorGuideScreenState();
}

class _ConnectorGuideScreenState extends State<ConnectorGuideScreen> {
  /// Nur nach erfolgreichem Laden wahr; sonst bleibt der Schritt weg.
  bool _passkeyMissing = false;

  @override
  void initState() {
    super.initState();
    _checkPasskeys();
  }

  Future<void> _checkPasskeys() async {
    var missing = false;
    if (widget.controller.account?.online ?? false) {
      try {
        missing = (await widget.controller.listPasskeys()).isEmpty;
      } on Object {
        // Ohne Antwort bleibt nur der Hinweis unter „Zugriff“.
      }
    }
    if (mounted && missing != _passkeyMissing) {
      setState(() => _passkeyMissing = missing);
    }
  }

  Future<void> _addPasskey() async {
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => PasskeysScreen(controller: widget.controller),
      ),
    );
    if (mounted) await _checkPasskeys();
  }

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: 'Anleitung',
      children: [
        if (_passkeyMissing) ...[
          GainerGroupedSection(
            header: 'Zuerst',
            children: [
              GainerListRow(
                key: const ValueKey('connector-guide-add-passkey'),
                title: 'Passkey anlegen',
                subtitle: _passkeyReason,
                leadingIcon: CupertinoIcons.lock_shield,
                showChevron: true,
                onTap: _addPasskey,
              ),
            ],
          ),
          const SizedBox(height: GainerSpacing.l),
        ],
        GainerGroupedSection(
          header: 'Adresse',
          footer: 'Diese Adresse fügst du im Assistenten als URL ein.',
          children: [
            ConnectorUrlRow(
              url: connectorMcpUrl(widget.controller.configuration),
              rowKey: const ValueKey('connector-guide-mcp-url'),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        const GainerGroupedSection(
          header: 'ChatGPT',
          footer:
              'Richte die Verbindung im Browser ein, in der ChatGPT-App geht '
              'das nicht. Ob du eigene Konnektoren nutzen und eintragen '
              'lassen kannst, hängt vom Tarif ab. Je nach Version heißt der '
              'Punkt auch „Connectors“ oder „Plugins“ oder liegt unter '
              '„Erweitert“.',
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
              'Am einfachsten im Browser. Im kostenlosen Tarif ist ein eigener '
              'Konnektor möglich. Je nach Version heißt der Punkt auch '
              '„Connectors“ oder „Integrationen“.',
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
        const GainerGroupedSection(
          header: 'Trainings mitbringen',
          footer:
              'Füge ihn im Chat ein und hänge Screenshots deiner Pläne und '
              'des letzten Trainings an. Der Assistent braucht dafür die '
              'Freigabe zum Eintragen.',
          children: [
            GainerCopyRow(
              rowKey: ValueKey('connector-guide-import-text'),
              title: 'Text für den Assistenten kopieren',
              text: assistantImportText,
            ),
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
              subtitle: _passkeyReason,
              leadingIcon: CupertinoIcons.lock_shield,
            ),
            GainerListRow(
              title: 'Jederzeit trennen',
              subtitle: 'Unter „KI-Assistent“ endet der Zugriff sofort.',
              leadingIcon: CupertinoIcons.xmark_circle,
            ),
          ],
        ),
      ],
    );
  }
}

const _passkeyReason =
    'Ohne Passkey lässt sich die Verbindung nicht bestätigen.';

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
