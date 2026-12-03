import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';

/// Beschriftung der Kopfaktion und der Sichern-Wahl beim Verlassen.
const trainingSaveLabel = 'Sichern';

/// Kopfaktion „Sichern“ der Editoren im Trainingsbereich (Planeditor,
/// Übungseditor): Kopftaste wie „Beenden“ im Training. Aktiv oder beim
/// Sichern ist sie die Signaltaste des Screens; gesperrt steht sie ohne
/// Fläche in `disabledText` wie eine gesperrte Taste der iOS-Kopfleiste,
/// damit sie nicht wie eine tonale Taste wirkt.
class TrainingSaveAction extends StatelessWidget {
  const TrainingSaveAction({
    required this.onPressed,
    this.isLoading = false,
    this.buttonKey,
    super.key,
  });

  /// null sperrt die Taste.
  final VoidCallback? onPressed;
  final bool isLoading;

  /// Schlüssel der Taste selbst, etwa für Tests.
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final active = onPressed != null || isLoading;
    return GainerHeaderActionScope(
      child: GainerPillButton(
        key: buttonKey,
        label: trainingSaveLabel,
        isLoading: isLoading,
        variant: active ? GainerPillVariant.filled : GainerPillVariant.plain,
        onPressed: onPressed,
      ),
    );
  }
}
