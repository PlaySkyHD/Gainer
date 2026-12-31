import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'year_review_card_view.dart';
import 'year_review_controls.dart';
import 'year_review_double_tap.dart';
import 'year_review_effects.dart';
import 'year_review_share_card.dart';
import 'year_review_view_model.dart';

const yearReviewShareError = 'Das Bild konnte nicht erstellt werden.';

/// Wischblende zwischen zwei Karten: lange Fläche, deshalb weich an beiden
/// Enden.
const _wipeDuration = Duration(milliseconds: 520);
const _wipeCurve = Cubic(0.77, 0, 0.175, 1);

/// Linker Teil der Breite, der zurück statt weiter führt.
const _backShare = 0.32;

/// Kartenfolge im Vollbild. Tippen rechts führt weiter, links zurück; nichts
/// schaltet von selbst weiter. Ein Tipp während der Wischblende beendet sie
/// sofort und startet die nächste.
class YearReviewDeck extends StatefulWidget {
  const YearReviewDeck({
    required this.review,
    required this.unit,
    required this.guess,
    required this.doubleTap,
    required this.effects,
    required this.actions,
    super.key,
  });

  final YearReview review;
  final WeightUnit unit;
  final YearGuess guess;
  final YearReviewDoubleTap doubleTap;
  final YearReviewEffects effects;

  /// `share` teilt das fertige PNG; endet, wenn das Teilen-Menü geschlossen
  /// ist.
  final ({VoidCallback close, Future<void> Function(Uint8List png) share})
  actions;

  @override
  State<YearReviewDeck> createState() => _YearReviewDeckState();
}

class _YearReviewDeckState extends State<YearReviewDeck>
    with SingleTickerProviderStateMixin {
  late final _wipe = AnimationController(vsync: this, duration: _wipeDuration)
    ..addStatusListener((status) {
      if (status.isCompleted) setState(() => _previous = null);
    });
  final _shareBoundary = GlobalKey(debugLabel: 'year-review-share');

  int _index = 0;

  /// Karte unter der laufenden Wischblende, sonst null.
  int? _previous;
  bool _forward = true;

  /// Ob die zuletzt gezeigte Karte ihre Grafik aufbaut.
  bool _animate = true;
  bool _sharing = false;

  /// Fehlgeschlagene Versuche zu teilen; 0 ohne sichtbaren Fehler.
  int _shareFailures = 0;

  List<YearReviewCard> get _cards => widget.review.cards;
  bool get _isFirst => _index == 0;
  bool get _isLast => _index == _cards.length - 1;

  @override
  void didUpdateWidget(YearReviewDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    // „Rückgängig“ nach der Prüfseite kann Karten entfernen.
    if (oldWidget.review == widget.review) return;
    _wipe.stop();
    _previous = null;
    if (_index >= _cards.length) _index = _cards.length - 1;
  }

  @override
  void dispose() {
    _wipe.dispose();
    super.dispose();
  }

  void _next() {
    if (!_isLast) _goTo(_index + 1, forward: true, animate: true);
  }

  void _back() {
    if (!_isFirst) _goTo(_index - 1, forward: false, animate: false);
  }

  void _replay() => _goTo(0, forward: false, animate: true);

  void _goTo(int index, {required bool forward, required bool animate}) {
    if (index == _index) return;
    final still = MediaQuery.disableAnimationsOf(context);
    _wipe.stop();
    setState(() {
      _previous = still ? null : _index;
      _index = index;
      _forward = forward;
      _animate = animate;
      _shareFailures = 0;
    });
    if (!still) _wipe.forward(from: 0);
    widget.effects.showCard(_cards[index], highlight: forward, still: still);
    unawaited(
      gainerAnnounce(context, 'Karte ${index + 1} von ${_cards.length}'),
    );
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.doubleTap.takeCardTap()) return;
    final width = context.size?.width ?? 0;
    details.localPosition.dx < width * _backShare ? _back() : _next();
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _shareFailures = 0;
    });
    var failed = false;
    try {
      await widget.actions.share(await _renderImage());
    } on Object {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _sharing = false;
      if (failed) _shareFailures = 1;
    });
  }

  Future<Uint8List> _renderImage() async {
    final boundary =
        _shareBoundary.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: yearSharePixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = yearCardSurface(_cards[_index]);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: surface.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: _onTapUp,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_previous case final previous?)
              _layer(previous, isCurrent: false),
            _layer(_index, isCurrent: true),
          ],
        ),
      ),
    );
  }

  /// Eine Karte mit ihrem Kopf. Der Schlüssel hält ihren Zustand, wenn sie
  /// während der Wischblende die Ebene wechselt.
  Widget _layer(int index, {required bool isCurrent}) {
    final wiping = isCurrent && _previous != null;
    return ClipRect(
      key: ValueKey(index),
      // Der Zuschnitt gilt auch für Berührungen, deshalb nur im Wechsel.
      clipper: wiping ? _WipeClipper(_wipe, forward: _forward) : null,
      child: IgnorePointer(
        ignoring: !isCurrent,
        child: ExcludeSemantics(excluding: !isCurrent, child: _page(index)),
      ),
    );
  }

  Widget _page(int index) {
    final card = _cards[index];
    final surface = yearCardSurface(card);
    return ColoredBox(
      color: surface.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              index: index,
              count: _cards.length,
              surface: surface,
              effects: widget.effects,
              onClose: widget.actions.close,
            ),
            Expanded(
              child: YearReviewCardView(
                card: card,
                animate: _animate,
                scene: YearCardScene(
                  year: widget.review.year,
                  unit: widget.unit,
                  guess: widget.guess,
                  shareBoundary: _shareBoundary,
                  closingActions: _closingActions(surface),
                  onReveal: widget.effects.revealVolume,
                ),
              ),
            ),
            _StepKeys(
              onBack: _isFirst ? null : _back,
              onNext: _isLast ? null : _next,
            ),
          ],
        ),
      ),
    );
  }

  Widget _closingActions(YearReviewSurface surface) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_shareFailures > 0) ...[
        // Die Fehlerfarbe der dunklen Palette passt zur Nachtfläche.
        GainerDesign.window(
          context: context,
          child: const GainerErrorText(yearReviewShareError),
        ),
        const SizedBox(height: GainerSpacing.s),
      ],
      YearReviewButton(
        key: const ValueKey('year-review-share'),
        label: 'Bild teilen',
        surface: surface,
        onPressed: _sharing ? null : _share,
      ),
      const SizedBox(height: GainerSpacing.s),
      YearReviewButton(
        key: const ValueKey('year-review-replay'),
        label: 'Noch mal ansehen',
        surface: surface,
        filled: false,
        onPressed: _replay,
      ),
    ],
  );
}

