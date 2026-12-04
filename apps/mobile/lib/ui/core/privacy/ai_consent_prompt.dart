import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/privacy/ai_consent_repository.dart';
import '../components/components.dart';

const aiConsentTitle = 'KI-Auswertung erlauben?';
const aiConsentMessage =
    'Für Schätzungen und Vorschläge sendet Gainer dein Foto oder deinen Text '
    'an OpenAI. Daten aus deinem Profil, deinen Check-ins oder Apple Health '
    'gehen nicht mit. OpenAI kann Anfragen bis zu 30 Tage zur '
    'Missbrauchserkennung aufbewahren. Du kannst die Zustimmung unter '
    'Mehr → Datenschutz widerrufen.';
const aiConsentGrantLabel = 'Zustimmen';
const aiConsentPolicyLabel = 'Datenschutzerklärung';
const aiConsentOnlineRequired =
    'Online erforderlich: Die KI-Auswertung braucht eine Verbindung.';
const aiConsentSaveFailed =
    'Die Zustimmung konnte nicht gespeichert werden. Versuche es erneut.';
const privacyPolicyOpenFailed = 'Datenschutz konnte nicht geöffnet werden.';

enum _AiConsentChoice { grant, policy, cancel }

/// Stellt sicher, dass das Konto der KI-Auswertung zugestimmt hat, bevor
/// eine KI-Aktion etwas sendet. Liefert `true`, wenn die Aktion laufen darf.
///
/// Ohne [consent] (etwa in Tests ohne Konto) fragt die App nicht; der Server
/// prüft trotzdem.
Future<bool> ensureAiConsent(
  BuildContext context,
  AiConsentRepository? consent,
) async {
  if (consent == null || consent.isGranted) return true;
  if (!consent.online) {
    _showError(context, aiConsentOnlineRequired);
    return false;
  }
  // Ein Doppeltipp, während Laden oder Dialog laufen, startet nichts.
  if (_asking[consent] ?? false) return false;
  _asking[consent] = true;
  try {
    return await _ask(context, consent);
  } finally {
    _asking[consent] = false;
  }
}

/// Läuft für dieses Konto gerade eine Abfrage (Laden oder Dialog)?
final _asking = Expando<bool>('aiConsentAsking');

Future<bool> _ask(BuildContext context, AiConsentRepository consent) async {
  final bool granted;
  try {
    granted = await consent.status();
  } on Object {
    if (context.mounted) _showError(context, aiConsentOnlineRequired);
    return false;
  }
  if (granted) return true;
  if (!context.mounted) return false;
  return showAiConsentDialog(context, consent);
}

/// Der Server meldete `ai_consent_required`, obwohl die App eine Zustimmung
/// kannte (etwa nach Widerruf auf einem anderen Gerät): bekannten Stand
/// verwerfen und erneut fragen.
Future<bool> renewAiConsent(
  BuildContext context,
  AiConsentRepository? consent,
) async {
  if (consent == null) return false;
  consent.invalidate();
  if (!context.mounted) return false;
  return showAiConsentDialog(context, consent);
}

/// Zeigt den Zustimmungsdialog. „Zustimmen“ speichert am Server und liefert
/// `true`; „Datenschutzerklärung“ öffnet die Erklärung und zeigt den Dialog
/// erneut; „Abbrechen“ liefert `false`, ohne etwas zu senden.
Future<bool> showAiConsentDialog(
  BuildContext context,
  AiConsentRepository consent,
) async {
  while (true) {
    if (!context.mounted) return false;
    final choice = await showGainerStackedDialog<_AiConsentChoice>(
      context: context,
      title: aiConsentTitle,
      message: aiConsentMessage,
      actions: const [
        GainerDialogAction(
          label: aiConsentGrantLabel,
          value: _AiConsentChoice.grant,
          isDefault: true,
        ),
        GainerDialogAction(
          label: aiConsentPolicyLabel,
          value: _AiConsentChoice.policy,
        ),
        GainerDialogAction(
          label: 'Abbrechen',
          value: _AiConsentChoice.cancel,
          isCancel: true,
        ),
      ],
    );
    if (!context.mounted) return false;
    switch (choice) {
      case _AiConsentChoice.grant:
        try {
          await consent.grant();
          return true;
        } on Object {
          if (context.mounted) _showError(context, aiConsentSaveFailed);
          return false;
        }
      case _AiConsentChoice.policy:
        await openPrivacyPolicy(context, consent.openPrivacyPolicy);
      case _AiConsentChoice.cancel || null:
        return false;
    }
  }
}

/// Öffnet die Datenschutzerklärung; ein Fehler bleibt ein Hinweis.
Future<void> openPrivacyPolicy(
  BuildContext context,
  Future<void> Function() open,
) async {
  try {
    await open();
  } on Exception {
    if (context.mounted) _showError(context, privacyPolicyOpenFailed);
  }
}

void _showError(BuildContext context, String message) => unawaited(
  showGainerConfirmation(context, message, kind: GainerConfirmationKind.error),
);
