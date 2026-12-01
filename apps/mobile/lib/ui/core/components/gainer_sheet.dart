import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_toolbar_button.dart';

/// Öffnet ein Bottom-Sheet mit Griff. Wischen nach unten, X oder Tippen auf den
/// Hintergrund schließen es. Mit [heightFactor] hat es eine feste Höhe relativ
/// zum Bildschirm, sonst passt es sich dem Inhalt an.
Future<T?> showGainerSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double? heightFactor,
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (sheetContext) => GainerSwipeToDismiss(
      child: GainerSheetFrame(
        heightFactor: heightFactor,
        child: Builder(builder: builder),
      ),
    ),
  );
}

/// Gerundete Sheet-Fläche mit Griff oben. Sie liegt eine Ebene über der
/// Seite: Inhalte darin erhalten die erhöhten Farbrollen. Ohne
/// [heightFactor] wächst sie mit dem Inhalt, höchstens bis unter die
/// Statusleiste.
class GainerSheetFrame extends StatelessWidget {
  const GainerSheetFrame({required this.child, this.heightFactor, super.key});

  final Widget child;
  final double? heightFactor;

  @override
  Widget build(BuildContext context) {
    final factor = heightFactor;
    return GainerKeyboardInset(
      child: SafeArea(
        top: false,
        child: GainerDesign.elevated(
          context: context,
          child: Builder(
            builder: (context) {
              final colors = GainerDesign.colorsOf(context);
              return Container(
                height: factor == null
                    ? null
                    : gainerSheetHeight(context, factor),
                constraints: BoxConstraints(
                  maxHeight: gainerSheetMaxHeight(context),
                ),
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
/// und Schließen-Knopf nie unter Uhrzeit und Akku liegen.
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

/// Kopfzeile eines Sheets wie eine iOS-Navigationsleiste: links ein runder
/// Schließen-Knopf, der Titel immer mittig und einzeilig, rechts eine
/// kompakte Aktion wie „Sichern“.
class GainerSheetHeader extends StatelessWidget {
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
  Widget build(BuildContext context) {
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
      // Schriftgröße; Titel und Aktion bleiben in der festen Höhe lesbar.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: SizedBox(
          height: 52,
          child: NavigationToolbar(
            leading:
                leading ??
                GainerToolbarButton(
                  icon: CupertinoIcons.xmark,
                  semanticLabel: 'Schließen',
                  onPressed: () => Navigator.of(context).pop(),
                ),
            middle: Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
            trailing: trailing == null
                ? null
                : GainerHeaderActionScope(child: trailing!),
            middleSpacing: GainerSpacing.xs,
          ),
        ),
      ),
    );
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
