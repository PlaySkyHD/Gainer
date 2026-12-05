import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/services/auth/invitation_link.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../../domain/models/access/invitation_password_policy.dart';
import '../../core/components/components.dart';
import '../../core/privacy/ai_consent_prompt.dart';
import '../../core/theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({required this.controller, super.key});
  final MobileAuthController controller;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _invitation = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _busy = false;

  /// Das Token kam aus einem Einladungslink; die Fußnote sagt das.
  bool _fromLink = false;

  /// Welcher Knopf gerade lädt; den Spinner zeigt nur der gedrückte.
  bool _passkeyPending = false;
  bool _acceptingInvitation = false;
  String? _localError;

  /// Zählt Absendeversuche, damit ein wiederholter Fehler erneut angesagt
  /// wird.
  int _attempts = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    // Ohne `clearError`: Die Meldung an den Controller fiele mitten in den
    // Aufbau des Elternteils. Nach dem Abmelden ist sie ohnehin leer.
    _adoptInvitationLink(clearControllerError: false);
  }

  @override
  void didUpdateWidget(AuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _email.dispose();
    _password.dispose();
    _invitation.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted ||
        _busy ||
        widget.controller.account != null ||
        widget.controller.pendingInvitationToken == null) {
      return;
    }
    setState(() => _adoptInvitationLink(clearControllerError: true));
  }

  /// Öffnet „Einladung annehmen“ mit dem Token aus dem Link. Angenommen wird
  /// erst mit dem Passwort, das die Person selbst festlegt.
  void _adoptInvitationLink({required bool clearControllerError}) {
    // Gelang die Anmeldung, fragt die Shell nach dem Link, nicht diese Seite.
    if (_busy || widget.controller.account != null) return;
    final token = widget.controller.takePendingInvitation();
    if (token == null) return;
    _invitation.text = token;
    _password.clear();
    _acceptingInvitation = true;
    _fromLink = true;
    _localError = null;
    if (clearControllerError) widget.controller.clearError();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _passwordFocus.requestFocus();
    });
  }

  Future<void> _login() async {
    if (_busy) return;
    setState(() {
      _localError = null;
      _busy = true;
      _attempts++;
    });
    if (_acceptingInvitation) {
      final token = extractInvitationToken(_invitation.text);
      if (token.isEmpty) {
        _localError =
            'Gib einen gültigen Einladungscode oder Einladungslink ein.';
      } else {
        await widget.controller.acceptInvitation(token, _password.text);
        // Auch ein Passwortfehler setzt `errorMessage`: Nur die tatsächliche
        // Annahme verlässt den Einladungsmodus.
        if (mounted && widget.controller.errorMessage == null) {
          _leaveInvitationMode();
        } else if (mounted && _passwordError != null) {
          _passwordFocus.requestFocus();
        }
      }
    } else {
      await widget.controller.login(_email.text, _password.text);
    }
    if (mounted) {
      setState(() => _busy = false);
      // Ein Link, der während der Anmeldung kam, wartet bis hierher.
      _onControllerChanged();
    }
  }

  /// Nach angenommener Einladung ist das Token verbraucht: zurück zur Anmeldung.
  void _leaveInvitationMode() {
    _invitation.clear();
    _password.clear();
    _acceptingInvitation = false;
    _fromLink = false;
  }

  /// Fehler im Formularbereich; ein Passwortfehler steht am Feld.
  String? get _formError {
    if (_localError case final local?) return local;
    final controller = widget.controller;
    return controller.errorTarget == AuthErrorTarget.form
        ? controller.errorMessage
        : null;
  }

  String? get _passwordError {
    final controller = widget.controller;
    if (!_acceptingInvitation ||
        _localError != null ||
        controller.errorTarget != AuthErrorTarget.password) {
      return null;
    }
    return controller.errorMessage;
  }

  Future<void> _loginWithPasskey() async {
    if (_busy) return;
    setState(() {
      _localError = null;
      _busy = true;
      _passkeyPending = true;
    });
    await widget.controller.loginWithPasskey();
    if (mounted) {
      setState(() {
        _busy = false;
        _passkeyPending = false;
      });
      _onControllerChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return CupertinoPageScaffold(
      backgroundColor: colors.background,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.all(GainerSpacing.l),
              shrinkWrap: true,
              children: [
                Icon(
                  CupertinoIcons.sportscourt,
                  size: 52,
                  color: colors.accent,
                ),
                const SizedBox(height: 18),
                // Seitentitel in `display` wie alle großen Titel (Spec 4.2).
                Text(
                  'Gainer',
                  textAlign: TextAlign.center,
                  style: GainerTypography.display.copyWith(
                    color: colors.primaryText,
                  ),
                ),
                const SizedBox(height: 28),
                GainerSegmentedControl<bool>(
                  options: const {
                    false: 'Anmelden',
                    true: 'Einladung annehmen',
                  },
                  value: _acceptingInvitation,
                  onChanged: (value) {
                    if (_busy) return;
                    _password.clear();
                    widget.controller.clearError();
                    setState(() {
                      _acceptingInvitation = value;
                      _fromLink = false;
                      _localError = null;
                    });
                  },
                ),
                const SizedBox(height: 18),
                GainerGroupedSection(
                  footer: _footer(),
                  children: [
                    if (_acceptingInvitation)
                      _AuthField(
                        controller: _invitation,
                        keyboardType: TextInputType.url,
                        placeholder: 'Einladungscode oder Einladungslink',
                        textInputAction: TextInputAction.next,
                      )
                    else
                      _AuthField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username],
                        placeholder: 'E-Mail-Adresse',
                        textInputAction: TextInputAction.next,
                      ),
                    if (_acceptingInvitation)
                      _newPasswordRow()
                    else
                      _AuthField(
                        controller: _password,
                        focusNode: _passwordFocus,
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        placeholder: 'Passwort',
                        onSubmitted: (_) => _login(),
                      ),
                  ],
                ),
                if (_formError case final message?)
                  GainerErrorText(
                    message,
                    key: const ValueKey('auth-error'),
                    occurrence: _attempts,
                    padding: const EdgeInsets.only(top: 14),
                  ),
                if (widget.controller.statusMessage case final message?)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: GainerTypography.body.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                GainerPillButton(
                  label: _acceptingInvitation
                      ? 'Einladung bestätigen'
                      : 'Anmelden',
                  expand: true,
                  isLoading: _busy && !_passkeyPending,
                  onPressed: _busy ? null : _login,
                ),
                if (!_acceptingInvitation) ...[
                  const SizedBox(height: GainerSpacing.s),
                  GainerPillButton(
                    label: 'Mit Passkey anmelden',
                    icon: CupertinoIcons.lock_shield,
                    variant: GainerPillVariant.tonal,
                    expand: true,
                    isLoading: _passkeyPending,
                    onPressed: _busy ? null : _loginWithPasskey,
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  'Deine Trainings- und Ernährungseinträge werden pro Konto lokal gespeichert und bleiben bei einem Verbindungsabbruch erhalten.',
                  textAlign: TextAlign.center,
                  style: GainerTypography.label.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
                const SizedBox(height: GainerSpacing.s),
                // Teil der Liste: scrollt bei großer Schrift und Tastatur mit
                // und überdeckt keine Eingabefelder.
                // Mittig und nur so breit wie der Text; bei großer Schrift
                // bricht er um, statt überzulaufen.
                Center(
                  child: IntrinsicWidth(
                    child: GainerTextAction(
                      key: const ValueKey('auth-privacy-policy'),
                      label: 'Datenschutz',
                      chevron: true,
                      onPressed: _openPrivacyPolicy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Passwortfeld der Einladung mit dauerhaftem Regelhinweis und dem
  /// Feldfehler direkt darunter. VoiceOver liest die Regeln als Hinweis des
  /// Felds; der sichtbare Text ist deshalb von der Semantik ausgenommen.
  Widget _newPasswordRow() {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          hint: invitationPasswordRules,
          child: _AuthField(
            controller: _password,
            focusNode: _passwordFocus,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            placeholder: 'Neues Passwort',
            onChanged: (_) {
              // Die Korrektur beginnt: Der alte Feldfehler passt nicht mehr.
              if (_passwordError == null) return;
              setState(widget.controller.clearPasswordError);
            },
            onSubmitted: (_) => _login(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            0,
            GainerSpacing.m,
            GainerSpacing.s,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(
                child: Text(
                  invitationPasswordRules,
                  key: const ValueKey('auth-password-rules'),
                  style: GainerTypography.footnote.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ),
              if (_passwordError case final message?)
                GainerErrorText(
                  message,
                  key: const ValueKey('auth-password-error'),
                  occurrence: _attempts,
                  padding: const EdgeInsets.only(top: GainerSpacing.xs),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Öffnet die Datenschutzerklärung schon vor der Anmeldung.
  void _openPrivacyPolicy() {
    final controller = widget.controller;
    unawaited(
      openPrivacyPolicy(
        context,
        () => controller.externalUrls.openExternalUrl(
          controller.configuration.privacyPolicyUri,
        ),
      ),
    );
  }

  String _footer() {
    if (!_acceptingInvitation) {
      return 'Melde dich mit deinem bestehenden Konto an.';
    }
    return _fromLink
        ? 'Einladungslink erkannt. Lege dein Passwort fest.'
        : 'Gib deinen Einladungscode oder -link ein und lege ein Passwort fest.';
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.placeholder,
    this.focusNode,
    this.keyboardType,
    this.autofillHints,
    this.obscureText = false,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String placeholder;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return CupertinoTextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      placeholder: placeholder,
      obscureText: obscureText,
      textInputAction: textInputAction,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: GainerTypography.body.copyWith(color: colors.primaryText),
      placeholderStyle: GainerTypography.body.copyWith(
        color: colors.placeholderText,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: GainerSpacing.s,
      ),
      decoration: const BoxDecoration(),
    );
  }
}
