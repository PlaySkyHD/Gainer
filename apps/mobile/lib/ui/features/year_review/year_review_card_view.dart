import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'year_review_graphics.dart';
import 'year_review_rows.dart';
import 'year_review_share_card.dart';
import 'year_review_texts.dart';
import 'year_review_view_model.dart';
import 'year_review_volume.dart';

/// Ab dieser Textgröße schrumpft die Grafik, und der Inhalt scrollt.
const _largeTextFrom = 1.3;

/// Neigung der Teilen-Karte auf der letzten Karte.
const _shareCardTilt = -0.055;

/// Was alle Karten eines geöffneten Rückblicks gemeinsam haben.
class YearCardScene {
  const YearCardScene({
    required this.year,
    required this.unit,
    required this.guess,
    required this.shareBoundary,
    required this.closingActions,
    required this.onReveal,
  });

  final int year;
  final WeightUnit unit;
  final YearGuess guess;

  /// Fläche, aus der das geteilte Bild entsteht.
  final GlobalKey shareBoundary;

  /// Tasten der letzten Karte.
  final Widget closingActions;

  /// „Auflösen“ auf der Schätzkarte; [still] heißt ohne Hochzählen.
  final void Function({required bool still}) onReveal;
}

/// Fläche der Karte (Issue-Tabelle „Karten“).
YearReviewSurface yearCardSurface(YearReviewCard card) => switch (card) {
  YearDaysCard() ||
  YearMusclesCard() ||
  YearClosingCard() => YearReviewSurface.night,
  YearVolumeCard() => YearReviewSurface.lime,
  YearTimeCard() => YearReviewSurface.blue,
  YearOrderCard() => YearReviewSurface.paper,
  YearWeightsCard() => YearReviewSurface.yellow,
  YearExerciseCard() => YearReviewSurface.orange,
  YearSpecialDaysCard() => YearReviewSurface.darkGreen,
  YearBodyweightCard() => YearReviewSurface.pink,
};

/// Eine Karte: Überschrift, Grafik, Zusatz und eigene Tasten. Mit [animate]
/// baut sich die Grafik auf, sonst steht sie sofort vollständig da.
class YearReviewCardView extends StatefulWidget {
  const YearReviewCardView({
    required this.card,
    required this.scene,
    required this.animate,
    super.key,
  });

  final YearReviewCard card;
  final YearCardScene scene;
  final bool animate;

  @override
  State<YearReviewCardView> createState() => _YearReviewCardViewState();
}

