import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../theme.dart';
import 'gainer_haptics.dart';
import 'gainer_sheet.dart';

/// Lässt VoiceOver eine kurze Rückmeldung vorlesen, etwa „Kopiert“.
/// Fehler laufen mit `assertive`, damit sie laufende Ansagen unterbrechen.
Future<void> gainerAnnounce(
  BuildContext context,
  String message, {
  bool assertive = false,
}) {
  final view = View.maybeOf(context);
  if (view == null) return Future.value();
  return SemanticsService.sendAnnouncement(
    view,
    message,
    Directionality.maybeOf(context) ?? TextDirection.ltr,
    assertiveness: assertive ? Assertiveness.assertive : Assertiveness.polite,
  );
}

/// Art einer kurzen Bestätigung; bestimmt Symbol, Farbe und Haptik.
enum GainerConfirmationKind {
  /// Aktion hat gegriffen (Gespeichert, Hinzugefügt, Kopiert).
  success,

  /// Etwas wurde gelöscht oder entfernt.
  deleted,

  /// Aktion ist fehlgeschlagen.
  error,
}

/// Wie lange eine Bestätigung stehen bleibt, bevor sie ausblendet.
const gainerConfirmationDuration = Duration(milliseconds: 1500);

_GainerHudHandle? _activeHud;

/// Kurze Rückmeldung für eine abgeschlossene Aktion: spürbar (Haptik nach
/// [GainerHaptics]), für VoiceOver angesagt und oben als Pille im Gainer-Stil
/// sichtbar, die nicht antippbar ist und nach [duration] von selbst
/// verschwindet. Eine neue Bestätigung ersetzt eine noch sichtbare.
///
/// Liegt ein Sheet mit [GainerSheetHeader] oben, steht die Pille unter
/// dessen Kopf, damit sie X und „Fertig“ nicht verdeckt, gleich ob das Sheet
/// oder die Seite darunter meldet. Ein Sheet ohne solchen Kopf zeigt sie am
/// unteren Rand. Auf Seiten bleibt sie oben.
///
/// Mit `showHud: false` bleibt es bei Haptik und Ansage, etwa wenn die Zeile
/// den Zustand schon selbst zeigt (siehe `GainerCopyRow`).
Future<void> showGainerConfirmation(
  BuildContext context,
  String message, {
  GainerConfirmationKind kind = GainerConfirmationKind.success,
  Duration duration = gainerConfirmationDuration,
  bool showHud = true,
}) {
  final haptic = switch (kind) {
    GainerConfirmationKind.success => GainerHaptics.confirm(),
    GainerConfirmationKind.deleted => GainerHaptics.delete(),
    GainerConfirmationKind.error => GainerHaptics.error(),
  };
  if (showHud) {
    _showHud(context, message: message, kind: kind, duration: duration);
  }
  final announcement = gainerAnnounce(
    context,
    message,
    assertive: kind == GainerConfirmationKind.error,
  );
  return Future.wait([haptic, announcement]).then((_) {});
}

