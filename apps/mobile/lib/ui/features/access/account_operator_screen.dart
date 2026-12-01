import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/models/api/api_models.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';

class AccountOperatorScreen extends StatefulWidget {
  const AccountOperatorScreen({required this.controller, super.key});

  final MobileAuthController controller;

  @override
  State<AccountOperatorScreen> createState() => _AccountOperatorScreenState();
}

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

  static const _loadError =
      'Konten konnten nicht geladen werden. Prüfe deine Verbindung und Rolle.';

  void _fail(String message) => setState(() {
    _error = message;
    _errorCount++;
  });
  Uri? _issuedInvitation;
  DateTime? _invitationExpiresAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final accounts = await widget.controller.listOperatorAccounts();
      if (!mounted) return;
      setState(() => _accounts = accounts);
    } catch (_) {
      if (!mounted) return;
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
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.setOperatorAccountStatus(
        account.accountId,
        active,
      );
      await _load();
    } catch (_) {
      if (mounted) {
        _fail('Der Kontostatus konnte nicht geändert werden.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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

  List<Widget> _accountChildren(GainerColors colors) {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CupertinoActivityIndicator()),
        ),
      ];
    }
    return [for (final account in _accounts) _accountRow(account, colors)];
  }

  Widget _accountRow(ApiAccountSummary account, GainerColors colors) =>
      GainerListRow(
        title: account.email,
        subtitle: account.isActive ? 'Aktiv' : 'Deaktiviert',
        trailing: CupertinoSwitch(
          value: account.isActive,
          onChanged: _isOwnAccount(account) || _busy
              ? null
              : (value) => _setStatus(account, value),
        ),
      );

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
            footer: 'Diesen Link einmalig sicher an die Person weitergeben.',
            children: _invitationChildren(link, colors),
          ),
        ],
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: 'Konten',
          children: [
            ..._accountChildren(colors),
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
