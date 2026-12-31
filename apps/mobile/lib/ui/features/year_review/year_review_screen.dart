import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/training/set_outliers.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'year_review_check_page.dart';
import 'year_review_controls.dart';
import 'year_review_deck.dart';
import 'year_review_double_tap.dart';
import 'year_review_effects.dart';
import 'year_review_feature.dart';
import 'year_review_view_model.dart';

const yearReviewLoadError = 'Dein Rückblick konnte nicht geladen werden.';
const yearReviewTooLittle = 'Für deinen Rückblick fehlen noch Trainings.';

/// Geöffneter Jahresrückblick: zuerst die Prüfseite, wenn Sätze offen sind,
/// danach die Karten.
class YearReviewScreen extends StatefulWidget {
  const YearReviewScreen({
    required this.feature,
    required this.year,
    super.key,
  });

  final YearReviewFeature feature;
  final int year;

  @override
  State<YearReviewScreen> createState() => _YearReviewScreenState();
}

class _YearReviewScreenState extends State<YearReviewScreen> {
  late final YearReviewViewModel _model = YearReviewViewModel(
    source: widget.feature.source,
    year: widget.year,
  );

  /// Ob die Prüfseite steht; entscheidet sich mit den ersten Daten und endet
  /// erst mit „Weiter zum Rückblick“.
  bool? _checking;
  YearGuess? _guess;
  final _doubleTap = YearReviewDoubleTap();
  late final YearReviewEffects _effects;

  /// Satz, dessen Bestätigung gerade gespeichert wird.
  String? _confirming;

  /// Fehlgeschlagene Bestätigungen je Satz-ID.
  final _confirmFailures = <String, int>{};

  @override
  void initState() {
    super.initState();
    _effects = YearReviewEffects(
      source: widget.feature.source,
      sounds: widget.feature.sounds,
    );
    unawaited(_model.load());
  }

  @override
  void dispose() {
    _doubleTap.dispose();
    _effects.dispose();
    _model.dispose();
    super.dispose();
  }

  void _close() {
    // Die Seite lebt noch, bis sie ausgeblendet ist.
    _effects.silence();
    Navigator.of(context).pop();
  }

  Future<void> _correct(SetOutlier outlier) async {
    await widget.feature.openWorkout(context, outlier.workoutId);
    if (!mounted) return;
    setState(_confirmFailures.clear);
    await _model.load();
  }

  Future<void> _confirm(SetOutlier outlier) async {
    if (_confirming == outlier.set.setId) return;
    _confirming = outlier.set.setId;
    final feedback = _feedbackContext;
    final saved = await _model.confirm(outlier);
    _confirming = null;
    if (mounted) {
      final setId = outlier.set.setId;
      setState(
        () => saved
            ? _confirmFailures.remove(setId)
            : _confirmFailures.update(setId, (n) => n + 1, ifAbsent: () => 1),
      );
    }
    if (!feedback.mounted) return;
    if (saved) {
      _showUndoable(feedback, 'Satz bestätigt', outlier);
    } else if (!_showsCheckPage) {
      // Die Prüfseite zeigt den Fehler sonst selbst.
      unawaited(
        showGainerConfirmation(
          feedback,
          'Satz nicht gespeichert',
          kind: GainerConfirmationKind.error,
        ),
      );
    }
  }

  /// Schon beim Schließen ist die Prüfseite nicht mehr die aktuelle Seite.
  bool get _showsCheckPage =>
      mounted &&
      _checking == true &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  /// Rückmeldungen und „Rückgängig“ überdauern das Schließen des Rückblicks.
  BuildContext get _feedbackContext =>
      Navigator.of(context, rootNavigator: true).context;

  /// Rückmeldung mit „Rückgängig“ für die Bestätigung von [outlier].
  void _showUndoable(
    BuildContext feedback,
    String message,
    SetOutlier outlier, {
    GainerConfirmationKind kind = GainerConfirmationKind.success,
  }) => unawaited(
    showGainerConfirmation(
      feedback,
      message,
      kind: kind,
      withHaptic: kind == GainerConfirmationKind.error,
      action: GainerConfirmationAction(
        label: 'Rückgängig',
        onPressed: () => _revoke(feedback, outlier),
      ),
    ),
  );

  Future<bool> _revoke(BuildContext feedback, SetOutlier outlier) async {
    final saved = await _model.revoke(outlier);
    if (!saved && feedback.mounted) {
      _showUndoable(
        feedback,
        'Satz bleibt bestätigt',
        outlier,
        kind: GainerConfirmationKind.error,
      );
    }
    return saved;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) {
      final review = _model.review;
      if (_model.hasError) {
        return _MessagePage(
          message: yearReviewLoadError,
          onRetry: _model.load,
          onClose: _close,
        );
      }
      if (review == null) {
        return _MessagePage(message: null, onClose: _close);
      }
      if (!review.hasEnoughData) {
        return _MessagePage(message: yearReviewTooLittle, onClose: _close);
      }
      final checking = _checking ??= _model.openSets.isNotEmpty;
      return checking ? _checkPage() : _deck(review);
    },
  );

  Widget _checkPage() => YearReviewCheckPage(
    openSets: _model.openSets,
    unit: _model.weightUnit,
    today: widget.feature.clock(),
    failures: _confirmFailures,
    actions: (
      correct: _correct,
      confirm: _confirm,
      proceed: () => setState(() => _checking = false),
      close: _close,
    ),
  );

  Widget _deck(YearReview review) => YearReviewDeck(
    review: review,
    unit: _model.weightUnit,
    guess: _guessFor(review),
    doubleTap: _doubleTap,
    effects: _effects,
    actions: (
      close: _close,
      share: (png) => widget.feature.share.shareImage(png, year: widget.year),
    ),
  );

  /// Die Schätzung bleibt bis zum Schließen; ändert „Rückgängig“ den Regler,
  /// rückt sie in dessen Grenzen.
  YearGuess _guessFor(YearReview review) {
    final card = review.cards.whereType<YearVolumeCard>().firstOrNull;
    if (card == null) return _guess ?? YearGuess(0);
    final guess = _guess ??= YearGuess(card.startTenths);
    guess.tenths = guess.tenths.clamp(card.minTenths, card.maxTenths);
    return guess;
  }
}

/// Laden ([message] null), Fehler und zu wenig Daten auf der Nachtfläche.
class _MessagePage extends StatelessWidget {
  const _MessagePage({
    required this.message,
    required this.onClose,
    this.onRetry,
  });

  final String? message;
  final VoidCallback onClose;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    const surface = YearReviewSurface.night;
    final color = surface.foregroundOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: surface.background,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, GainerSpacing.xs, 6, 0),
                  child: YearReviewCloseButton(
                    key: const ValueKey('year-review-close'),
                    surface: surface,
                    semanticLabel: 'Schließen',
                    onPressed: onClose,
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(GainerSpacing.l),
                    child: _content(surface, color),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(YearReviewSurface surface, Color color) {
    final text = message;
    if (text == null) {
      return Semantics(
        label: 'Rückblick lädt',
        child: CupertinoActivityIndicator(color: color, radius: 14),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: GainerTypography.titleLarge.copyWith(color: color),
        ),
        if (onRetry case final retry?) ...[
          const SizedBox(height: GainerSpacing.l),
          YearReviewButton(
            key: const ValueKey('year-review-retry'),
            label: 'Erneut versuchen',
            surface: surface,
            onPressed: retry,
          ),
        ],
      ],
    );
  }
}
