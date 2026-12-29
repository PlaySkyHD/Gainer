import 'dart:async';

import 'package:flutter/gestures.dart';

/// Erkennt den zweiten Tipp eines Doppeltipps, dessen erster einer Taste
/// galt. Ist die Taste danach weg, trifft er die Karte und soll sie nicht
/// blättern. Schnelles Tippen auf die Karte selbst und Tipps an anderer
/// Stelle zählen immer, ebenso ein Tipp nach Wischen oder Scrollen.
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

  /// Ob die letzte Berührung ein Tipp auf eine Taste gewesen sein kann.
  bool _onKey = true;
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
          _onKey &&
          (last == null || (event.position - last).distance <= kDoubleTapSlop);
      _position = event.position;
      _onKey = true;
      _restart();
    } else if (event is PointerCancelEvent || _hasMoved(event)) {
      _onKey = false;
    } else if (event is PointerUpEvent) {
      _restart();
    }
  }

  /// Weiter als ein Tipp verrutschen darf.
  bool _hasMoved(PointerEvent event) {
    final start = _position;
    return start != null &&
        (event.down || event is PointerUpEvent) &&
        (event.position - start).distance > kTouchSlop;
  }

  /// Meldet einen Tipp auf die Karte; true, wenn er noch zur Taste gehört.
  bool takeCardTap() {
    _onKey = false;
    return _isSecond;
  }

  void dispose() {
    _window?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
  }
}