void _showHud(
  BuildContext context, {
  required String message,
  required GainerConfirmationKind kind,
  required Duration duration,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final placement = _placementFor(context);
  _activeHud?.remove();
  late final _GainerHudHandle handle;
  final entry = OverlayEntry(
    builder: (_) => _GainerHud(
      message: message,
      kind: kind,
      duration: duration,
      placement: placement,
      onDone: () => handle.remove(),
    ),
  );
  handle = _GainerHudHandle(entry);
  _activeHud = handle;
  overlay.insert(entry);
}

/// Wo die Pille steht: oben auf der Seite, unter einem Sheet-Kopf (globale
/// Unterkante) oder am unteren Rand eines Sheets ohne Kopf.
sealed class _HudPlacement {
  const _HudPlacement();
}

final class _HudTop extends _HudPlacement {
  const _HudTop();
}

final class _HudBelow extends _HudPlacement {
  const _HudBelow(this.y);

  final double y;
}

final class _HudBottom extends _HudPlacement {
  const _HudBottom();
}

_HudPlacement _placementFor(BuildContext context) {
  if (gainerTopSheetHeaderBottom() case final y?) return _HudBelow(y);
  // Ein Sheet ohne Kopf meldet selbst: unten statt über seinem Inhalt.
  final route = ModalRoute.of(context);
  if (route is PopupRoute && route.isCurrent) return const _HudBottom();
  return const _HudTop();
}

final class _GainerHudHandle {
  _GainerHudHandle(this.entry);

  final OverlayEntry entry;
  bool _removed = false;

  void remove() {
    if (_removed) return;
    _removed = true;
    entry
      ..remove()
      ..dispose();
    if (identical(_activeHud, this)) _activeHud = null;
  }
}

class _GainerHud extends StatefulWidget {
  const _GainerHud({
    required this.message,
    required this.kind,
    required this.duration,
    required this.placement,
    required this.onDone,
  });

  final String message;
  final GainerConfirmationKind kind;
  final Duration duration;
  final _HudPlacement placement;
  final VoidCallback onDone;

  @override
  State<_GainerHud> createState() => _GainerHudState();
}

class _GainerHudState extends State<_GainerHud>
    with SingleTickerProviderStateMixin {
  late final AnimationController _visibility = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    reverseDuration: const Duration(milliseconds: 150),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _visibility,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeOut,
  );
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    _visibility.forward();
    _hold = Timer(widget.duration, () {
      if (!mounted) return;
      _visibility.reverse().whenCompleteOrCancel(() {
        if (mounted) widget.onDone();
      });
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    _visibility.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final failure = widget.kind == GainerConfirmationKind.error;
    final pill = DecoratedBox(
      decoration: BoxDecoration(
        // Hell hebt sich die weiße Fläche mit Schatten vom grauen Hintergrund
        // ab, dunkel die erhöhte Fläche vom Schwarz.
        color: colors.background.computeLuminance() < 0.5
            ? colors.elevatedSurface
            : colors.surface,
        borderRadius: GainerRadii.pill,
        boxShadow: [
          BoxShadow(
            color: CupertinoColors.black.withValues(alpha: 0.15),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: GainerSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              switch (widget.kind) {
                GainerConfirmationKind.success =>
                  CupertinoIcons.checkmark_circle_fill,
                GainerConfirmationKind.deleted => CupertinoIcons.trash_fill,
                GainerConfirmationKind.error =>
                  CupertinoIcons.exclamationmark_circle_fill,
              },
              size: 20,
              color: failure ? colors.destructive : colors.accent,
            ),
            const SizedBox(width: GainerSpacing.xs),
            Flexible(
              child: Text(
                widget.message,
                textAlign: TextAlign.center,
                style: GainerTypography.body.copyWith(
                  color: colors.primaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final animated = AnimatedBuilder(
      animation: _curve,
      child: pill,
      builder: (context, child) {
        final t = _curve.value;
        final faded = Opacity(opacity: t, child: child);
        // Bei reduzierter Bewegung nur Einblenden, kein Größenwechsel.
        if (reduceMotion) return faded;
        return Transform.scale(scale: 0.95 + 0.05 * t, child: faded);
      },
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: switch (widget.placement) {
          _HudTop() => SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  GainerSpacing.m,
                  GainerSpacing.xs,
                  GainerSpacing.m,
                  0,
                ),
                child: animated,
              ),
            ),
          ),
          // Unter dem Sheet-Kopf: X und „Fertig“ bleiben sichtbar.
          _HudBelow(:final y) => Padding(
            padding: EdgeInsets.fromLTRB(
              GainerSpacing.m,
              y + GainerSpacing.xs,
              GainerSpacing.m,
              0,
            ),
            child: Align(alignment: Alignment.topCenter, child: animated),
          ),
          // Über Tastatur und Home-Indikator am unteren Rand.
          _HudBottom() => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    GainerSpacing.m,
                    0,
                    GainerSpacing.m,
                    GainerSpacing.m,
                  ),
                  child: animated,
                ),
              ),
            ),
          ),
        },
      ),
    );
  }
}
