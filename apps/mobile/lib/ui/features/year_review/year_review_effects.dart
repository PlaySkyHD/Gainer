import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/insights/year_review_source.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/insights/year_review.dart';
import '../../core/components/components.dart';
import 'year_review_volume.dart';

/// So lange nach dem Wechsel folgt der Höhepunkt einer Karte; der Plopp ist
/// dann verklungen und die Karte größtenteils aufgedeckt.
const yearHighlightDelay = Duration(milliseconds: 350);

/// Ton und Haptik des geöffneten Rückblicks. Karten melden nur den Moment;
/// der nächste Wechsel und das Schließen beenden Laufendes und Geplantes. Der
/// Wert ist, ob der Ton an ist.
class YearReviewEffects extends ValueNotifier<bool> {
  YearReviewEffects({required this.source, required this.sounds})
    : super(true) {
    unawaited(_load());
  }

  final YearReviewSource source;
  final YearReviewSoundPlatform sounds;

  /// Bis die Wahl gelesen ist, bleibt es still.
  bool _isReady = false;
  bool _disposed = false;
  Timer? _next;

  Future<void> _load() async {
    var on = true;
    try {
      on = await source.isSoundOn();
    } on Object {
      // Ohne lesbare Wahl gilt der Standard.
    }
    if (_disposed || _isReady) return;
    _isReady = true;
    value = on;
  }

  void toggleSound() {
    _isReady = true;
    value = !value;
    unawaited(GainerHaptics.selection());
    if (!value) _ignoreErrors(sounds.stop());
    _ignoreErrors(source.setSoundOn(value));
  }

  /// Wechsel zu [card]. [highlight] heißt vorwärts erreicht, [still] ohne
  /// Bewegung.
  void showCard(
    YearReviewCard card, {
    required bool highlight,
    required bool still,
  }) {
    silence();
    unawaited(GainerHaptics.cardStep());
    if (!still) _play(YearReviewSound.step);
    if (!highlight) return;
    final (sound, haptic) = switch (card) {
      YearExerciseCard() => (
        YearReviewSound.chord,
        GainerHaptics.cardHighlight,
      ),
      YearClosingCard() => (YearReviewSound.finale, GainerHaptics.success),
      _ => (null, null),
    };
    if (sound == null || haptic == null) return;
    _after(still ? Duration.zero : yearHighlightDelay, () {
      _play(sound);
      unawaited(haptic());
    });
  }

  /// „Auflösen“ auf der Schätzkarte: Ticken und Aufprall liegen in einem Ton,
  /// passend zur hochzählenden Zahl.
  void revealVolume({required bool still}) {
    silence();
    _play(still ? YearReviewSound.impact : YearReviewSound.count);
    _after(
      still ? Duration.zero : yearVolumeCountDuration,
      () => unawaited(GainerHaptics.cardImpact()),
    );
  }

  /// Beendet einen laufenden Ton und verwirft Geplantes.
  void silence() {
    _next?.cancel();
    _next = null;
    if (_isAudible) _ignoreErrors(sounds.stop());
  }

  bool get _isAudible => _isReady && value;

  void _play(YearReviewSound sound) {
    if (_isAudible) _ignoreErrors(sounds.play(sound));
  }

  void _after(Duration delay, VoidCallback action) {
    if (delay == Duration.zero) return action();
    _next = Timer(delay, action);
  }

  /// Ohne Ton oder gemerkte Wahl bleibt der Rückblick voll bedienbar.
  static void _ignoreErrors(Future<void> call) =>
      unawaited(call.catchError((Object _) {}));

  @override
  void dispose() {
    silence();
    _disposed = true;
    super.dispose();
  }
}
