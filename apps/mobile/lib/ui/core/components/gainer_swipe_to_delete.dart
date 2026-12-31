import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../theme.dart';
import 'gainer_haptics.dart';
import 'gainer_stacked_dialog.dart';

/// Fragt mit einem gestapelten Dialog nach, ob gelöscht werden soll.
Future<bool> confirmGainerDelete(
  BuildContext context, {
  required String title,
  required String message,
  String deleteLabel = 'Löschen',
}) async {
  final confirmed = await showGainerStackedDialog<bool>(
    context: context,
    title: title,
    message: message,
    actions: [
      GainerDialogAction(label: deleteLabel, value: true, destructive: true),
      const GainerDialogAction(label: 'Abbrechen', value: false),
    ],
  );
  return confirmed ?? false;
}

/// Meldet jede Verschiebung eines [GainerSwipeToDelete] nach oben im Baum.
/// Eine Seite kann damit Aktionen sperren, solange eine Zeile verschoben ist.
class GainerSwipeNotification extends Notification {
  const GainerSwipeNotification({required this.atRest});

  /// Die Zeile liegt wieder an ihrem Platz.
  final bool atRest;
}

/// Listenzeile, die sich nach links wischen und nach Bestätigung löschen lässt.
/// VoiceOver erreicht dasselbe über die Aktion [label] („Löschen“), weil
/// Wischen mit VoiceOver nicht geht. Bestätigtes Löschen gibt Lösch-Haptik.
class GainerSwipeToDelete extends StatelessWidget {
  const GainerSwipeToDelete({
    required this.dismissKey,
    required this.confirm,
    required this.onDeleted,
    required this.child,
    this.label = 'Löschen',
    this.semanticsActions = const {},
    super.key,
  });

  final Key dismissKey;

  /// Weitere VoiceOver-Aktionen der Zeile, etwa „Nach oben“ und „Nach
  /// unten“ zum Umsortieren; sie stehen vor [label].
  final Map<CustomSemanticsAction, VoidCallback> semanticsActions;

  /// Liefert true, wenn wirklich gelöscht werden soll.
  final Future<bool> Function() confirm;
  final VoidCallback onDeleted;
  final Widget child;

  /// Text hinter der Zeile und Name der VoiceOver-Aktion, etwa „Entfernen“.
  final String label;

  Future<bool> _confirm() async {
    final confirmed = await confirm();
    if (confirmed) unawaited(GainerHaptics.delete());
    return confirmed;
  }

  Future<void> _deleteViaSemantics() async {
    if (await _confirm()) onDeleted();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final dismissible = Dismissible(
      key: dismissKey,
      direction: DismissDirection.endToStart,
      onUpdate: (details) =>
          GainerSwipeNotification(atRest: details.progress == 0)
              .dispatch(context),
      confirmDismiss: (_) => _confirm(),
      onDismissed: (_) => onDeleted(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: GainerSpacing.m),
        decoration: BoxDecoration(
          color: colors.destructiveFill,
          borderRadius: BorderRadius.circular(GainerRadii.panel),
        ),
        child: Text(
          label,
          style: GainerTypography.body.copyWith(
            color: colors.onDestructiveFill,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      child: child,
    );
    return Semantics(
      container: true,
      customSemanticsActions: {
        ...semanticsActions,
        CustomSemanticsAction(label: label): _deleteViaSemantics,
      },
      child: dismissible,
    );
  }
}

/// Rotes Minus für den Bearbeiten-Modus einer Liste.
class GainerDeleteMinusButton extends StatelessWidget {
  const GainerDeleteMinusButton({
    required this.semanticLabel,
    required this.onPressed,
    super.key,
  });

  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(GainerSizes.minHit),
        onPressed: onPressed,
        child: Icon(
          CupertinoIcons.minus_circle_fill,
          color: colors.destructive,
        ),
      ),
    );
  }
}
