import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_error_text.dart';
import 'gainer_pill_button.dart';

/// Ladefehler mit „Erneut laden“: Meldung darüber, darunter eine tonale
/// Pille über die volle Breite. Während [isLoading] zeigt sie einen Spinner
/// und ist deaktiviert. Die Meldung gibt keine Haptik, weil Ladefehler ohne
/// eigene Aktion entstehen. Die umgebende Fläche (Karte, Vollbild) wählt der
/// Aufrufer.
class GainerLoadError extends StatelessWidget {
  const GainerLoadError({
    required this.message,
    required this.onRetry,
    this.isLoading = false,
    this.retryKey,
    super.key,
  });

  final String message;
  final VoidCallback? onRetry;
  final bool isLoading;

  /// Schlüssel der Pille, damit Tests sie gezielt finden.
  final Key? retryKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerErrorText(message, haptic: false),
        const SizedBox(height: GainerSpacing.s),
        GainerPillButton(
          key: retryKey,
          label: 'Erneut laden',
          variant: GainerPillVariant.tonal,
          expand: true,
          isLoading: isLoading,
          onPressed: onRetry,
        ),
      ],
    );
  }
}
