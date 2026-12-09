import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../../../data/models/api/api_models.dart';
import '../../../data/repositories/feedback/feedback_review_repository.dart';
import '../../../data/services/api/api_client.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../../domain/models/feedback/feedback.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'feedback_review_screen.dart';

/// Merkmal eines Kontos, das auf die Löschung durch den Betreiber wartet.
const deletionRequestedLabel = 'Löschung angefordert';
const deletionReasonConsentWithdrawn = 'Einwilligung widerrufen';
const deletionReasonOwnRequest = 'Auf eigenen Wunsch';

class AccountOperatorScreen extends StatefulWidget {
  const AccountOperatorScreen({
    required this.controller,
    this.feedback,
    super.key,
  });

  final MobileAuthController controller;

  /// Feedback-Sichtung; Standard sind die Admin-Aufrufe des Kontos.
  final FeedbackReviewRepository? feedback;

  @override
  State<AccountOperatorScreen> createState() => _AccountOperatorScreenState();
}

enum _RoleAction { grant, revoke }

class _AccountOperatorScreenState extends State<AccountOperatorScreen> {
  final _email = TextEditingController();
  List<ApiAccountSummary> _accounts = const [];
  bool _loading = true;

  /// Sperrt alle Aktionen, solange eine läuft.
  bool _busy = false;

  /// Nur „Einladung erstellen“ selbst zeigt den Spinner.
  bool _inviting = false;
  String? _error;

  /// Zählt Fehler, damit dieselbe Meldung nach erneutem Versuch wieder
  /// angesagt wird.
  int _errorCount = 0;

  /// Konto, das gerade gelöscht wird; seine Zeile zeigt Fortschritt.
  String? _deletingId;

  /// Letzter fehlgeschlagener Löschversuch; die Zeile bietet „Erneut
  /// versuchen“ an.
  ({String accountId, String message})? _deleteFailure;

  /// Die letzte Anfrage scheiterte an der Verbindung. Eine erfolgreiche
  /// Anfrage setzt es zurück.
  bool _connectionLost = false;

  /// Die Rolle des eigenen Kontos; verliert es sie, schließt sich die Seite.
  ValueListenable<bool>? _ownRole;

  static const _loadError =
      'Konten konnten nicht geladen werden. Prüfe deine Verbindung und Rolle.';
  static const _lastAdminMessage =
      'Es muss mindestens ein aktiver Admin bleiben.';
  static const _onlineRequired = 'Online erforderlich';

  void _fail(String message) => setState(() {
    _error = message;
    _errorCount++;
  });
  Uri? _issuedInvitation;
  DateTime? _invitationExpiresAt;

  late final FeedbackReviewRepository _feedback =
      widget.feedback ?? OperatorFeedbackReviewRepository(widget.controller);

  /// Neue Feedback-Einträge; null, solange die Zahl nicht geladen ist.
  int? _newFeedback;

  @override
  void initState() {
    super.initState();
    _ownRole = widget.controller.account?.accountOperator
      ?..addListener(_onOwnRoleChanged);
    _load();
    _loadFeedbackCount();
  }

  /// Zahl neuer Einträge an der Zeile „Feedback“; ein Fehler lässt sie leer.
  Future<void> _loadFeedbackCount() async {
    try {
      final list = await _feedback.list(FeedbackListFilter.newEntries);
      if (mounted) setState(() => _newFeedback = list.newCount);
    } catch (_) {
      // Die Zeile bleibt ohne Zahl; die Liste zeigt den Fehler.
    }
  }