class _YearReviewCardViewState extends State<YearReviewCardView>
    with TickerProviderStateMixin {
  /// Erst wenn die Wischblende einen Teil der Karte zeigt, beginnt der
  /// Aufbau; zusammen 1,2 s.
  late final _build = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final _progress = CurvedAnimation(
    parent: _build,
    curve: const Interval(0.25, 1),
  );
  late final _count = AnimationController(
    vsync: this,
    duration: yearVolumeCountDuration,
    value: 1,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _build.value = 1;
      _count.value = 1;
    } else if (!_started) {
      widget.animate ? _build.forward() : _build.value = 1;
    }
    _started = true;
  }

  @override
  void dispose() {
    _progress.dispose();
    _build.dispose();
    _count.dispose();
    super.dispose();
  }

  YearCardTexts get _texts => yearCardTexts(
    widget.card,
    year: widget.scene.year,
    unit: widget.scene.unit,
    guess: widget.scene.guess,
  );

  void _reveal() {
    setState(() => widget.scene.guess.revealed = true);
    final still = MediaQuery.disableAnimationsOf(context);
    if (!still) _count.forward(from: 0);
    widget.scene.onReveal(still: still);
    final texts = _texts;
    gainerAnnounce(context, [?texts.values, ?texts.note].join(' '));
  }

  @override
  Widget build(BuildContext context) {
    final color = yearCardSurface(widget.card).foregroundOf(context);
    final texts = _texts;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final large =
            MediaQuery.textScalerOf(context).scale(17) / 17 >= _largeTextFrom;
        final graphicHeight = math.max(
          minYearGraphicHeight,
          height * _graphicShare(large: large),
        );
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Für VoiceOver ein Element; die Tasten stehen daneben.
                  Semantics(
                    container: true,
                    label: texts.spoken,
                    excludeSemantics: true,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: _hasActions ? 0 : height,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Headline(texts.headline, color: color),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: GainerSpacing.l,
                            ),
                            child: AnimatedBuilder(
                              animation: Listenable.merge([_progress, _count]),
                              builder: (context, _) =>
                                  _graphic(context, graphicHeight),
                            ),
                          ),
                          if (texts.note case final note?)
                            Text(
                              note,
                              style: GainerTypography.headline.copyWith(
                                color: color,
                                fontWeight: FontWeight.w500,
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                        ],
                      ),
                    ),
                  ),
                  ?_actions(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  double _graphicShare({required bool large}) {
    if (large) return 0.3;
    return widget.card is YearClosingCard ? 0.6 : 0.5;
  }

  bool get _hasActions => switch (widget.card) {
    YearVolumeCard() => !widget.scene.guess.revealed,
    YearClosingCard() => true,
    _ => false,
  };

  Widget? _actions() {
    if (!_hasActions) return null;
    final guess = widget.scene.guess;
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.l),
      child: switch (widget.card) {
        final YearVolumeCard card => YearVolumeControls(
          card: card,
          guess: guess,
          onChanged: (tenths) => setState(() => guess.tenths = tenths),
          onReveal: _reveal,
        ),
        _ => widget.scene.closingActions,
      },
    );
  }

  Widget _graphic(BuildContext context, double height) {
    final surface = yearCardSurface(widget.card);
    final color = surface.foregroundOf(context);
    final progress = _progress.value;
    return switch (widget.card) {
      YearDaysCard(:final rays) => _painted(
        height,
        YearRaysPainter(rays: rays, progress: progress),
      ),
      final YearVolumeCard card => YearVolumeGraphic(
        card: card,
        guess: widget.scene.guess,
        height: height,
        count: _count.value,
      ),
      YearTimeCard(:final hours) => _painted(
        height,
        YearClocksPainter(hours: hours, color: color, progress: progress),
      ),
      final YearOrderCard card => _painted(
        height,
        YearOrderPainter(card: card, color: color, progress: progress),
      ),
      final YearMusclesCard card => YearMusclesGraphic(
        card: card,
        mapHeight: math.max(minYearGraphicHeight, height * 0.78),
        progress: progress,
      ),
      final YearWeightsCard card => YearWeightsGraphic(
        card: card,
        unit: widget.scene.unit,
        color: color,
        progress: progress,
      ),
      final YearExerciseCard card => YearExerciseGraphic(
        card: card,
        height: math.max(minYearGraphicHeight, height * 0.9),
        color: color,
        progress: progress,
      ),
      final YearSpecialDaysCard card => YearSpecialDaysGraphic(
        card: card,
        surface: surface,
        progress: progress,
      ),
      final YearBodyweightCard card => YearBodyweightGraphic(
        card: card,
        height: math.max(minYearGraphicHeight, height * 0.8),
        color: color,
        progress: progress,
      ),
      final YearClosingCard card => _shareCard(card, height),
    };
  }

  static Widget _painted(double height, CustomPainter painter) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: painter),
  );

  /// Die Fläche des Bildes liegt innerhalb der Drehung, damit es ungedreht
  /// und mit rechteckigem Rand entsteht.
  Widget _shareCard(YearClosingCard card, double height) => SizedBox(
    height: height,
    child: Center(
      child: Transform.rotate(
        angle: _shareCardTilt,
        child: FittedBox(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: RepaintBoundary(
              key: widget.scene.shareBoundary,
              child: YearShareCard(year: widget.scene.year, card: card),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Überschrift in 38 pt. Bei großer Schrift wächst sie wie ein Seitentitel
/// gedämpft; ein Wort, das breiter als die Zeile ist, macht sie kleiner.
class _Headline extends StatelessWidget {
  const _Headline(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = GainerTypography.display.copyWith(
      color: color,
      fontSize: 38,
      height: 1.08,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final scale = MediaQuery.textScalerOf(context).scale(38) / 38;
    final damped = scale <= 1 ? scale : 1 + (scale - 1) / 3;
    return LayoutBuilder(
      builder: (context, constraints) {
        final widest = _widestWord(context, style, damped);
        final fit = math.min(1.0, constraints.maxWidth / widest * 0.98);
        return Text(
          text,
          textScaler: TextScaler.linear(damped * fit),
          style: style,
        );
      },
    );
  }

  double _widestWord(BuildContext context, TextStyle style, double scale) {
    final bold = MediaQuery.boldTextOf(context);
    var widest = 1.0;
    for (final word in text.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(
          text: word,
          style: bold ? style.copyWith(fontWeight: FontWeight.bold) : style,
        ),
        textDirection: Directionality.of(context),
        textScaler: TextScaler.linear(scale),
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }
}
