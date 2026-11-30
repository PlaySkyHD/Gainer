import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/models/api/api_models.dart';
import '../../../data/services/api/api_client.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';

/// Passkeys des Kontos: anlegen (Face ID) und per Wischen entfernen.
class PasskeysScreen extends StatefulWidget {
  const PasskeysScreen({required this.controller, super.key});

  final MobileAuthController controller;

  @override
  State<PasskeysScreen> createState() => _PasskeysScreenState();
}

class _PasskeysScreenState extends State<PasskeysScreen> {
  List<ApiPasskey> _passkeys = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  static const _loadError =
      'Passkeys konnten nicht geladen werden. Prüfe deine Verbindung.';

  bool get _online => widget.controller.account?.online ?? false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_online) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final passkeys = await widget.controller.listPasskeys();
      if (!mounted) return;
      setState(() => _passkeys = passkeys);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = _loadError);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final created = await _addConfirmingPassword();
      if (!mounted) return;
      if (created == null) return;
      setState(() => _passkeys = [..._passkeys, created]);
      unawaited(showGainerConfirmation(context, 'Passkey hinzugefügt'));
    } on _PasswordMissing {
      if (!mounted) return;
      setState(() => _error = 'Ohne Passwort lässt sich kein Passkey anlegen.');
    } on _PasswordRejected {
      if (!mounted) return;
      setState(() => _error = 'Das Passwort war falsch.');
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error =
            'Der Passkey konnte nicht angelegt werden. Versuche es erneut.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Kurz nach der Anmeldung geht es ohne Passwort, danach fragt der Server
  /// es erneut ab, damit ein gestohlener Token allein keinen Passkey anlegt.
  /// Null bei Abbruch.
  Future<ApiPasskey?> _addConfirmingPassword() async {
    try {
      return await widget.controller.addPasskey();
    } on ApiException catch (error) {
      if (error.code != 'reauthentication_required') rethrow;
    }
    final password = await _askPassword();
    if (password == null) return null;
    // „Weiter“ mit leerem Feld ist kein stiller Abbruch, sondern ein Hinweis.
    if (password.isEmpty) throw _PasswordMissing();
    try {
      return await widget.controller.addPasskey(password: password);
    } on ApiException catch (error) {
      if (error.code == 'reauthentication_required') throw _PasswordRejected();
      rethrow;
    }
  }

  /// Null bei „Abbrechen“, leer bei „Weiter“ ohne Eingabe.
  Future<String?> _askPassword() async {
    // Der Dialog besitzt das Textfeld und liefert den Text beim Schließen.
    final password = await showCupertinoDialog<String>(
      context: context,
      builder: (_) => const _PasswordDialog(),
    );
    return password;
  }

  Future<void> _remove(ApiPasskey passkey) async {
    final previous = _passkeys;
    setState(() {
      _passkeys = [
        for (final item in _passkeys)
          if (item.id != passkey.id) item,
      ];
      _error = null;
    });
    try {
      await widget.controller.removePasskey(passkey.id);
      if (!mounted) return;
      unawaited(
        showGainerConfirmation(
          context,
          'Passkey entfernt',
          kind: GainerConfirmationKind.deleted,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _passkeys = previous;
        _error = 'Der Passkey konnte nicht entfernt werden.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerScaffold(
      title: 'Passkeys',
      trailing: [
        GainerToolbarButton(
          icon: CupertinoIcons.add,
          semanticLabel: 'Passkey hinzufügen',
          onPressed: _online && !_busy && !_loading ? _add : null,
        ),
      ],
      children: [
        GainerGroupedSection(
          footer: _online
              ? 'Mit einem Passkey meldest du dich per Face ID an, ohne Passwort. Er liegt im iCloud-Schlüsselbund. Dein Passwort bleibt gültig.'
              : 'Passkeys lassen sich nur mit Verbindung verwalten.',
          children: _rows(colors),
        ),
        if (_error case final message?)
          GainerErrorText(
            message,
            key: const ValueKey('passkeys-error'),
            // Ladefehler beim Öffnen sind keine Folge einer eigenen Aktion.
            haptic: message != _loadError,
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
      ],
    );
  }

  List<Widget> _rows(GainerColors colors) {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(GainerSpacing.l),
          child: Center(child: CupertinoActivityIndicator()),
        ),
      ];
    }
    if (_passkeys.isEmpty) {
      return [
        GainerListRow(
          title: 'Passkey hinzufügen',
          leadingIcon: CupertinoIcons.lock_shield,
          enabled: _online && !_busy,
          onTap: _add,
        ),
      ];
    }
    return [
      for (final passkey in _passkeys)
        GainerSwipeToDelete(
          dismissKey: ValueKey('passkey-${passkey.id}'),
          label: 'Entfernen',
          confirm: () => confirmGainerDelete(
            context,
            title: 'Passkey entfernen?',
            message: 'Danach meldest du dich auf diesem Weg nicht mehr an. Entferne ihn zusätzlich in den iPhone-Einstellungen unter Passwörter.',
            deleteLabel: 'Entfernen',
          ),
          onDeleted: () => _remove(passkey),
          child: GainerListRow(
            title: passkey.name,
            subtitle: 'Erstellt am ${formatGermanDate(passkey.createdAt)}',
            leadingIcon: CupertinoIcons.lock_shield,
          ),
        ),
    ];
  }
}

final class _PasswordRejected implements Exception {}

final class _PasswordMissing implements Exception {}

/// Hält den Controller des Passwortfelds im State, damit er erst mit dem Dialog
/// entsorgt wird. Die Ausblend-Animation zeigt das Feld noch nach dem `pop`.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // Die Aktion „Weiter“ trägt den aktuellen Text als Ergebnis. Der Controller
    // meldet auch Autofill, das `onChanged` nicht auslöst.
    return ListenableBuilder(
      listenable: _field,
      builder: (context, _) => GainerStackedDialog<String?>(
        title: 'Passwort bestätigen',
        message: 'Gib dein Passwort ein, um einen neuen Passkey anzulegen.',
        content: _passwordField(context, colors),
        actions: [
          GainerDialogAction(label: 'Weiter', value: _field.text),
          const GainerDialogAction(label: 'Abbrechen', value: null),
        ],
      ),
    );
  }

  Widget _passwordField(BuildContext context, GainerColors colors) {
    return CupertinoTextField(
      controller: _field,
      placeholder: 'Passwort',
      obscureText: true,
      autofocus: true,
      autocorrect: false,
      autofillHints: const [AutofillHints.password],
      style: GainerTypography.body.copyWith(color: colors.primaryText),
      placeholderStyle: GainerTypography.body.copyWith(
        color: colors.placeholderText,
      ),
      onSubmitted: (_) => Navigator.of(context).pop(_field.text),
    );
  }
}
