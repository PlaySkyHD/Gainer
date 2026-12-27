import 'package:flutter/cupertino.dart';

/// `AnimatedSize`, das „Bewegung reduzieren“ beachtet: Dann hat [child] im
/// selben Bild seine neue Größe. `AnimatedSize` mit `Duration.zero` taugt dafür
/// nicht: Es markiert sich im eigenen Layout neu und wirft in Debug-Builds.
class GainerAnimatedSize extends StatefulWidget {
  const GainerAnimatedSize({
    required this.duration,
    required this.child,
    this.curve = Curves.linear,
    this.alignment = Alignment.center,
    super.key,
  });

  /// Dauer ohne reduzierte Bewegung.
  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;
  final Widget child;

  @override
  State<GainerAnimatedSize> createState() => _GainerAnimatedSizeState();
}

class _GainerAnimatedSizeState extends State<GainerAnimatedSize> {
  /// Das Kind behält Zustand und Eingaben, wenn beim Umschalten die Hülle
  /// entfällt oder dazukommt.
  final _childKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _childKey, child: widget.child);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return AnimatedSize(
      duration: widget.duration,
      curve: widget.curve,
      alignment: widget.alignment,
      child: child,
    );
  }
}