  Future<void> _openFeedback() async {
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => FeedbackReviewScreen(
          repository: _feedback,
          externalUrls: widget.controller.externalUrls,
        ),
      ),
    );
    if (mounted) await _loadFeedbackCount();
  }

  @override
  void dispose() {
    _ownRole?.removeListener(_onOwnRoleChanged);
    _email.dispose();
    super.dispose();
  }

  /// Verliert das eigene Konto die Rolle, schließen sich offene Sheets und
  /// Rückfragen und danach die Seite selbst, egal was darüber lag.
  void _onOwnRoleChanged() {
    if (_ownRole?.value != false || !mounted) return;
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route is! PopupRoute);
    final route = ModalRoute.of(context);
    if (route != null && route.isActive && !route.isFirst) {
      Navigator.of(context).removeRoute(route);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final accounts = await widget.controller.listOperatorAccounts();
      if (!mounted) return;
      setState(() {
        _accounts = accounts;
        _connectionLost = false;
      });
    } catch (error) {
      if (!mounted) return;
      _connectionLost = _isConnectionError(error);
      _fail(_loadError);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createInvitation() async {
    if (_busy) return;
    final email = _email.text.trim();
    if (email.isEmpty) {
      _fail('Gib die E-Mail-Adresse des neuen Kontos ein.');
      return;
    }
    setState(() {
      _busy = true;
      _inviting = true;
      _error = null;
      _issuedInvitation = null;
    });
    try {
      final invitation = await widget.controller.createOperatorInvitation(
        email,
      );
      final link = widget.controller.configuration.api.resolve(
        invitation.activationPath,
      );
      if (!mounted) return;
      setState(() {
        _issuedInvitation = link;
        _invitationExpiresAt = invitation.expiresAt;
      });
      unawaited(showGainerConfirmation(context, 'Einladung erstellt'));
      await _load();
    } catch (_) {
      if (mounted) {
        _fail('Die Einladung konnte nicht erstellt werden.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _inviting = false;
        });
      }
    }
  }

  Future<void> _setStatus(ApiAccountSummary account, bool active) async {
    if (_busy) return;
    // Deaktivieren sperrt eine andere Person aus: erst nach Rückfrage.
    if (!active) {
      final confirmed = await confirmGainerDelete(
        context,
        title: '${account.email} deaktivieren?',
        message: 'Das Konto kann sich danach nicht mehr anmelden und nicht mehr synchronisieren. Du kannst es jederzeit wieder aktivieren.',
        deleteLabel: 'Deaktivieren',
      );
      if (!confirmed || !mounted || _busy) return;
    }
    await _change(
      () =>
          widget.controller.setOperatorAccountStatus(account.accountId, active),
      failure: 'Der Kontostatus konnte nicht geändert werden.',
    );
  }

  Future<void> _showRoleActions(ApiAccountSummary account) async {
    if (_busy) return;
    final own = _isOwnAccount(account);
    final action = await showGainerActionSheet<_RoleAction>(
      context: context,
      title: account.email,
      groups: [
        [_roleSheetAction(account, own: own)],
      ],
    );
    if (action == null || !mounted || _busy) return;
    if (action == _RoleAction.revoke && !await _confirmRevoke(account, own)) {
      return;
    }
    final grant = action == _RoleAction.grant;
    final changed = await _change(
      () => widget.controller.setOperatorAccountRole(account.accountId, grant),
      failure: 'Die Rolle konnte nicht geändert werden.',
    );
    if (changed && mounted) {
      unawaited(
        showGainerConfirmation(
          context,
          grant ? 'Adminrechte vergeben' : 'Adminrechte entzogen',
        ),
      );
    }
  }

  /// Bietet für ein deaktiviertes fremdes Konto das endgültige Löschen an;
  /// ohne Verbindung bleibt die Aktion sichtbar, aber gesperrt.
  Future<void> _showDeleteActions(ApiAccountSummary account) async {
    if (_busy) return;
    final online = _online;
    final confirmed = await showGainerActionSheet<bool>(
      context: context,
      title: account.email,
      groups: [
        [
          GainerSheetAction(
            label: 'Endgültig löschen …',
            icon: CupertinoIcons.trash,
            value: true,
            destructive: true,
            enabled: online,
            hint: online ? null : _onlineRequired,
          ),
        ],
      ],
    );
    if (confirmed != true || !mounted || _busy) return;
    if (!await _confirmDelete(account)) return;
    await _delete(account);
  }

  Future<bool> _confirmDelete(ApiAccountSummary account) async {
    final confirmed = await confirmGainerDelete(
      context,
      title: 'Konto endgültig löschen?',
      message:
          '${account.email}\n\nAlle Daten dieses Kontos werden gelöscht und lassen sich nicht wiederherstellen. Sicherungen enthalten sie noch bis zu 12 Monate.',
    );
    return confirmed && mounted && !_busy;
  }

  /// Löscht das Konto; Erfolg entfernt die Zeile, ein Fehler lässt sie mit
  /// Meldung und „Erneut versuchen“ stehen.
  Future<void> _delete(ApiAccountSummary account) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _deletingId = account.accountId;
      _deleteFailure = null;
      _error = null;
    });
    try {
      await _deleteIgnoringGone(account.accountId);
      if (!mounted) return;
      setState(() {
        _accounts = [
          for (final other in _accounts)
            if (other.accountId != account.accountId) other,
        ];
        _connectionLost = false;
      });
      unawaited(showGainerConfirmation(context, 'Konto gelöscht'));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _connectionLost = _isConnectionError(error);
        _deleteFailure = (
          accountId: account.accountId,
          message: _deleteMessageFor(error),
        );
        _errorCount++;
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _deletingId = null;
        });
      }
    }
  }

  /// Hat ein anderer Admin das Konto schon gelöscht (404), ist das Ziel
  /// erreicht; ein erneuter Versuch würde nur wieder scheitern.
  Future<void> _deleteIgnoringGone(String accountId) async {
    try {
      await widget.controller.deleteOperatorAccount(accountId);
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
    }
  }

  static String _deleteMessageFor(Object error) {
    if (_isConnectionError(error)) {
      return '$_onlineRequired. Prüfe deine Verbindung.';
    }
    final code = error is ApiException ? error.code : null;
    return switch (code) {
      'account_not_deactivated' =>
        'Nur deaktivierte Konten lassen sich löschen. Aktualisiere die Liste.',
      'operator_self_deletion' => 'Das eigene Konto lässt sich nicht löschen.',
      _ => 'Das Konto konnte nicht gelöscht werden.',
    };
  }

  static bool _isConnectionError(Object error) =>
      error is ApiException && error.code == 'network_error';

  bool get _online =>
      (widget.controller.account?.online ?? false) && !_connectionLost;

  /// Vergeben für Konten ohne Rolle, sonst Entziehen; das eigene Konto gibt
  /// die Rechte nur ab, solange ein anderer aktiver Admin bleibt.
  GainerSheetAction<_RoleAction> _roleSheetAction(
    ApiAccountSummary account, {
    required bool own,
  }) {
    if (!account.isAccountOperator) {
      return const GainerSheetAction(
        label: 'Zum Admin machen',
        icon: CupertinoIcons.person_badge_plus,
        value: _RoleAction.grant,
        hint: 'Darf danach Konten einladen und verwalten',
      );
    }
    final lastAdmin = own && !_hasOtherActiveAdmin(account);
    return GainerSheetAction(
      label: own ? 'Adminrechte abgeben' : 'Adminrechte entziehen',
      icon: CupertinoIcons.person_badge_minus,
      value: _RoleAction.revoke,
      destructive: true,
      enabled: !lastAdmin,
      hint: lastAdmin ? _lastAdminMessage : null,
    );
  }

  Future<bool> _confirmRevoke(ApiAccountSummary account, bool own) async {
    final confirmed = await confirmGainerDelete(
      context,
      title: own
          ? 'Adminrechte abgeben?'
          : 'Adminrechte von ${account.email} entziehen?',
      message: own
          ? 'Du kannst danach keine Konten mehr verwalten. Ein anderer Admin kann dir die Rechte wieder geben.'
          : 'Das Konto kann danach keine Konten mehr einladen oder verwalten. Seine Einträge bleiben unverändert.',
      deleteLabel: own ? 'Abgeben' : 'Entziehen',
    );
    return confirmed && mounted && !_busy;
  }

  /// Führt eine Änderung aus, lädt die Liste neu und zeigt Fehler. Liefert,
  /// ob die Änderung gelang.
  Future<bool> _change(
    Future<void> Function() action, {
    required String failure,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted && _ownRole?.value != false) await _load();
      return true;
    } catch (error) {
      if (mounted) _fail(_messageFor(error, failure));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _messageFor(Object error, String fallback) {
    if (error is! ApiException) return fallback;
    return switch (error.code) {
      'last_account_operator' => _lastAdminMessage,
      'account_not_active' => 'Nur aktive Konten können Admin werden.',
      _ => fallback,
    };
  }

  bool _hasOtherActiveAdmin(ApiAccountSummary account) => _accounts.any(
    (other) =>
        other.accountId != account.accountId &&
        other.isAccountOperator &&
        other.status == ApiAccountStatus.active,
  );

  List<Widget> _invitationChildren(Uri link, GainerColors colors) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        0,
      ),
      child: Text(
        link.toString(),
        style: GainerTypography.body.copyWith(color: colors.primaryText),
      ),
    ),
    if (_invitationExpiresAt case final expires?)
      Padding(
        padding: const EdgeInsets.fromLTRB(
          GainerSpacing.m,
          GainerSpacing.xs,
          GainerSpacing.m,
          GainerSpacing.s,
        ),
        child: Text(
          'Gültig bis ${formatGermanDateTime(expires, relative: false)}',
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
      ),
    GainerCopyRow(
      rowKey: const ValueKey('invitation-link-copy'),
      title: 'Einladungslink kopieren',
      text: link.toString(),
    ),
  ];

  List<Widget> _accountChildren() {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CupertinoActivityIndicator()),
        ),
      ];
    }
    return [
      for (final account in _accounts) ...[
        _accountRow(account),
        if (_deleteFailure case (accountId: final id, message: final message)
            when id == account.accountId)
          ..._deleteFailureChildren(account, message),
      ],
    ];
  }

  Widget _accountRow(ApiAccountSummary account) {
    final deleting = _deletingId == account.accountId;
    return GainerListRow(
      key: ValueKey('account-${account.accountId}'),
      title: account.email,
      subtitle: deleting ? 'Wird gelöscht …' : _describe(account),
      onTap: _rowAction(account),
      trailing: deleting
          ? const CupertinoActivityIndicator(key: ValueKey('account-deleting'))
          : _statusSwitch(account),
    );
  }

  /// Rollen gibt es nur für aktive Konten; ausstehende haben noch kein
  /// Passwort, Aktivieren bewirkt bei ihnen nichts. Deaktivierte fremde
  /// Konten lassen sich löschen.
  VoidCallback? _rowAction(ApiAccountSummary account) {
    if (_busy) return null;
    if (account.status == ApiAccountStatus.active) {
      return () => _showRoleActions(account);
    }
    if (_isDeletable(account)) return () => _showDeleteActions(account);
    return null;
  }

  bool _isDeletable(ApiAccountSummary account) =>
      account.status == ApiAccountStatus.deactivated && !_isOwnAccount(account);

  List<Widget> _deleteFailureChildren(
    ApiAccountSummary account,
    String message,
  ) => [
    GainerErrorText(
      message,
      occurrence: _errorCount,
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        GainerSpacing.s,
      ),
    ),
    GainerListRow(
      key: ValueKey('account-delete-retry-${account.accountId}'),
      title: 'Erneut versuchen',
      leadingIcon: CupertinoIcons.arrow_clockwise,
      enabled: !_busy,
      onTap: () => _delete(account),
    ),
  ];

  /// Ausstehende Konten haben keinen Schalter; das eigene lässt sich nicht
  /// deaktivieren.
  Widget? _statusSwitch(ApiAccountSummary account) {
    if (account.status == ApiAccountStatus.pending) return null;
    final locked = _isOwnAccount(account) || _busy;
    return GainerSwitch(
      value: account.isActive,
      onChanged: locked ? null : (value) => _setStatus(account, value),
    );
  }

  static String _describe(ApiAccountSummary account) {
    final status = switch (account.status) {
      ApiAccountStatus.active => 'Aktiv',
      ApiAccountStatus.pending => 'Ausstehend',
      ApiAccountStatus.deactivated => 'Deaktiviert',
    };
    final described = account.isAccountOperator ? 'Admin · $status' : status;
    if (!account.deletionRequested) return described;
    return '$described · $deletionRequestedLabel'
        '${_deletionReason(account.deletionRequestReason)}';
  }

  static String _deletionReason(ApiDeletionRequestReason? reason) =>
      switch (reason) {
        ApiDeletionRequestReason.consentWithdrawn =>
          ' · $deletionReasonConsentWithdrawn',
        ApiDeletionRequestReason.deletionRequested =>
          ' · $deletionReasonOwnRequest',
        null => '',
      };

  bool _isOwnAccount(ApiAccountSummary account) =>
      account.accountId.toLowerCase() ==
      widget.controller.account?.session.userId.toLowerCase();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerScaffold(
      title: 'Kontoverwaltung',
      children: [
        GainerGroupedSection(
          header: 'Einladung ausstellen',
          children: [
            CupertinoTextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              placeholder: 'E-Mail-Adresse',
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _createInvitation(),
              style: GainerTypography.body.copyWith(color: colors.primaryText),
              placeholderStyle: GainerTypography.body.copyWith(
                color: colors.placeholderText,
              ),
              padding: const EdgeInsets.all(GainerSpacing.m),
              decoration: const BoxDecoration(),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.s),
        GainerPillButton(
          label: 'Einladung erstellen',
          expand: true,
          isLoading: _inviting,
          onPressed: _busy ? null : _createInvitation,
        ),
        if (_error case final message?)
          GainerErrorText(
            message,
            // Ladefehler beim Öffnen sind keine Folge einer eigenen Aktion.
            haptic: message != _loadError,
            occurrence: _errorCount,
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
        if (_issuedInvitation case final link?) ...[
          const SizedBox(height: GainerSpacing.l),
          GainerGroupedSection(
            header: 'Einladungslink',
            footer: 'Diesen Link einmalig sicher an die Person weitergeben. Auf dem iPhone öffnet er Gainer direkt.',
            children: _invitationChildren(link, colors),
          ),
        ],
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('account-operator-feedback'),
              title: 'Feedback',
              leadingIcon: CupertinoIcons.bubble_left,
              value: switch (_newFeedback) {
                final count? when count > 0 => '$count neu',
                _ => null,
              },
              showChevron: true,
              onTap: _openFeedback,
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: 'Konten',
          footer: 'Tippe auf ein aktives Konto, um Adminrechte zu vergeben oder zu entziehen, und auf ein deaktiviertes, um es endgültig zu löschen.',
          children: [
            ..._accountChildren(),
            GainerListRow(
              title: 'Liste aktualisieren',
              leadingIcon: CupertinoIcons.arrow_clockwise,
              enabled: !_loading && !_busy,
              onTap: _load,
            ),
          ],
        ),
      ],
    );
  }
}
