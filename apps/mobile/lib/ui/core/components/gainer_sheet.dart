import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';

import '../theme.dart';
import 'gainer_toolbar_button.dart';

/// Fläche eines Sheets (Spec 6.2).
enum GainerSheetSurface {
  /// Eine Ebene über der Seite: dunkel eine Stufe heller, hell wie die Seite.
  sheet,

  /// Anzeigefenster für Laufendes (Pausentimer): in Hell und Dunkel die
  /// dunkle Fensterpalette, mit „Kontrast erhöhen“ ihre HC-Fassung.
  window,
}

/// Öffnet ein Bottom-Sheet mit Griff. Wischen nach unten, X oder Tippen auf den
/// Hintergrund schließen es. Mit [heightFactor] hat es eine feste Höhe relativ
/// zum Bildschirm, sonst passt es sich dem Inhalt an. [surface] wählt die
/// Fläche, etwa das Anzeigefenster für den Pausentimer.
///
/// Mit [respectPopScope] hält ein `PopScope` im Sheet auch das Wischen auf.
Future<T?> showGainerSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double? heightFactor,
  GainerSheetSurface surface = GainerSheetSurface.sheet,
  bool respectPopScope = false,
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (sheetContext) => GainerSwipeToDismiss(
      respectPopScope: respectPopScope,
      child: GainerSheetFrame(
        heightFactor: heightFactor,
        surface: surface,
        child: Builder(builder: builder),
      ),
    ),
  );
}

/// Gerundete Sheet-Fläche mit Griff oben (Radius 24). Standard liegt sie
/// eine Ebene über der Seite: Inhalte darin erhalten die erhöhten
/// Farbrollen. Mit [surface] `window` ist sie ein Anzeigefenster und in Hell
/// und Dunkel dunkel. Ohne [heightFactor] wächst sie mit dem Inhalt,
/// höchstens bis unter die Statusleiste. Tastaturabstand, Griff und Wischen
/// sind in beiden Flächen gleich.
class GainerSheetFrame extends StatelessWidget {
  const GainerSheetFrame({
    required this.child,
    this.heightFactor,
    this.surface = GainerSheetSurface.sheet,
    super.key,
  });

  final Widget child;
  final double? heightFactor;
  final GainerSheetSurface surface;

