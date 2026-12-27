import 'package:flutter/cupertino.dart';

import 'gainer_stacked_dialog.dart';

/// Schützt ein Sheet mit Eingaben: Das X von `GainerSheetHeader`, Tippen auf
/// den Hintergrund oder Zurück schließt es erst nach Rückfrage, wenn [isDirty]
/// Änderungen meldet. Wischen fragt nur mit
/// `GainerSwipeToDismiss(respectPopScope: true)`. Eigene Tasten im Sheet, die
/// `Navigator.pop` rufen („Abbrechen“, „Fertig“), schließen weiterhin direkt.
class GainerSheetDiscardGuard extends StatefulWidget {
  const GainerSheetDiscardGuard({
    required this.isDirty,
    required this.child,
    this.listenable,
    super.key,
  });

  /// Wird bei jedem Neuaufbau gelesen; den aktuellen Stand also in der
  /// Closure lesen, nicht vorher einfangen.
  final bool Function() isDirty;

  /// Löst bei Eingaben einen Neuaufbau aus, damit der Schutz dem Stand folgt.
  final Listenable? listenable;
  final Widget child;

  @override
  State<GainerSheetDiscardGuard> createState() =>
      _GainerSheetDiscardGuardState();
}

class _GainerSheetDiscardGuardState extends State<GainerSheetDiscardGuard> {
  @override
  void initState() {
    super.initState();
    widget.listenable?.addListener(_changed);
  }

  @override
  void didUpdateWidget(GainerSheetDiscardGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable?.removeListener(_changed);
      widget.listenable?.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.listenable?.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  Future<void> _ask() async {
    final discard = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Änderungen verwerfen?',
      message: 'Deine Eingaben in diesem Fenster gehen verloren.',
      actions: const [
        GainerDialogAction(label: 'Verwerfen', value: true, destructive: true),
        GainerDialogAction(label: 'Weiter bearbeiten', value: false),
      ],
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: !widget.isDirty(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _ask();
      },
      child: widget.child,
    );
  }
}
