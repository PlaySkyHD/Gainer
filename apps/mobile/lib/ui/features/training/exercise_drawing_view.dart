import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/exercise_drawings.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'exercise_drawing_paths.dart';

/// Kleines Standbild einer Übung in der Übungsauswahl. Der Platz steht vor dem
/// Laden fest, damit die Liste nicht springt. Für VoiceOver ausgeblendet: Der
/// Name der Übung steht in derselben Zeile.
class ExerciseDrawingThumbnail extends StatefulWidget {
  const ExerciseDrawingThumbnail(this.drawing, {super.key});

  static const double size = 44;

  final ExerciseDrawing drawing;

  @override
  State<ExerciseDrawingThumbnail> createState() =>
      _ExerciseDrawingThumbnailState();
}

class _ExerciseDrawingThumbnailState extends State<ExerciseDrawingThumbnail> {
  Path? _path;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(ExerciseDrawingThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.drawing != widget.drawing) _load();
  }

  Future<void> _load() async {
    final bundle = DefaultAssetBundle.of(context);
    final asset = widget.drawing.startAsset;
    _path = cachedExerciseDrawingPath(bundle, asset);
    if (_path != null) return;
    final path = await loadExerciseDrawingPath(bundle, asset);
    if (!mounted || asset != widget.drawing.startAsset) return;
    setState(() => _path = path);
  }

  @override
  Widget build(BuildContext context) {
    final path = _path;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: ExerciseDrawingThumbnail.size,
        child: path == null
            ? null
            : RepaintBoundary(
                child: CustomPaint(
                  painter: _DrawingPainter(
                    start: path,
                    color: GainerDesign.colorsOf(context).primaryText,
                    // So klein wären die Linien sonst dünner als ein Pixel.
                    outline: 0.4,
                  ),
                ),
              ),
      ),
    );
  }
}

/// Zeichnung in der Übungsansicht: wechselt zwischen zwei Positionen und lässt
/// sich anhalten. Bei reduzierter Bewegung steht die erste Position. Ist eine
/// Datei nicht lesbar, bleibt nichts zurück, auch kein Abstand.
class ExerciseDrawingCard extends StatefulWidget {
  const ExerciseDrawingCard({
    required this.drawing,
    required this.exerciseName,
    super.key,
  });

  /// Zeit von einem Wechsel zum nächsten: 1 s Stand und die Überblendung.
  static const Duration interval = Duration(milliseconds: 1200);

  static const Duration crossfade = Duration(milliseconds: 200);

  final ExerciseDrawing drawing;
  final String exerciseName;

  @override
  State<ExerciseDrawingCard> createState() => _ExerciseDrawingCardState();
}