  @override
  Widget build(BuildContext context) {
    final factor = heightFactor;
    final layer = switch (surface) {
      GainerSheetSurface.sheet => GainerDesign.elevated,
      GainerSheetSurface.window => GainerDesign.window,
    };
    // Vor der SafeArea messen: Darin ist der untere Rand schon abgezogen,
    // und ein hohes Sheet reichte um ihn in die Statusleiste.
    final height = factor == null ? null : gainerSheetHeight(context, factor);
    final maxHeight = gainerSheetMaxHeight(context);
    return GainerKeyboardInset(
      child: SafeArea(
        top: false,
        child: layer(
          context: context,
          child: Builder(
            builder: (context) {
              final colors = GainerDesign.colorsOf(context);
              return Container(
                height: height,
                constraints: BoxConstraints(maxHeight: maxHeight),
                margin: const EdgeInsets.all(GainerSpacing.xs),
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(GainerRadii.sheet),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: GainerSpacing.xs),
                      child: GainerSheetGrabber(),
                    ),
                    if (factor == null)
                      Flexible(child: child)
                    else
                      Expanded(child: child),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Höchste Sheet-Höhe: unter der Statusleiste bleibt ein Rand, damit Griff
/// und Schließen-Knopf nie unter Uhrzeit und Akku liegen. [context] liegt
/// außerhalb der SafeArea des Sheets, sonst fehlt der untere Rand.
double gainerSheetMaxHeight(BuildContext context) {
  final media = MediaQuery.of(context);
  final available =
      media.size.height -
      media.padding.top -
      media.padding.bottom -
      media.viewInsets.bottom -
      2 * GainerSpacing.xs -
      GainerSpacing.s;
  return math.max(240, available);
}

/// Höhe eines Sheets mit fester Höhe; bei offener Tastatur schrumpft es, damit
/// es vollständig über der Tastatur bleibt.
double gainerSheetHeight(BuildContext context, double factor) {
  final screen = MediaQuery.sizeOf(context).height;
  final keyboard = MediaQuery.viewInsetsOf(context).bottom;
  return math.min(
    gainerSheetMaxHeight(context),
    math.max(240, screen * factor - keyboard),
  );
}

/// Schiebt ein Sheet über die eingeblendete Tastatur, damit Eingabefelder
/// sichtbar bleiben.
class GainerKeyboardInset extends StatelessWidget {
  const GainerKeyboardInset({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedPadding(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: child,
    );
  }
}

/// Griff am oberen Rand eines Sheets.
class GainerSheetGrabber extends StatelessWidget {
  const GainerSheetGrabber({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Container(
      width: 36,
      height: 5,
      decoration: BoxDecoration(
        color: colors.separator,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

/// Kopfzeile eines Sheets wie eine iOS-Navigationsleiste: links die
/// Werkzeugtaste X, der Titel in `headline` mittig, rechts eine Kopftaste wie
/// „Sichern“. Passt der Titel nicht in eine Zeile, bricht er an
/// Leerzeichen in höchstens zwei Zeilen um und der Kopf wird höher; ist ein
/// Wort zu lang für den Platz, wird der Titel kleiner, statt mitten im Wort
/// umzubrechen. X und Aktion bleiben immer ganz sichtbar.
///
/// Solange ein Sheet mit diesem Kopf oben liegt, erscheint eine Bestätigung
/// (`showGainerConfirmation`) unter dem Kopf statt über X und Aktion.
class GainerSheetHeader extends StatefulWidget {
  const GainerSheetHeader({
    required this.title,
    this.leading,
    this.trailing,
    this.compactTrailing = false,
    super.key,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;

  /// Ohne Wirkung; bleibt für bestehende Aufrufer. Aktionen sind immer
  /// kompakt und der Titel bleibt mittig.
  final bool compactTrailing;

  @override
  State<GainerSheetHeader> createState() => _GainerSheetHeaderState();
}

/// Sichtbare Sheet-Köpfe in der Reihenfolge, in der sie erschienen sind.
final _mountedHeaders = <_GainerSheetHeaderState>[];

/// Unterkante (global) des Sheet-Kopfs, der gerade oben liegt, oder null,
/// wenn kein Sheet mit Kopf oben liegt. Ein Sheet liegt oben, wenn seine
/// Route und alle umgebenden Routen (verschachtelte Navigatoren) die
/// obersten ihres Navigators sind; ein Dialog darüber oder ein gerade
/// geschlossenes Sheet zählt nicht.
double? gainerTopSheetHeaderBottom() {
  for (final header in _mountedHeaders.reversed) {
    final bottom = header._bottomIfOnTop();
    if (bottom != null) return bottom;
  }
  return null;
}

class _GainerSheetHeaderState extends State<GainerSheetHeader> {
  @override
  void initState() {
    super.initState();
    _mountedHeaders.add(this);
  }

  @override
  void dispose() {
    _mountedHeaders.remove(this);
    super.dispose();
  }

  double? _bottomIfOnTop() {
    if (!mounted) return null;
    // Nur in einem Sheet (Popup-Route, auch über verschachtelte
    // Navigatoren hinweg); auf einer Seite bleibt die Bestätigung oben.
    var inSheet = false;
    BuildContext? current = context;
    while (current != null) {
      final route = ModalRoute.of(current);
      if (route == null) break;
      if (!route.isCurrent) return null;
      if (route is PopupRoute) inSheet = true;
      final navigator = route.navigator;
      if (navigator == null || !navigator.mounted) break;
      current = navigator.context;
    }
    if (!inSheet) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset(0, box.size.height)).dy;
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final leading = widget.leading;
    final trailing = widget.trailing;
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      // Knöpfe stehen auf demselben 16-pt-Rand wie der Inhalt darunter.
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.xxs,
        GainerSpacing.m,
        GainerSpacing.xxs,
      ),
      // Wie eine Navigationsleiste wächst der Kopf nur begrenzt mit der
      // Schriftgröße; ein langer Titel bricht dann in zwei Zeilen um.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Builder(
          builder: (context) {
            final style = GainerTypography.headline.copyWith(
              color: colors.primaryText,
            );
            final fontSize = style.fontSize ?? 17;
            final shown = MediaQuery.textScalerOf(context).scale(fontSize);
            return _SheetHeaderLayout(
              minTitleScale: shown <= 0
                  ? 1
                  : math.min(1, _headerMinTitleFontSize / shown),
              leading:
                  leading ??
                  GainerToolbarButton(
                    icon: CupertinoIcons.xmark,
                    semanticLabel: 'Schließen',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
              // Ohne Zeilengrenze: Die Anordnung hält den Titel auf zwei
              // Zeilen und schneidet nie mit „…“ ab.
              title: Semantics(
                header: true,
                child: Text(title, textAlign: TextAlign.center, style: style),
              ),
              trailing: trailing == null
                  ? null
                  : GainerHeaderActionScope(child: trailing),
            );
          },
        ),
      ),
    );
  }
}

enum _HeaderSlot { leading, title, trailing }

/// Anordnung des Sheet-Kopfs: Knöpfe links und rechts in voller Größe, der
/// Titel mittig, wenn er symmetrisch Platz hat, sonst im Raum dazwischen.
class _SheetHeaderLayout
    extends SlottedMultiChildRenderObjectWidget<_HeaderSlot, RenderBox> {
  const _SheetHeaderLayout({
    required this.leading,
    required this.title,
    required this.minTitleScale,
    this.trailing,
  });

  final Widget leading;
  final Widget title;
  final Widget? trailing;

  /// Bis zu diesem Faktor verkleinert sich der Titel, um in zwei Zeilen zu
  /// passen.
  final double minTitleScale;

  @override
  Iterable<_HeaderSlot> get slots => _HeaderSlot.values;

  @override
  Widget? childForSlot(_HeaderSlot slot) => switch (slot) {
    _HeaderSlot.leading => leading,
    _HeaderSlot.title => title,
    _HeaderSlot.trailing => trailing,
  };

  @override
  _RenderSheetHeader createRenderObject(BuildContext context) =>
      _RenderSheetHeader(minTitleScale);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSheetHeader renderObject,
  ) => renderObject.minTitleScale = minTitleScale;
}

/// Kleinste Schriftgröße eines verkleinerten Sheet-Titels.
const double _headerMinTitleFontSize = 13;

/// Höhe eines Sheet-Kopfs mit einzeiligem Titel.
const double _headerMinHeight = 52;

/// Abstand zwischen Titel und Knöpfen.
const double _headerSpacing = GainerSpacing.xs;

class _RenderSheetHeader extends RenderBox
    with SlottedContainerRenderObjectMixin<_HeaderSlot, RenderBox> {
  _RenderSheetHeader(this._minTitleScale);

  /// Kleinste Verkleinerung, um den Titel in zwei Zeilen zu halten.
  double get minTitleScale => _minTitleScale;
  double _minTitleScale;
  set minTitleScale(double value) {
    if (value == _minTitleScale) return;
    _minTitleScale = value;
    markNeedsLayout();
  }

  RenderBox? get _leading => childForSlot(_HeaderSlot.leading);
  RenderBox? get _title => childForSlot(_HeaderSlot.title);
  RenderBox? get _trailing => childForSlot(_HeaderSlot.trailing);

  /// Verkleinerung des Titels, damit sein längstes Wort in eine Zeile passt.
  double _titleScale = 1;

  @override
  Iterable<RenderBox> get children => [?_leading, ?_title, ?_trailing];

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  /// Berechnet Größe und Lage aller Teile. [layoutChild] legt ein Kind aus
  /// (oder misst es nur, für Trockenmaße) und liefert seine Größe.
  ({Size size, Offset leading, Offset title, Offset trailing, double scale})
  _compute(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) layoutChild,
  ) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : _naturalWidth(double.infinity);
    final leading = _leading;
    final title = _title;
    final trailing = _trailing;
    final leadingSize = leading == null
        ? Size.zero
        : layoutChild(leading, BoxConstraints(maxWidth: width));
    final trailingSize = trailing == null
        ? Size.zero
        : layoutChild(
            trailing,
            BoxConstraints(
              maxWidth: math.max(0, width - leadingSize.width - _headerSpacing),
            ),
          );
    final leadingGap = leadingSize.width > 0 ? _headerSpacing : 0;
    final trailingGap = trailingSize.width > 0 ? _headerSpacing : 0;
    final side = math.max(
      leadingSize.width + leadingGap,
      trailingSize.width + trailingGap,
    );
    final symmetric = math.max(0.0, width - 2 * side);
    final between = math.max(
      0.0,
      width - leadingSize.width - leadingGap - trailingSize.width - trailingGap,
    );
    final (titleSize, scale) = title == null
        ? (Size.zero, 1.0)
        : _layoutTitle(title, symmetric, between, layoutChild);

    final height = constraints.constrainHeight(
      [
        _headerMinHeight,
        leadingSize.height,
        trailingSize.height,
        titleSize.height + 2 * GainerSpacing.xxs,
      ].reduce(math.max),
    );
    final size = constraints.constrain(Size(width, height));
    final minX = leadingSize.width + leadingGap;
    final maxX =
        size.width - trailingSize.width - trailingGap - titleSize.width;
    final centered = (size.width - titleSize.width) / 2;
    // Mittig im Sheet; reicht der Platz daneben nicht, rückt der Titel wie
    // in einer iOS-Navigationsleiste nur so weit, bis er die Knöpfe nicht
    // berührt.
    final titleX = maxX < minX ? minX : centered.clamp(minX, maxX);
    return (
      size: size,
      leading: Offset(0, (size.height - leadingSize.height) / 2),
      title: Offset(titleX, (size.height - titleSize.height) / 2),
      trailing: Offset(
        size.width - trailingSize.width,
        (size.height - trailingSize.height) / 2,
      ),
      scale: scale,
    );
  }

  /// Legt den Titel aus und liefert seine sichtbare Größe und Verkleinerung.
  /// Mittig, wenn er symmetrisch Platz findet; sonst nutzt er den ganzen
  /// Raum zwischen den Knöpfen.
  (Size, double) _layoutTitle(
    RenderBox title,
    double symmetric,
    double between,
    Size Function(RenderBox child, BoxConstraints constraints) layoutChild,
  ) {
    final natural = title.getMaxIntrinsicWidth(double.infinity);
    final available = natural <= symmetric ? symmetric : between;
    final scale = _titleScaleFor(title, natural, available);
    final unscaled = layoutChild(
      title,
      BoxConstraints(maxWidth: scale == 0 ? 0 : available / scale),
    );
    return (unscaled * scale, scale);
  }

  /// Verkleinerung des Titels in der Breite [available]: Sein längstes Wort
  /// passt in eine Zeile, und er bleibt bis zum Mindestmaß auf höchstens
  /// zwei Zeilen. Reicht auch das nicht, wird der Kopf höher, abgeschnitten
  /// wird nichts.
  double _titleScaleFor(RenderBox title, double natural, double available) {
    var scale = 1.0;
    // Längstes Wort: so breit muss eine Zeile mindestens sein, damit
    // nichts mitten im Wort umbricht.
    final longestWord = title.getMinIntrinsicWidth(double.infinity);
    if (longestWord > available && longestWord > 0) {
      scale = available / longestWord;
    }
    final oneLine = title.getMaxIntrinsicHeight(natural);
    int lines(double s) => oneLine <= 0
        ? 1
        : (title.getMaxIntrinsicHeight(available / s) / oneLine).round();
    if (available > 0 && lines(scale) > 2 && scale > minTitleScale) {
      scale = _twoLineScale(lines, scale) ?? scale;
    }
    return scale;
  }

  /// Größte Verkleinerung zwischen [minTitleScale] und [tooBig], bei der
  /// [lines] höchstens zwei Zeilen ergibt; null, wenn der Titel selbst beim
  /// Mindestmaß mehr braucht.
  double? _twoLineScale(int Function(double scale) lines, double tooBig) {
    var fits = minTitleScale;
    if (lines(fits) > 2) return null;
    var upper = tooBig;
    for (var i = 0; i < 10; i++) {
      final mid = (fits + upper) / 2;
      if (lines(mid) <= 2) {
        fits = mid;
      } else {
        upper = mid;
      }
    }
    return fits;
  }

  double _naturalWidth(double height) {
    final leading = _leading?.getMaxIntrinsicWidth(height) ?? 0;
    final trailing = _trailing?.getMaxIntrinsicWidth(height) ?? 0;
    final title = _title?.getMaxIntrinsicWidth(height) ?? 0;
    return 2 * (math.max(leading, trailing) + _headerSpacing) + title;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _compute(constraints, (child, c) => child.getDryLayout(c)).size;

  @override
  void performLayout() {
    final layout = _compute(constraints, (child, c) {
      child.layout(c, parentUsesSize: true);
      return child.size;
    });
    size = layout.size;
    _titleScale = layout.scale;
    for (final (child, offset) in [
      (_leading, layout.leading),
      (_title, layout.title),
      (_trailing, layout.trailing),
    ]) {
      if (child != null) (child.parentData! as BoxParentData).offset = offset;
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      (_leading?.getMinIntrinsicWidth(height) ?? 0) +
      (_trailing?.getMinIntrinsicWidth(height) ?? 0) +
      2 * _headerSpacing;

  @override
  double computeMaxIntrinsicWidth(double height) => _naturalWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  Matrix4 _titleTransform(Offset offset) =>
      Matrix4.translationValues(offset.dx, offset.dy, 0)
        ..scaleByDouble(_titleScale, _titleScale, 1, 1);

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    final offset = (child.parentData! as BoxParentData).offset;
    if (identical(child, _title) && _titleScale != 1) {
      transform.multiply(_titleTransform(offset));
    } else {
      transform.translateByDouble(offset.dx, offset.dy, 0, 1);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      final childOffset = (child.parentData! as BoxParentData).offset;
      if (identical(child, _title) && _titleScale != 1) {
        context.pushTransform(
          needsCompositing,
          offset,
          _titleTransform(childOffset),
          (context, offset) => context.paintChild(child, offset),
        );
      } else {
        context.paintChild(child, offset + childOffset);
      }
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children.toList().reversed) {
      final childOffset = (child.parentData! as BoxParentData).offset;
      final bool hit;
      if (identical(child, _title) && _titleScale != 1) {
        hit = result.addWithPaintTransform(
          transform: _titleTransform(childOffset),
          position: position,
          hitTest: (result, transformed) =>
              child.hitTest(result, position: transformed),
        );
      } else {
        hit = result.addWithPaintOffset(
          offset: childOffset,
          position: position,
          hitTest: (result, transformed) =>
              child.hitTest(result, position: transformed),
        );
      }
      if (hit) return true;
    }
    return false;
  }
}

/// Markiert Aktionen in einer Kopfzeile; `GainerPillButton` wird darin zur
/// kompakten Kapsel wie ein hervorgehobener Knopf der Navigationsleiste.
class GainerHeaderActionScope extends InheritedWidget {
  const GainerHeaderActionScope({required super.child, super.key});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GainerHeaderActionScope>() !=
      null;

  @override
  bool updateShouldNotify(GainerHeaderActionScope oldWidget) => false;
}

/// Lässt ein Sheet dem Finger nach unten folgen. Weit genug oder schnell
/// genug gewischt schließt es, sonst federt es zurück. Scrollbare Inhalte
/// behalten ihre eigene Scrollgeste.
class GainerSwipeToDismiss extends StatefulWidget {
  const GainerSwipeToDismiss({
    required this.child,
    this.respectPopScope = false,
    super.key,
  });

  final Widget child;

  /// true: Hält ein `PopScope` im Sheet das Schließen auf (etwa
  /// `GainerSheetDiscardGuard` bei ungespeicherten Eingaben), fragt Wischen
  /// wie Zurück nach und das Sheet federt zurück.
  final bool respectPopScope;

  @override
  State<GainerSwipeToDismiss> createState() => _GainerSwipeToDismissState();
}

class _GainerSwipeToDismissState extends State<GainerSwipeToDismiss>
    with SingleTickerProviderStateMixin {
  static const _dismissVelocity = 700.0;
  static const _dismissFraction = 0.25;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(() => setState(() => _offset = _settleFrom * _settle.value));

  double _offset = 0;
  double _settleFrom = 0;
  var _dismissed = false;

  void _onUpdate(DragUpdateDetails details) {
    _settle.stop();
    setState(() => _offset = math.max(0, _offset + details.delta.dy));
  }

  void _onEnd(DragEndDetails details) {
    final height = context.size?.height ?? 1;
    final velocity = details.primaryVelocity ?? 0;
    if (!_dismissed &&
        (velocity > _dismissVelocity || _offset > height * _dismissFraction)) {
      if (widget.respectPopScope &&
          ModalRoute.of(context)?.popDisposition ==
              RoutePopDisposition.doNotPop) {
        // Löst die Rückfrage des PopScope aus, statt das Sheet zu schließen.
        Navigator.of(context).maybePop();
        _springBack();
        return;
      }
      _dismissed = true;
      Navigator.of(context).pop();
      return;
    }
    _springBack();
  }

  void _springBack() {
    // Bei reduzierter Bewegung springt das Sheet ohne Federweg zurück.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      setState(() => _offset = 0);
      return;
    }
    _settleFrom = _offset;
    _settle.reverse(from: 1);
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: _onUpdate,
      onVerticalDragEnd: _onEnd,
      child: Transform.translate(
        offset: Offset(0, _offset),
        child: widget.child,
      ),
    );
  }
}
