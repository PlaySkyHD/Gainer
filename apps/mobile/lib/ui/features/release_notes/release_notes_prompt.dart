import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/release_notes/release_notes_repository.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../../domain/models/release_notes/release_notes.dart';
import '../../core/components/components.dart';
import 'release_notes_sheet.dart';

/// Wie das Sheet geschlossen wurde.
enum _Outcome {
  /// Der Nutzer hat „Weiter“ getippt.
  continued,

  /// Eine Einladung kam dazwischen; das Sheet kommt später wieder.
  yielded,
}

/// Zeigt nach einem App-Update einmal das Sheet „Neu in Gainer X.Y.Z“ mit den
/// gebündelten Release Notes. Die gesehene Version gilt je Installation.
///
/// Ohne gespeicherte Version zeigt es das Sheet nur, wenn der Start ein
/// Konto wiederhergestellt hat (Update von einer Version ohne diese
/// Funktion); nach einer neuen Anmeldung (Neuinstallation) speichert es die
/// Version still. Eine offene Einladung hat Vorrang: Das Sheet wartet und
/// weicht dem Einladungsdialog, ohne als gesehen zu gelten.
class ReleaseNotesPrompt extends StatefulWidget {
  const ReleaseNotesPrompt({
    required this.controller,
    required this.child,
    this.loadNotes = loadBundledReleaseNotes,
    this.onDecided,
    super.key,
  });

  final MobileAuthController controller;
  final Widget child;
  final Future<ReleaseNotes?> Function() loadNotes;

  /// Meldet, ob das Sheet in diesem Start erschienen ist: `true` beim
  /// Zeigen, `false`, sobald feststeht, dass es nichts zu zeigen gibt.
  final ValueChanged<bool>? onDecided;

  @override
  State<ReleaseNotesPrompt> createState() => _ReleaseNotesPromptState();
}

class _ReleaseNotesPromptState extends State<ReleaseNotesPrompt> {
  late final Future<ReleaseNotes?> _notes = widget.loadNotes();
  bool _checking = false;
  bool _handled = false;
  ModalRoute<_Outcome>? _sheetRoute;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onControllerChanged());
  }

  @override
  void didUpdateWidget(ReleaseNotesPrompt oldWidget) {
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

  bool get _invitationPending =>
      widget.controller.pendingInvitationToken != null;

  void _onControllerChanged() {
    if (!mounted) return;
    final route = _sheetRoute;
    // Ein entferntes Sheet baut beim Abbau noch einmal und meldet dabei seine
    // Route erneut; nur ein aktives Sheet zählt als offen.
    if (route != null && route.isActive) {
      // Nie gleichzeitig mit dem Einladungsdialog: das Sheet weicht.
      if (_invitationPending) {
        route.navigator?.removeRoute(route, _Outcome.yielded);
      }
      return;
    }
    _sheetRoute = null;
    if (_checking || _handled) return;
    _checking = true;
    unawaited(_checkSafely().whenComplete(() => _checking = false));
  }

  /// Ein Fehler beim Lesen (etwa eine schon geschlossene Datenbank) zeigt
  /// still nichts; beim nächsten Start wird erneut geprüft.
  Future<void> _checkSafely() async {
    try {
      await _check();
    } on Object {
      _finish();
    }
  }

  /// In diesem Start gibt es nichts mehr zu zeigen.
  void _finish() {
    _handled = true;
    // Abgebaut während des Lesens: Der Nachfolger prüft selbst.
    if (mounted) widget.onDecided?.call(false);
  }

  Future<void> _check() async {
    final controller = widget.controller;
    final store = controller.releaseNotesSeen;
    if (controller.account == null || _invitationPending || store == null) {
      return;
    }
    final notes = await _notes;
    if (notes == null) {
      _finish();
      return;
    }
    final seen = await store.read();
    if (seen != null && compareReleaseVersions(seen, notes.version) >= 0) {
      _finish();
      return;
    }
    if (seen == null && !controller.restoredAccountAtStartup) {
      await _markSeen(store, notes.version);
      _finish();
      return;
    }
    if (!mounted || controller.account == null || _invitationPending) return;
    await _show(notes, store);
  }

  Future<void> _show(ReleaseNotes notes, ReleaseNotesSeenStore store) async {
    widget.onDecided?.call(true);
    final outcome = await showGainerSheet<_Outcome>(
      context: context,
      builder: (sheetContext) {
        _sheetRoute = ModalRoute.of<_Outcome>(sheetContext);
        return ReleaseNotesSheet(
          notes: notes,
          onContinue: () => Navigator.of(sheetContext).pop(_Outcome.continued),
        );
      },
    );
    _sheetRoute = null;
    // Weiter, Wischen, X und Hintergrund zählen als gesehen.
    if (outcome == _Outcome.yielded) return;
    await _markSeen(store, notes.version);
  }

  Future<void> _markSeen(ReleaseNotesSeenStore store, String version) async {
    _handled = true;
    try {
      await store.markSeen(version);
    } on Object {
      // Ohne Speicher erscheint das Sheet beim nächsten Start erneut.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
