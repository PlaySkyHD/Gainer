import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';

/// Fragt nach und meldet dieses Gerät ab. Die lokalen Einträge bleiben
/// gespeichert; erst die Bestätigung ruft [logout] auf.
Future<void> confirmLogout(
  BuildContext context,
  Future<void> Function() logout,
) async {
  final confirmed = await showGainerStackedDialog<bool>(
    context: context,
    title: 'Abmelden?',
    message: 'Deine Einträge bleiben auf diesem iPhone gespeichert. Zum Weiterarbeiten meldest du dich erneut an.',
    actions: const [
      GainerDialogAction(label: 'Abmelden', value: true, destructive: true),
      GainerDialogAction(label: 'Abbrechen', value: false),
    ],
  );
  if (confirmed == true) await logout();
}

/// Fragt nach und meldet alle Geräte des Kontos ab. Scheitert der Server,
/// bleibt dieses Gerät angemeldet und ein Dialog erklärt es.
Future<void> confirmLogoutEverywhere(
  BuildContext context,
  Future<void> Function() logoutEverywhere,
) async {
  final confirmed = await showGainerStackedDialog<bool>(
    context: context,
    title: 'Auf allen Geräten abmelden?',
    message: 'Alle Geräte mit deinem Konto werden abgemeldet, auch dieses. Deine Passkeys bleiben erhalten; entferne unbekannte unter Passkeys.',
    actions: const [
      GainerDialogAction(label: 'Abmelden', value: true, destructive: true),
      GainerDialogAction(label: 'Abbrechen', value: false),
    ],
  );
  if (confirmed != true) return;
  try {
    await logoutEverywhere();
  } catch (_) {
    if (!context.mounted) return;
    await showGainerStackedDialog<void>(
      context: context,
      title: 'Abmelden nicht möglich',
      message: 'Die anderen Geräte konnten nicht abgemeldet werden. Prüfe die Verbindung und versuche es erneut.',
      actions: const [GainerDialogAction(label: 'OK', value: null)],
    );
  }
}

/// Abschnitt „Abmelden“ unter Mehr: beide Zeilen rot und mit Rückfrage;
/// „Auf allen Geräten abmelden“ braucht Verbindung und ist offline
/// deaktiviert, die Fußnote nennt den Grund.
class LogoutSection extends StatelessWidget {
  const LogoutSection({
    required this.online,
    required this.logout,
    required this.logoutEverywhere,
    super.key,
  });

  final bool online;
  final Future<void> Function() logout;
  final Future<void> Function() logoutEverywhere;

  @override
  Widget build(BuildContext context) {
    return GainerGroupedSection(
      footer: online
          ? null
          : 'Auf allen Geräten abmelden geht nur mit Verbindung.',
      children: [
        GainerListRow(
          key: const ValueKey('account-logout'),
          title: 'Abmelden',
          leadingIcon: CupertinoIcons.square_arrow_right,
          isDestructive: true,
          onTap: () => confirmLogout(context, logout),
        ),
        GainerListRow(
          key: const ValueKey('account-logout-everywhere'),
          title: 'Auf allen Geräten abmelden',
          leadingIcon: CupertinoIcons.device_phone_portrait,
          isDestructive: true,
          enabled: online,
          onTap: () => confirmLogoutEverywhere(context, logoutEverywhere),
        ),
      ],
    );
  }
}
