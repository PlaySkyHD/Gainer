import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';

/// Fragt nach, wenn ein Einladungslink eintrifft, während ein Konto
/// angemeldet ist. Die App wechselt nie still das Konto: Erst „Abmelden“
/// meldet ab, danach öffnet die Anmeldung die Einladung. „Abbrechen“
/// verwirft den Link.
class InvitationLinkPrompt extends StatefulWidget {
  const InvitationLinkPrompt({
    required this.controller,
    required this.child,
    super.key,
  });

  final MobileAuthController controller;
  final Widget child;

  @override
  State<InvitationLinkPrompt> createState() => _InvitationLinkPromptState();
}

class _InvitationLinkPromptState extends State<InvitationLinkPrompt> {
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    // Ein Link, der beim Start eintraf, wartet bis hierher.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onControllerChanged());
  }

  @override
  void didUpdateWidget(InvitationLinkPrompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    final controller = widget.controller;
    if (!mounted ||
        _asking ||
        controller.pendingInvitationToken == null ||
        controller.account == null) {
      return;
    }
    _asking = true;
    unawaited(_ask());
  }

  Future<void> _ask() async {
    final controller = widget.controller;
    final email = controller.account?.session.email;
    final logout = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Einladung annehmen?',
      message: email == null
          ? 'Die Einladung gilt für ein neues Konto. Dafür meldet Gainer dich auf diesem iPhone ab. Deine Einträge bleiben gespeichert.'
          : 'Du bist als $email angemeldet. Die Einladung gilt für ein neues Konto. Dafür meldet Gainer dich auf diesem iPhone ab. Deine Einträge bleiben gespeichert.',
      actions: const [
        GainerDialogAction(label: 'Abmelden', value: true, destructive: true),
        GainerDialogAction(label: 'Abbrechen', value: false, isCancel: true),
      ],
    );
    if (logout == true) {
      // Die Anmeldung übernimmt das ausstehende Token nach dem Abmelden.
      await controller.logout();
    } else {
      controller.discardPendingInvitation();
    }
    if (mounted) _asking = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