class _ExerciseDrawingCardState extends State<ExerciseDrawingCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const double _height = 220;

  late final AnimationController _position = AnimationController(
    vsync: this,
    duration: ExerciseDrawingCard.crossfade,
  );
  late final Animation<double> _blend = CurvedAnimation(
    parent: _position,
    curve: Curves.easeInOut,
  );

  /// Zwischen den Wechseln läuft nur dieser Timer, kein Ticker.
  Timer? _timer;
  Path? _start;
  Path? _end;
  bool _failed = false;
  bool _paused = false;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAccessibilityFeatures() {
    setState(_readReduceMotion);
    _updateTimer();
  }

  /// iOS meldet „Bewegung reduzieren“ nur als `reduceMotion`; `MediaQuery`
  /// kennt den Wert nicht und baut beim Umschalten auch nicht neu.
  void _readReduceMotion() {
    _reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        View.of(context).platformDispatcher.accessibilityFeatures.reduceMotion;
    if (_reduceMotion) _position.value = 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readReduceMotion();
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    if (_start == null && !_failed) {
      unawaited(_load());
    } else {
      _updateTimer();
    }
  }

  Future<void> _load() async {
    final bundle = DefaultAssetBundle.of(context);
    final paths = await Future.wait([
      loadExerciseDrawingPath(bundle, widget.drawing.startAsset),
      loadExerciseDrawingPath(bundle, widget.drawing.endAsset),
    ]);
    if (!mounted) return;
    setState(() {
      _start = paths[0];
      _end = paths[1];
      _failed = paths.contains(null);
    });
    _updateTimer();
  }

  void _updateTimer() {
    final run =
        _end != null &&
        !_failed &&
        !_paused &&
        !_reduceMotion &&
        _tickerEnabled;
    if (!run) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(ExerciseDrawingCard.interval, (_) => _switch());
  }

  void _switch() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    if (!_isOnScreen()) return;
    if (_position.isForwardOrCompleted) {
      _position.reverse();
    } else {
      _position.forward();
    }
  }

  /// Die Liste hält auch Zeilen knapp außerhalb des sichtbaren Bereichs.
  bool _isOnScreen() {
    final box = context.findRenderObject();
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || viewport is! RenderBox) return true;
    final offset = box.localToGlobal(Offset.zero, ancestor: viewport);
    return (offset & box.size).overlaps(Offset.zero & viewport.size);
  }

  void _togglePaused() {
    setState(() => _paused = !_paused);
    _updateTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    final start = _start;
    final name = widget.exerciseName;
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.m),
      child: GainerCard(
        padding: const EdgeInsets.all(GainerSpacing.xs),
        child: SizedBox(
          height: _height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Semantics(
                container: true,
                image: true,
                label: _reduceMotion
                    ? 'Zeichnung: $name'
                    : 'Zeichnung: $name, Bewegung zwischen zwei Positionen',
                child: start == null ? null : _drawing(start),
              ),
              if (!_reduceMotion)
                Align(
                  alignment: Alignment.bottomRight,
                  // Eigener Knoten: Sonst wäre für VoiceOver die ganze
                  // Karte die Taste.
                  child: Semantics(
                    container: true,
                    child: _PauseButton(paused: _paused, onTap: _togglePaused),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mit Taste bleibt beidseitig Platz: Sie liegt nie auf den Linien, und die
  /// Zeichnung steht weiter mittig.
  Widget _drawing(Path start) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: _reduceMotion ? 0 : GainerPressFeedback.minTouchTarget,
    ),
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _DrawingPainter(
          start: start,
          end: _end,
          blend: _blend,
          color: GainerDesign.colorsOf(context).primaryText,
        ),
      ),
    ),
  );
}

class _PauseButton extends StatelessWidget {
  const _PauseButton({required this.paused, required this.onTap});

  final bool paused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GainerPressable(
    key: const ValueKey('exercise-drawing-pause'),
    semanticLabel: paused ? 'Animation abspielen' : 'Animation anhalten',
    effect: GainerPressEffect.dim,
    onTap: onTap,
    child: Icon(
      paused ? CupertinoIcons.play_fill : CupertinoIcons.pause_fill,
      size: GainerDesign.glyph(context, 20),
      color: GainerDesign.colorsOf(context).control,
    ),
  );
}

/// Zeichnet eine oder zwei Phasen, eingepasst und mittig. Beide teilen
/// Ausschnitt und Maßstab, damit nur der bewegte Teil wandert.
class _DrawingPainter extends CustomPainter {
  _DrawingPainter({
    required this.start,
    required this.color,
    this.end,
    this.blend,
    this.outline = 0,
  }) : super(repaint: blend);

  final Path start;
  final Path? end;
  final Animation<double>? blend;
  final Color color;

  /// Zusätzliche Linienbreite in pt.
  final double outline;

  late final Rect _bounds = switch (end) {
    final end? => start.getBounds().expandToInclude(end.getBounds()),
    null => start.getBounds(),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final fitted = applyBoxFit(BoxFit.contain, _bounds.size, size).destination;
    final scale = fitted.width / _bounds.width;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-_bounds.center.dx, -_bounds.center.dy);
    final t = blend?.value ?? 0;
    final second = end;
    if (t == 0 || second == null) return _draw(canvas, start, 1, scale);
    if (t == 1) return _draw(canvas, second, 1, scale);
    // Addiert ergeben beide Anteile an unbewegten Linien wieder volle
    // Deckkraft; übereinander gemalt würden sie kurz blasser.
    canvas.saveLayer(_bounds, Paint());
    _draw(canvas, start, 1 - t, scale);
    _draw(canvas, second, t, scale, BlendMode.plus);
    canvas.restore();
  }

  void _draw(
    Canvas canvas,
    Path path,
    double opacity,
    double scale, [
    BlendMode mode = BlendMode.srcOver,
  ]) {
    final paint = Paint()
      ..color = color.withValues(alpha: color.a * opacity)
      ..blendMode = mode;
    canvas.drawPath(path, paint);
    if (outline == 0) return;
    canvas.drawPath(
      path,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = outline / scale,
    );
  }

  @override
  bool shouldRepaint(_DrawingPainter old) =>
      start != old.start ||
      end != old.end ||
      blend != old.blend ||
      color != old.color ||
      outline != old.outline;
}
