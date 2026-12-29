import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../data/repositories/profile/personal_data.dart';
import 'personal_data_screen.dart';

/// Öffnet „Persönliche Daten“ einmal von selbst, wenn Pflichtangaben fehlen
/// (#424). Geöffnet wird nur, wenn [canOpen] es erlaubt (Übersicht sichtbar,
/// kein Training, keine Cardio-Einheit) und kein anderes Vollbild oder Sheet
/// offen ist; sonst bleibt die Öffnung ausstehend und wird bei jeder Meldung
/// von [triggers] neu geprüft. Das Flag setzt erst die sichtbare Seite.
class PersonalDataPrompt extends StatefulWidget {
  const PersonalDataPrompt({
    required this.personalData,
    required this.canOpen,
    required this.triggers,
    required this.child,
    this.beforeFirstCheck,
    this.onOpenChanged,
    super.key,
  });

  final PersonalData personalData;
  final bool Function() canOpen;
  final Listenable triggers;
  final Widget child;

  /// Läuft vor der ersten Prüfung, etwa bis das aktive Training geladen ist.
  final Future<void> Function()? beforeFirstCheck;

  /// Meldet, wenn sich die Seite von selbst öffnet und wenn sie wieder zu ist.
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<PersonalDataPrompt> createState() => _PersonalDataPromptState();
}

class _PersonalDataPromptState extends State<PersonalDataPrompt> {
  bool _ready = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _listen(widget);
    unawaited(_prepare());
  }

  @override
  void didUpdateWidget(PersonalDataPrompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.personalData, widget.personalData) ||
        !identical(oldWidget.triggers, widget.triggers)) {
      _unlisten(oldWidget);
      _listen(widget);
    }
    if (!identical(oldWidget.personalData, widget.personalData)) {
      // Kontowechsel: Ein ausstehender Hinweis des alten Kontos verfällt.
      _ready = false;
      _opening = false;
      unawaited(_prepare());
    }
  }

  @override
  void dispose() {
    _unlisten(widget);
    super.dispose();
  }

  void _listen(PersonalDataPrompt widget) {
    widget.personalData.state.addListener(_schedule);
    widget.triggers.addListener(_schedule);
  }

  void _unlisten(PersonalDataPrompt widget) {
    widget.personalData.state.removeListener(_schedule);
    widget.triggers.removeListener(_schedule);
  }

  Future<void> _prepare() async {
    final personalData = widget.personalData;
    try {
      await widget.beforeFirstCheck?.call();
      await personalData.ensureLoaded();
    } on Object {
      // Ohne geladenen Stand bleibt der Hinweis aus.
      return;
    }
    if (!mounted || !identical(personalData, widget.personalData)) return;
    _ready = true;
    _schedule();
  }

  /// Prüft nach dem nächsten Bild; ohne andere Änderung wird eins angefordert.
  void _schedule() {
    if (!_ready || _opening) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _check())
      ..ensureVisualUpdate();
  }

  void _check() {
    if (!mounted || !_ready || _opening) return;
    final personalData = widget.personalData;
    if (!personalData.state.value.promptDue || !widget.canOpen()) return;
    // Ein anderes Vollbild oder Sheet liegt oben: später erneut prüfen.
    if (Navigator.of(context, rootNavigator: true).canPop()) return;
    _opening = true;
    final onOpenChanged = widget.onOpenChanged;
    onOpenChanged?.call(true);
    unawaited(
      openPersonalData(
        context,
        personalData,
        prompted: true,
        onShown: () => unawaited(personalData.markPromptShown()),
      ).whenComplete(() {
        onOpenChanged?.call(false);
        if (!mounted) return;
        if (identical(personalData, widget.personalData)) _opening = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