/// Schneidet die neue Karte auf den schon aufgedeckten Teil: vorwärts von
/// rechts, rückwärts von links.
class _WipeClipper extends CustomClipper<Rect> {
  const _WipeClipper(this.wipe, {required this.forward}) : super(reclip: wipe);

  final Animation<double> wipe;
  final bool forward;

  @override
  Rect getClip(Size size) {
    final shown = size.width * _wipeCurve.transform(wipe.value);
    return forward
        ? Rect.fromLTRB(size.width - shown, 0, size.width, size.height)
        : Rect.fromLTRB(0, 0, shown, size.height);
  }

  @override
  bool shouldReclip(_WipeClipper old) =>
      old.wipe != wipe || old.forward != forward;
}

/// Fortschrittsbalken, Ton-Knopf und ×.
class _Header extends StatelessWidget {
  const _Header({
    required this.index,
    required this.count,
    required this.surface,
    required this.effects,
    required this.onClose,
  });

  final int index;
  final int count;
  final YearReviewSurface surface;
  final YearReviewEffects effects;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final color = surface.foregroundOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, GainerSpacing.xs, 6, 0),
      child: Row(
        children: [
          Expanded(
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var step = 0; step < count; step++)
                    Expanded(
                      child: Container(
                        height: 4,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: step <= index
                              ? color
                              : color.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: effects,
            builder: (context, isOn, _) => YearReviewSoundButton(
              key: const ValueKey('year-review-sound'),
              surface: surface,
              isOn: isOn,
              onPressed: effects.toggleSound,
            ),
          ),
          YearReviewCloseButton(
            key: const ValueKey('year-review-close'),
            surface: surface,
            semanticLabel: 'Schließen',
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// „Zurück“ und „Weiter“ für VoiceOver und Schaltersteuerung. Sichtbar sind
/// sie nicht: Dort tippt man auf die Karte selbst.
class _StepKeys extends StatelessWidget {
  const _StepKeys({required this.onBack, required this.onNext});

  final VoidCallback? onBack;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Row(
    children: [_key('Zurück', onBack), const Spacer(), _key('Weiter', onNext)],
  );

  static Widget _key(String label, VoidCallback? onTap) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    label: label,
    onTap: onTap,
    child: const SizedBox(
      width: 2 * GainerSizes.minHit,
      height: GainerSizes.minHit,
    ),
  );
}
