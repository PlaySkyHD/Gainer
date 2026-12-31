import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';

/// × auf einer Farbfläche des Rückblicks, mit Auswahlhaptik.
class YearReviewCloseButton extends StatelessWidget {
  const YearReviewCloseButton({
    required this.surface,
    required this.semanticLabel,
    required this.onPressed,
    super.key,
  });

  final YearReviewSurface surface;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => GainerPressable(
    effect: GainerPressEffect.dim,
    semanticLabel: semanticLabel,
    onTap: () {
      GainerHaptics.selection();
      onPressed();
    },
    child: SizedBox.square(
      dimension: GainerSizes.minHit,
      child: Icon(
        CupertinoIcons.xmark,
        size: 22,
        color: surface.foregroundOf(context),
      ),
    ),
  );
}

/// Ton an oder aus, für VoiceOver ein Umschalter.
class YearReviewSoundButton extends StatelessWidget {
  const YearReviewSoundButton({
    required this.surface,
    required this.isOn,
    required this.onPressed,
    super.key,
  });

  final YearReviewSurface surface;
  final bool isOn;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    toggled: isOn,
    label: 'Ton',
    onTap: onPressed,
    excludeSemantics: true,
    child: GainerPressable(
      effect: GainerPressEffect.dim,
      onTap: onPressed,
      child: SizedBox.square(
        dimension: GainerSizes.minHit,
        child: Icon(
          isOn ? CupertinoIcons.speaker_2 : CupertinoIcons.speaker_slash,
          size: 22,
          color: surface.foregroundOf(context),
        ),
      ),
    ),
  );
}

/// Taste auf einer Farbfläche des Rückblicks: gefüllt in der Akzentfarbe der
/// Fläche oder nur umrandet.
class YearReviewButton extends StatelessWidget {
  const YearReviewButton({
    required this.label,
    required this.surface,
    required this.onPressed,
    this.filled = true,
    super.key,
  });

  final String label;
  final YearReviewSurface surface;

  /// null sperrt die Taste, ohne ihr Aussehen zu ändern. Sie nimmt Tipps
  /// weiter an, damit sie nicht die Karte darunter blättern.
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final foreground = surface.foregroundOf(context);
    final fill = filled ? surface.accentOf(context) : surface.background;
    final filledText = surface.isDark
        ? YearReviewSurface.lime.foregroundOf(context)
        : surface.background;
    final button = GainerPressable(
      effect: GainerPressEffect.press,
      semanticLabel: label,
      onTap: onPressed,
      fill: fill,
      borderRadius: BorderRadius.circular(GainerRadii.key),
      border: filled ? null : Border.all(color: foreground, width: 1.5),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: GainerSizes.key),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: GainerSpacing.xs,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GainerTypography.button.copyWith(
            color: filled ? filledText : foreground,
          ),
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () {},
      child: button,
    );
  }
}
