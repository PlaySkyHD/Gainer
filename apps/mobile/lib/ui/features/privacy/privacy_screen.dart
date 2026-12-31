import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/privacy/ai_consent_repository.dart';
import '../../../data/repositories/privacy/health_consent_repository.dart';
import '../../../data/services/api/api_client.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/privacy/ai_consent_prompt.dart';
import '../../core/theme.dart';

const aiConsentSwitchLabel = 'Fotos und Texte an OpenAI senden';
const aiConsentFooter =
    'Nötig für die Schätzung aus Text, Diktat oder Foto, den Etiketten-Scan, '
    'den Muskelvorschlag und Trainings aus Screenshots; alles andere geht '
    'ohne.';
const aiConsentRevokeFailed =
    'Die Zustimmung konnte nicht widerrufen werden. Versuche es erneut.';
const _onlineRequired = 'Online erforderlich';

const healthConsentSectionHeader = 'Gesundheitsdaten';
const healthConsentStatusLabel = 'Einwilligung';
const healthConsentNotGranted = 'Nicht eingewilligt';
const healthConsentRevokeLabel = 'Einwilligung widerrufen …';
const healthConsentRevokeTitle = 'Einwilligung widerrufen?';
const healthConsentRevokeMessage =
    'Dein Konto wird sofort gesperrt. Der Betreiber löscht es danach mit '
    'allen Daten auf dem Server. Anmelden ist dann nicht mehr möglich.';
const healthConsentRevokeConfirm = 'Widerrufen';
const healthConsentLastOperator =
    'Du bist der einzige Admin. Ernenne zuerst einen weiteren Admin.';
const healthConsentRevokeFailed =
    'Die Einwilligung konnte nicht widerrufen werden. Versuche es erneut.';
const healthConsentRevokeOnlineRequired =
    'Online erforderlich: Der Widerruf braucht eine Verbindung.';

const accountDeletionSectionHeader = 'Konto';
const accountDeletionLabel = 'Konto löschen …';
const accountDeletionTitle = 'Konto löschen anfordern?';
const accountDeletionMessage =
    'Dein Konto wird sofort gesperrt. Der Betreiber löscht danach alle Daten '
    'endgültig; Sicherungen enthalten sie noch bis zu 12 Monate.';
const accountDeletionConfirm = 'Löschen anfordern';
const accountDeletionFailed = 'Die Löschung konnte nicht angefordert werden.';
const accountDeletionOnlineRequired =
    'Online erforderlich: Die Löschung braucht eine Verbindung.';
const lockingActionRetryLabel = 'Erneut versuchen';

/// Aktionen, nach denen der Server das eigene Konto sperrt.
enum _LockingAction {
  revokeConsent(
    title: healthConsentRevokeTitle,
    message: healthConsentRevokeMessage,
    confirm: healthConsentRevokeConfirm,
    failed: healthConsentRevokeFailed,
    onlineRequired: healthConsentRevokeOnlineRequired,
  ),
  requestDeletion(
    title: accountDeletionTitle,
    message: accountDeletionMessage,
    confirm: accountDeletionConfirm,
    failed: accountDeletionFailed,
    onlineRequired: accountDeletionOnlineRequired,
  );

  const _LockingAction({
    required this.title,
    required this.message,
    required this.confirm,
    required this.failed,
    required this.onlineRequired,
  });

  final String title;
  final String message;
  final String confirm;
  final String failed;
  final String onlineRequired;

  String messageFor(Object error) => switch (error) {
    ApiException(code: 'last_account_operator') => healthConsentLastOperator,
    ApiException(code: 'network_error') => onlineRequired,
    _ => failed,
  };
}

/// „Eingewilligt am 4. Dez. 2026“; immer mit Jahr.
String healthConsentGrantedAt(DateTime value) {
  final local = value.toLocal();
  return 'Eingewilligt am ${local.day}. ${germanMonthShort(local.month)} '
      '${local.year}';
}

