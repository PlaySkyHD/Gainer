import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../data/repositories/privacy/health_consent_repository.dart';
import 'health_consent_screen.dart';

/// Zeigt [HealthConsentScreen] statt [child], solange laut Server die
/// Einwilligung in die Verarbeitung von Gesundheitsdaten fehlt. Ein
/// unbekannter Stand (offline, Fehler) blockiert nicht; der Server setzt die
/// Einwilligung durch.
class HealthConsentGate extends StatefulWidget {
  const HealthConsentGate({
    required this.consent,
    required this.decline,
    required this.child,
    this.onRequired,
    super.key,
  });

  final HealthConsentRepository consent;

  /// „Ablehnen“: meldet über den bestehenden Abmeldeweg ab.
  final Future<void> Function() decline;

  /// Läuft, sobald die Einwilligung fehlt, etwa um offene Vollbilder im
  /// Root-Navigator zu schließen, die den Bildschirm sonst verdecken.
  final Future<void> Function()? onRequired;
  final Widget child;

  @override
  State<HealthConsentGate> createState() => _HealthConsentGateState();
}

class _HealthConsentGateState extends State<HealthConsentGate> {
  @override
  void initState() {
    super.initState();
    widget.consent.granted.addListener(_changed);
  }

  @override
  void didUpdateWidget(HealthConsentGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.consent, widget.consent)) {
      oldWidget.consent.granted.removeListener(_changed);
      widget.consent.granted.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.consent.granted.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (widget.consent.granted.value == false) {
      final close = widget.onRequired;
      if (close != null) unawaited(close());
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (widget.consent.granted.value == false) {
      return HealthConsentScreen(
        consent: widget.consent,
        decline: widget.decline,
      );
    }
    return widget.child;
  }
}
