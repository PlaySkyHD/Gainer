import 'package:flutter/cupertino.dart';

import '../../../core/components/components.dart';

/// Meldung, wenn nur das Löschen in Apple Health scheitert.
const waistStaysInHealth = 'In Gainer gelöscht, in Apple Health nicht';

/// Bestätigte Auswahl: ob die Taille auch in Apple Health verschwindet und ob
/// die App sich das merkt.
typedef WaistDeleteChoice = ({bool inHealth, bool remember});

/// Fragt, ob Gainers Taille auch in Apple Health gelöscht werden soll; null
/// bei „Abbrechen“.
Future<WaistDeleteChoice?> showWaistDeleteDialog(
  BuildContext context, {
  required String title,
  required String message,
}) => showCupertinoDialog<WaistDeleteChoice>(
  context: context,
  builder: (_) => _WaistDeleteDialog(title: title, message: message),
);

class _WaistDeleteDialog extends StatefulWidget {
  const _WaistDeleteDialog({required this.title, required this.message});

  final String title;
  final String message;

  @override
  State<_WaistDeleteDialog> createState() => _WaistDeleteDialogState();
}

class _WaistDeleteDialogState extends State<_WaistDeleteDialog> {
  bool _remember = false;

  @override
  Widget build(BuildContext context) => GainerStackedDialog<WaistDeleteChoice?>(
    title: widget.title,
    message: widget.message,
    content: GainerListRow(
      key: const ValueKey('waist-delete-remember'),
      title: 'Auswahl merken und nicht mehr fragen',
      trailing: GainerSwitch(
        value: _remember,
        onChanged: (value) => setState(() => _remember = value),
      ),
    ),
    actions: [
      GainerDialogAction(
        label: 'Auch in Apple Health löschen',
        value: (inHealth: true, remember: _remember),
        destructive: true,
      ),
      GainerDialogAction(
        label: 'Nur in Gainer löschen',
        value: (inHealth: false, remember: _remember),
        destructive: true,
      ),
      const GainerDialogAction(label: 'Abbrechen', value: null, isCancel: true),
    ],
  );
}