/// „Mehr → Datenschutz“: Datenschutzerklärung, KI-Zustimmung und
/// Einwilligung in die Verarbeitung von Gesundheitsdaten.
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({
    required this.consent,
    required this.healthConsent,
    required this.revokeHealthConsent,
    required this.requestAccountDeletion,
    required this.openPrivacyPolicy,
    super.key,
  });

  final AiConsentRepository consent;

  /// Einwilligung in die Verarbeitung von Gesundheitsdaten.
  final HealthConsentRepository healthConsent;

  /// Widerruft die Einwilligung und schließt danach das Konto wie ein
  /// gesperrtes (`MobileAuthController.revokeHealthConsent`).
  final Future<void> Function() revokeHealthConsent;

  /// Fordert die Löschung des Kontos an und schließt es danach wie ein
  /// gesperrtes (`MobileAuthController.requestAccountDeletion`).
  final Future<void> Function() requestAccountDeletion;

  /// Öffnet die Datenschutzerklärung am Edge.
  final Future<void> Function() openPrivacyPolicy;

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool _loading = false;
  bool _loadFailed = false;
  bool _busy = false;
  String? _error;
  _LockingAction? _locking;
  ({_LockingAction action, String message})? _lockFailure;
  int _lockAttempts = 0;

  AiConsentRepository get _consent => widget.consent;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Der Schalter zeigt den Serverstand, nicht einen älteren bekannten.
  Future<void> _load() async {
    if (!_consent.online) return;
    // Der Stand der Gesundheits-Einwilligung lädt nebenher; ohne Antwort
    // bleibt er unbekannt.
    unawaited(
      widget.healthConsent.refresh().then<void>((_) {}, onError: (_) {}),
    );
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      await _consent.refresh();
    } on Object {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _change(bool enable) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (enable) {
        await showAiConsentDialog(context, _consent);
      } else {
        await _consent.revoke();
      }
    } on Object {
      if (mounted) setState(() => _error = aiConsentRevokeFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Fragt rot nach und führt die Aktion dann aus.
  Future<void> _confirmLocking(_LockingAction action) async {
    if (_locking != null) return;
    if (!widget.healthConsent.online) {
      setState(
        () => _lockFailure = (action: action, message: action.onlineRequired),
      );
      return;
    }
    final confirmed = await showGainerStackedDialog<bool>(
      context: context,
      title: action.title,
      message: action.message,
      actions: [
        GainerDialogAction(
          label: action.confirm,
          value: true,
          destructive: true,
        ),
        const GainerDialogAction(
          label: 'Abbrechen',
          value: false,
          isCancel: true,
        ),
      ],
    );
    if (confirmed != true || !mounted) return;
    await _runLocking(action);
  }

  /// „Erneut versuchen“ läuft ohne neue Rückfrage; bestätigt ist schon.
  Future<void> _runLocking(_LockingAction action) async {
    if (_locking != null) return;
    setState(() {
      _locking = action;
      _lockFailure = null;
      _lockAttempts++;
    });
    try {
      // Bei Erfolg schließt die App das Konto; dieser Bildschirm verschwindet.
      await switch (action) {
        _LockingAction.revokeConsent => widget.revokeHealthConsent(),
        _LockingAction.requestDeletion => widget.requestAccountDeletion(),
      };
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _lockFailure = (
            action: action,
            message: action.messageFor(error),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locking = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: 'Datenschutz',
      children: [
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('privacy-policy-link'),
              title: aiConsentPolicyLabel,
              leadingIcon: CupertinoIcons.doc_text,
              showChevron: true,
              onTap: () => openPrivacyPolicy(context, widget.openPrivacyPolicy),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        ValueListenableBuilder<bool?>(
          valueListenable: _consent.granted,
          builder: (context, granted, _) => GainerGroupedSection(
            header: 'KI-Auswertung',
            footer: aiConsentFooter,
            children: [_consentRow(granted)],
          ),
        ),
        if (_error case final message?)
          GainerErrorText(
            message,
            key: const ValueKey('privacy-ai-consent-error'),
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
        const SizedBox(height: GainerSpacing.l),
        ValueListenableBuilder<bool?>(
          valueListenable: widget.healthConsent.granted,
          builder: (context, granted, _) => _healthSection(granted),
        ),
        ..._failureChildren(_LockingAction.revokeConsent),
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: accountDeletionSectionHeader,
          children: [
            _lockingRow(
              _LockingAction.requestDeletion,
              key: const ValueKey('privacy-account-deletion'),
              title: accountDeletionLabel,
              icon: CupertinoIcons.trash,
            ),
          ],
        ),
        ..._failureChildren(_LockingAction.requestDeletion),
      ],
    );
  }

  /// Fehler unter dem Abschnitt der Aktion, mit „Erneut versuchen“. Ohne
  /// Verbindung oder als letzter Admin hilft ein sofortiger neuer Versuch
  /// nicht; dann steht nur der Hinweis da.
  List<Widget> _failureChildren(_LockingAction action) {
    final failure = _lockFailure;
    if (failure == null || failure.action != action) return const [];
    final retryable = failure.message == action.failed;
    final prefix = action == _LockingAction.revokeConsent
        ? 'privacy-health-consent'
        : 'privacy-account-deletion';
    return [
      GainerErrorText(
        failure.message,
        key: ValueKey('$prefix-error'),
        occurrence: _lockAttempts,
        padding: const EdgeInsets.only(top: GainerSpacing.s),
      ),
      if (retryable)
        Align(
          alignment: Alignment.centerLeft,
          child: GainerTextAction(
            key: ValueKey('$prefix-retry'),
            label: lockingActionRetryLabel,
            onPressed: _locking == null ? () => _runLocking(action) : null,
          ),
        ),
    ];
  }

  Widget _lockingRow(
    _LockingAction action, {
    required Key key,
    required String title,
    required IconData icon,
  }) {
    final online = widget.healthConsent.online;
    final running = _locking == action;
    return GainerListRow(
      key: key,
      title: title,
      leadingIcon: icon,
      isDestructive: true,
      enabled: online && _locking == null,
      subtitle: online ? null : _onlineRequired,
      trailing: running ? const CupertinoActivityIndicator() : null,
      onTap: () => _confirmLocking(action),
    );
  }

  Widget _healthSection(bool? granted) {
    return GainerGroupedSection(
      header: healthConsentSectionHeader,
      children: [
        GainerListRow(
          key: const ValueKey('privacy-health-consent-status'),
          title: healthConsentStatusLabel,
          leadingIcon: CupertinoIcons.heart,
          subtitle: _healthStatus(granted),
        ),
        _lockingRow(
          _LockingAction.revokeConsent,
          key: const ValueKey('privacy-health-consent-revoke'),
          title: healthConsentRevokeLabel,
          icon: CupertinoIcons.xmark_shield,
        ),
      ],
    );
  }

  String? _healthStatus(bool? granted) {
    if (granted == false) return healthConsentNotGranted;
    if (granted != true) return null;
    final at = widget.healthConsent.grantedAt;
    return at == null ? 'Eingewilligt' : healthConsentGrantedAt(at);
  }

  Widget _consentRow(bool? granted) {
    final unavailable = !_consent.online || _loadFailed;
    return GainerListRow(
      key: const ValueKey('privacy-ai-consent-row'),
      title: aiConsentSwitchLabel,
      leadingIcon: CupertinoIcons.sparkles,
      subtitle: unavailable ? _onlineRequired : null,
      trailing: _consentControl(granted, enabled: !unavailable && !_busy),
    );
  }

  /// Beim Laden ein Aktivitätsindikator statt des Schalters.
  Widget _consentControl(bool? granted, {required bool enabled}) {
    if (_loading) {
      return const CupertinoActivityIndicator(
        key: ValueKey('privacy-ai-consent-loading'),
      );
    }
    return GainerSwitch(
      key: const ValueKey('privacy-ai-consent-switch'),
      value: granted ?? false,
      onChanged: enabled ? _change : null,
    );
  }
}
