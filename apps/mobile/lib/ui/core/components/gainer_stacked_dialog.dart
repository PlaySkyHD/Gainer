import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pill_button.dart';

/// Aktion im Bestätigungsdialog. Wie bei iOS-Alerts trägt höchstens eine
/// Aktion den Standard ([isDefault], gefüllt), destruktive sind rot, und
/// [isCancel] steht als ruhiger Text am Ende. Ohne Rolle ist sie tonal.
final class GainerDialogAction<T> {
  const GainerDialogAction({
    required this.label,
    required this.value,
    this.destructive = false,
    this.isDefault = false,
    this.isCancel = false,
  }) : assert(
         !(isDefault && (destructive || isCancel)),
         'Die Standardaktion ist weder destruktiv noch Abbrechen.',
       );

  final String label;
  final T value;
  final bool destructive;
  final bool isDefault;
  final bool isCancel;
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

/// Rundung des Dialogs (Spec 6.2).
const double _dialogRadius = 14;

/// Zentrierter Dialog (Radius 14) mit gestapelten, vollbreiten Tasten: die
/// Standardaktion als gefüllte Taste (das eine Signal des Dialogs),
/// destruktive als `destructive`, „Abbrechen“ als `plain`.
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
                    borderRadius: BorderRadius.circular(_dialogRadius),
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
                                style: GainerTypography.headline.copyWith(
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
                          variant: switch (action) {
                            GainerDialogAction(isDefault: true) =>
                              GainerPillVariant.filled,
                            GainerDialogAction(destructive: true) =>
                              GainerPillVariant.destructive,
                            GainerDialogAction(isCancel: true) =>
                              GainerPillVariant.plain,
                            _ => GainerPillVariant.tonal,
                          },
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
