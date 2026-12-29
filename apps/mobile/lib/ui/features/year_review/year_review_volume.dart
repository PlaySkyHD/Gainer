import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'year_review_controls.dart';
import 'year_review_graphics.dart';
import 'year_review_objects.dart';
import 'year_review_texts.dart';
import 'year_review_view_model.dart';

/// So lange zählt die aufgelöste Zahl hoch.
const yearVolumeCountDuration = Duration(milliseconds: 900);

/// Große Tonnenzahl der Schätzkarte; nach dem Auflösen mit der Zeichnung des
/// Vergleichs. [count] läuft beim Auflösen von 0 bis 1.
class YearVolumeGraphic extends StatelessWidget {
  const YearVolumeGraphic({
    required this.card,
    required this.guess,
    required this.height,
    required this.count,
    super.key,
  });

  final YearVolumeCard card;
  final YearGuess guess;
  final double height;
  final double count;

  @override
  Widget build(BuildContext context) {
    const surface = YearReviewSurface.lime;
    final color = surface.foregroundOf(context);
    final eased = Curves.easeOutCubic.transform(count);
    // Auch die Zeichnung allein unterschreitet die Mindesthöhe nicht.
    final drawing = math.max(minYearGraphicHeight, height * 0.6);
    return ConstrainedBox(
      // Vor dem Auflösen steht die Zahl allein in der Mitte.
      constraints: BoxConstraints(minHeight: height * 0.7),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${formatTonnes(_shownTenths(eased))} t',
              maxLines: 1,
              style: GainerTypography.display.copyWith(
                color: color,
                fontSize: 84,
                height: 1.1,
                fontWeight: FontWeight.w700,
                letterSpacing: -3,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (guess.revealed) ...[
            const SizedBox(height: GainerSpacing.m),
            Opacity(
              opacity: eased,
              child: SizedBox(
                height: drawing,
                width: double.infinity,
                child: CustomPaint(
                  painter: YearObjectPainter(
                    object: card.object,
                    ink: color,
                    paper: surface.background,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Hochgezählter Wert in den Stufen der Anzeige: ab 100 t ganze Tonnen.
  int _shownTenths(double eased) {
    if (!guess.revealed) return guess.tenths;
    if (eased >= 1) return card.shownTenths;
    final tenths = card.shownTenths * eased;
    return card.shownTenths < 1000
        ? tenths.round()
        : (tenths / 10).round() * 10;
  }
}

/// Regler und „Auflösen“ unter der Schätzfrage.
class YearVolumeControls extends StatelessWidget {
  const YearVolumeControls({
    required this.card,
    required this.guess,
    required this.onChanged,
    required this.onReveal,
    super.key,
  });

  final YearVolumeCard card;
  final YearGuess guess;

  /// Neuer Wert in Zehnteltonnen.
  final ValueChanged<int> onChanged;
  final VoidCallback onReveal;

  /// Schritte je Wischen mit VoiceOver, sonst wären es 158. Einzelne
  /// Schritte gibt es als eigene Aktionen.
  static const _stepsPerAction = 8;

  int _moved(int steps) => (guess.tenths + steps * card.stepTenths).clamp(
    card.minTenths,
    card.maxTenths,
  );

  String _spoken(int tenths) => '${formatTonnes(tenths)} Tonnen';

  @override
  Widget build(BuildContext context) {
    final color = YearReviewSurface.lime.foregroundOf(context);
    final more = _moved(_stepsPerAction);
    final less = _moved(-_stepsPerAction);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          slider: true,
          label: 'Schätzung',
          value: _spoken(guess.tenths),
          increasedValue: _spoken(more),
          decreasedValue: _spoken(less),
          onIncrease: () => onChanged(more),
          onDecrease: () => onChanged(less),
          customSemanticsActions: {
            const CustomSemanticsAction(label: 'Einen Schritt mehr'): () =>
                onChanged(_moved(1)),
            const CustomSemanticsAction(label: 'Einen Schritt weniger'): () =>
                onChanged(_moved(-1)),
          },
          excludeSemantics: true,
          // Ein Tipp auf den Regler darf nicht weiterblättern.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: CupertinoSlider(
              key: const ValueKey('year-review-slider'),
              value: guess.tenths.toDouble(),
              min: card.minTenths.toDouble(),
              max: card.maxTenths.toDouble(),
              divisions: (card.maxTenths - card.minTenths) ~/ card.stepTenths,
              activeColor: color,
              onChanged: (value) => onChanged(value.round()),
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        YearReviewButton(
          key: const ValueKey('year-review-reveal'),
          label: 'Auflösen',
          surface: YearReviewSurface.lime,
          onPressed: () {
            GainerHaptics.selection();
            onReveal();
          },
        ),
      ],
    );
  }
}
