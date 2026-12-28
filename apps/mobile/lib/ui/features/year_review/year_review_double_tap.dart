import 'dart:async';

import 'package:flutter/gestures.dart';

/// Erkennt den zweiten Tipp eines Doppeltipps, dessen erster einer Taste
/// galt. Ist die Taste danach weg, trifft er die Karte und soll sie nicht
/// blättern. Schnelles Tippen auf die Karte selbst und Tipps an anderer
/// Stelle zählen immer.
class YearReviewDoubleTap {
  YearReviewDoubleTap() {
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    // Der Tipp, der den Rückblick öffnete, liegt vor dem ersten Ereignis.
    _restart();
  }

  /// Läuft, solange ein weiterer Tipp zum letzten gehören kann.
  Timer? _window;

  /// Ort des letzten Tipps; null, wenn unbekannt.
  Offset? _position;

  /// Ob der letzte Tipp der Karte galt.
  bool _onCard = false;
  bool _isSecond = false;

  void _restart() {
    _window?.cancel();
    _window = Timer(kDoubleTapTimeout, () {});
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) {
      final last = _position;
      _isSecond =
          (_window?.isActive ?? false) &&
          !_onCard &&
          (last == null || (event.position - last).distance <= kDoubleTapSlop);
      _position = event.position;
      _onCard = false;
      _restart();
    } else if (event is PointerUpEvent) {
      _restart();
    }
  }

  /// Meldet einen Tipp auf die Karte; true, wenn er noch zur Taste gehört.
  bool takeCardTap() {
    _onCard = true;
    return _isSecond;
  }

  void dispose() {
    _window?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
  }
}
