import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pill_button.dart';

/// Aktion im Bestätigungsdialog. Keine Aktion ist als Standard markiert.
final class GainerDialogAction<T> {
  const GainerDialogAction({
    required this.label,
    required this.value,
    this.destructive = false,
  });

  final String label;
  final T value;
  final bool destructive;
}

/// Zeigt den Dialog; liefert die gewählte Aktion oder null bei Abbruch über den Hintergrund.
Future<T?> showGainerStackedDialog<T>({
  required BuildContext context,
  required String title,
  required String message,
  required List<GainerDialogAction<T>> actions,
}) {
  return showCupertinoDialog<T>(
    context: context,
    builder: (_) => GainerStackedDialog<T>(
      title: title,
      message: message,
      actions: actions,
    ),
  );
}

/// Zentrierter, gerundeter Dialog mit gestapelten, vollbreiten Aktionen.
class GainerStackedDialog<T> extends StatelessWidget {
  const GainerStackedDialog({
    required this.title,
    required this.message,
    required this.actions,
    this.content,
    super.key,
  });

  final String title;
  final String message;
  final List<GainerDialogAction<T>> actions;

  /// Optional zwischen Text und Aktionen, etwa ein Eingabefeld.
  final Widget? content;

  @override
  Widget build(BuildContext context) {
    // Der Dialog liegt eine Ebene über der Seite und bleibt in den sicheren
    // Rändern. Bei großer Schrift scrollt nur der Text; die Aktionen bleiben
    // stehen und erreichbar.
    return GainerDesign.elevated(
      context: context,
      child: Builder(
        builder: (context) {
          final colors = GainerDesign.colorsOf(context);
          return SafeArea(
            minimum: const EdgeInsets.all(GainerSpacing.m),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    GainerSpacing.m,
                    GainerSpacing.l,
                    GainerSpacing.m,
                    GainerSpacing.m,
                  ),
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: BorderRadius.circular(GainerRadii.sheet - 8),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style: GainerTypography.cardTitle.copyWith(
                                  color: colors.primaryText,
                                ),
                              ),
                              const SizedBox(height: GainerSpacing.xs),
                              Text(
                                message,
                                textAlign: TextAlign.center,
                                style: GainerTypography.body.copyWith(
                                  color: colors.secondaryText,
                                ),
                              ),
                              if (content case final content?) ...[
                                const SizedBox(height: GainerSpacing.m),
                                content,
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: GainerSpacing.l),
                      for (final (index, action) in actions.indexed) ...[
                        if (index > 0) const SizedBox(height: GainerSpacing.xs),
                        GainerPillButton(
                          label: action.label,
                          expand: true,
                          variant: action.destructive
                              ? GainerPillVariant.destructive
                              : GainerPillVariant.tonal,
                          onPressed: () =>
                              Navigator.of(context).pop<T>(action.value),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
