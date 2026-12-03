import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'gainer_section_header.dart';
import 'gainer_toolbar_button.dart';
import 'gainer_toolbar_slots.dart';

/// Seite mit großem Titel in `display` am Listenanfang, der beim Scrollen in
/// eine kompakte Titelleiste in `headline` übergeht (Spec 6.2). Optional
/// steht eine Kennung über dem Titel (`eyebrow`), etwa „DI · 1. DEZEMBER“
/// auf der Übersicht.
///
/// - Ein Titel, der in eine Zeile passt, steht wie bei iOS im großen Titel
///   der Navigationsleiste.
/// - Mit Kennung oder wenn der Titel nicht in eine Zeile passt, steht er als
///   erster Eintrag der Liste: Er bricht an Leerzeichen und Bindestrichen um,
///   statt zu schrumpfen (Spec 4.4). Nur ein einzelnes Wort, das breiter als
///   die Zeile ist, wird kleiner.
/// - Erreicht der große Titel beim Scrollen die Kopfzeile, blendet er aus und
///   der kompakte Titel ein. So steht er nie angeschnitten unter den
///   Kopftasten.
class GainerScaffold extends StatefulWidget {
  const GainerScaffold({
    required this.title,
    required this.children,
    this.leading,
    this.trailing = const [],
    this.onRefresh,
    this.collapsedTitle = true,
    this.eyebrow,
    super.key,
  });

  final String title;
  final List<Widget> children;

  /// Linke Toolbar-Aktion, z. B. ein Zurück-Button.
  final Widget? leading;

  /// Rechte Toolbar-Aktionen in Reihenfolge von links nach rechts.
  final List<Widget> trailing;

  /// Aktiviert Ziehen zum Aktualisieren am Listenanfang.
  final Future<void> Function()? onRefresh;

  /// false: Eingeklappt steht kein Titel neben einer breiten linken Aktion
  /// (etwa der Tages-Pille), statt wie ein Brotkrumen daneben zu rutschen.
  final bool collapsedTitle;

  /// Kennung über dem großen Titel in normaler Schreibung, etwa
  /// „Di · 1. Dezember“. Sie ersetzt keine Datumsanzeige im Inhalt.
  final String? eyebrow;

  @override
  State<GainerScaffold> createState() => _GainerScaffoldState();
}

/// Rand links und rechts des großen Titels wie in der Navigationsleiste.
const double _titleEdge = GainerSpacing.m;

/// Rand unter dem großen Titel wie in der Navigationsleiste.
const double _titleBottom = 8;

/// Höhe des großen Titels in der Navigationsleiste ohne Textskalierung.
const double _largeTitleHeight = 52;

/// Abstand der Kennung zur Kopfzeile (Spec 6.2, 8–10 pt).
const double _eyebrowTop = 9;

/// Abstand zwischen Kennung und Titel; Platz für die Umlautpunkte.
const double _eyebrowGap = 4;

/// Über diese Strecke blendet ein Titel aus, sobald seine Oberkante die
/// Kopfzeile erreicht; danach würden seine Buchstaben angeschnitten.
const double _fadeDistance = 8;

/// Textskalierung des großen Titels: wie in `CupertinoSliverNavigationBar`
/// gedämpft (ein Drittel des Zuwachses), damit Titel und Kopfzeile bei
/// großer Schrift im Verhältnis bleiben.
double _titleScale(BuildContext context) {
  final scale =
      MediaQuery.textScalerOf(context).scale(_largeTitleHeight) /
      _largeTitleHeight;
  return scale < 1 ? scale : 1 + (scale - 1) / 3;
}

/// Zeilenhöhe des großen Titels (`display`) ohne Textskalierung.
final double _titleLine =
    GainerTypography.display.fontSize! * GainerTypography.display.height!;

/// Oberkante des großen Titels in Ruhe unter der Kopfzeile: Er steht unten im
/// Platz des großen Titels der Navigationsleiste, 8 pt über dessen Rand.
double _restingTitleTop(double scale) =>
    _largeTitleHeight * scale - _titleBottom - _titleLine * scale;

/// Deckkraft eines Titels, dessen Oberkante [hidden] pt unter der Kopfzeile
/// verschwunden ist.
double _fadeFor(double hidden) => (1 - hidden / _fadeDistance).clamp(0.0, 1.0);

class _GainerScaffoldState extends State<GainerScaffold> {
  /// Die linke Aktion nimmt nur den Platz, den die rechten übrig lassen.
  final _toolbarLink = GainerToolbarLink();

  /// Deckkraft des großen Titels, in Ruhe 1. Der kompakte Titel in der
  /// Kopfzeile steht mit dem Rest, so ist immer genau einer zu sehen.
  final _titleOpacity = ValueNotifier<double>(1);

  /// Deckkraft der Kennung über dem Titel.
  final _eyebrowOpacity = ValueNotifier<double>(1);

  final _titleKey = GlobalKey(debugLabel: 'gainer-scaffold-title');
  final _eyebrowKey = GlobalKey(debugLabel: 'gainer-scaffold-eyebrow');
  final _blockKey = GlobalKey(debugLabel: 'gainer-scaffold-title-block');

  /// Titel steht in der Liste (Kennung oder Umbruch), sonst in der Leiste.
  bool _inList = false;

  /// Leiste: Oberkante des Titels unter dem Rand des großen Titels in Ruhe.
  double _inlineTitleTop = 0;

  @override
  void dispose() {
    _titleOpacity.dispose();
    _eyebrowOpacity.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final offset = math.max(0.0, notification.metrics.pixels);
    if (_inList) {
      // Der Titelblock ist der erste Eintrag der Liste: Was über seiner
      // Oberkante liegt, ist unter der Kopfzeile verschwunden.
      _follow(_titleKey, _titleOpacity, offset);
      _follow(_eyebrowKey, _eyebrowOpacity, offset);
    } else {
      // Der große Titel der Leiste steht unten in seinem Bereich, der beim
      // Scrollen von oben schrumpft.
      _titleOpacity.value = _fadeFor(offset - _inlineTitleTop);
    }
    return false;
  }

  /// Blendet das Element unter [key] aus, sobald die Liste um mehr als seinen
  /// Abstand zur Oberkante des Titelblocks gescrollt ist. Der Abstand hängt
  /// nicht vom Scrollstand ab, deshalb stimmt er auch vor dem nächsten
  /// Layout.
  void _follow(GlobalKey key, ValueNotifier<double> opacity, double offset) {
    final box = key.currentContext?.findRenderObject();
    final block = _blockKey.currentContext?.findRenderObject();
    if (box is! RenderBox || block is! RenderBox) return;
    if (!box.attached || !box.hasSize || !block.attached) return;
    final top = box.localToGlobal(Offset.zero, ancestor: block).dy;
    opacity.value = _fadeFor(offset - top);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final theme = CupertinoTheme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final inList =
            widget.eyebrow != null ||
            !_fitsOneLine(context, constraints.maxWidth);
        _inList = inList;
        _inlineTitleTop = _restingTitleTop(_titleScale(context));
        final page = CupertinoTheme(
          data: theme.copyWith(
            textTheme: theme.textTheme.copyWith(
              navLargeTitleTextStyle: GainerTypography.display.copyWith(
                color: colors.primaryText,
              ),
              navTitleTextStyle: GainerTypography.headline.copyWith(
                color: colors.primaryText,
              ),
            ),
          ),
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: inList
                ? _listTitlePage(context, colors, constraints.maxWidth)
                : _inlineTitlePage(context, colors),
          ),
        );
        // Statusleiste nach der wirksamen Helligkeit: hell dunkle Symbole.
        final brightness = MediaQuery.platformBrightnessOf(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: page,
        );
      },
    );
  }

  /// Ob der Titel in der Leiste in eine Zeile passt.
  bool _fitsOneLine(BuildContext context, double width) {
    final room =
        width - 2 * _titleEdge - MediaQuery.paddingOf(context).horizontal;
    final painter = TextPainter(
      text: TextSpan(text: widget.title, style: GainerTypography.display),
      textScaler: TextScaler.linear(_titleScale(context)),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= room;
    painter.dispose();
    return fits;
  }

  /// Zurück sieht überall gleich aus: Werkzeugtaste wie die übrigen
  /// Toolbar-Aktionen statt des blanken Systempfeils. Modale Vollbilder
  /// schließen mit X.
  Widget? _leading(BuildContext context) {
    final back = widget.leading ?? _back(context);
    if (back == null) return null;
    return GainerToolbarLeadingSlot(link: _toolbarLink, child: back);
  }

  Widget? _back(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null || !route.canPop || !route.impliesAppBarDismissal) {
      return null;
    }
    final modal = route is PageRoute && route.fullscreenDialog;
    return GainerToolbarButton(
      icon: modal ? CupertinoIcons.xmark : CupertinoIcons.chevron_left,
      semanticLabel: modal ? 'Schließen' : 'Zurück',
      onPressed: () => Navigator.of(context).maybePop(),
    );
  }

  Widget? _trailing() {
    final trailing = widget.trailing;
    if (trailing.isEmpty) return null;
    return GainerToolbarTrailingSlot(
      link: _toolbarLink,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < trailing.length; i++) ...[
            if (i > 0) const SizedBox(width: GainerSpacing.xs),
            trailing[i],
          ],
        ],
      ),
    );
  }

  /// Kompakter Titel der Kopfzeile; erscheint, während der große ausblendet.
  /// Im Querformat zeigt die Leiste keinen großen Titel; dort steht der
  /// kompakte Titel immer da.
  Widget _compactTitle({bool always = false}) {
    if (!widget.collapsedTitle) return const SizedBox.shrink();
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(widget.title, maxLines: 1),
    );
    if (always) return title;
    return _Faded(opacity: _titleOpacity, inverted: true, child: title);
  }

  List<Widget> _content() => [
    if (widget.onRefresh case final refresh?)
      CupertinoSliverRefreshControl(onRefresh: refresh),
  ];

  Widget _list() => SliverPadding(
    padding: const EdgeInsets.fromLTRB(
      GainerSpacing.m,
      GainerSpacing.xs,
      GainerSpacing.m,
      GainerSpacing.l,
    ),
    sliver: SliverList(delegate: SliverChildListDelegate(widget.children)),
  );

  /// Titel im großen Titel der Navigationsleiste (passt in eine Zeile).
  Widget _inlineTitlePage(BuildContext context, GainerColors colors) {
    final leading = _leading(context);
    return CupertinoPageScaffold(
      backgroundColor: colors.background,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            backgroundColor: colors.background,
            largeTitle: Padding(
              padding: const EdgeInsetsDirectional.only(end: _titleEdge),
              child: _Faded(
                opacity: _titleOpacity,
                child: Text(widget.title, maxLines: 1),
              ),
            ),
            automaticallyImplyLeading: false,
            middle: _compactTitle(
              always: MediaQuery.orientationOf(context) != Orientation.portrait,
            ),
            leading: leading,
            trailing: _trailing(),
          ),
          ..._content(),
          _list(),
        ],
      ),
    );
  }

  /// Titel als erster Eintrag der Liste (Kennung oder Umbruch); die
  /// Kopfzeile bleibt stehen.
  Widget _listTitlePage(
    BuildContext context,
    GainerColors colors,
    double width,
  ) {
    return CupertinoPageScaffold(
      backgroundColor: colors.background,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: colors.background,
        automaticallyImplyLeading: false,
        automaticallyImplyMiddle: false,
        leading: _leading(context),
        middle: _compactTitle(),
        trailing: _trailing(),
      ),
      child: CustomScrollView(
        slivers: [
          // Das Aktualisieren steht zuerst: Nur der erste Eintrag sieht das
          // Überziehen am Listenanfang.
          ..._content(),
          SliverToBoxAdapter(
            child: _ListTitle(
              key: _blockKey,
              title: widget.title,
              eyebrow: widget.eyebrow,
              width: width,
              titleKey: _titleKey,
              eyebrowKey: _eyebrowKey,
              titleOpacity: _titleOpacity,
              eyebrowOpacity: _eyebrowOpacity,
            ),
          ),
          _list(),
        ],
      ),
    );
  }
}

/// Großer Titel am Listenanfang: Kennung 9 pt unter der Kopfzeile, darunter
/// der Titel in `display`, der an Leerzeichen und Bindestrichen umbricht.
class _ListTitle extends StatelessWidget {
  const _ListTitle({
    required this.title,
    super.key,
    required this.eyebrow,
    required this.width,
    required this.titleKey,
    required this.eyebrowKey,
    required this.titleOpacity,
    required this.eyebrowOpacity,
  });

  final String title;
  final String? eyebrow;
  final double width;
  final GlobalKey titleKey;
  final GlobalKey eyebrowKey;
  final ValueNotifier<double> titleOpacity;
  final ValueNotifier<double> eyebrowOpacity;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final eyebrow = this.eyebrow;
    final scale = _titleScale(context);
    final room =
        width - 2 * _titleEdge - MediaQuery.paddingOf(context).horizontal;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        _titleEdge,
        // Ohne Kennung steht der Titel wie im großen Titel der Leiste.
        eyebrow == null ? _restingTitleTop(scale) : _eyebrowTop,
        _titleEdge,
        _titleBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eyebrow != null) ...[
            _Faded(
              opacity: eyebrowOpacity,
              child: KeyedSubtree(
                key: eyebrowKey,
                // Kicker über dem Titel (R5 D.3). Ein zu langer Text fällt
                // auf Geist zurück, statt im Debug-Build am Assert zu
                // scheitern.
                child: gainerPanelKennung(context, eyebrow, kicker: true),
              ),
            ),
            const SizedBox(height: _eyebrowGap),
          ],
          _Faded(
            opacity: titleOpacity,
            child: Semantics(
              header: true,
              child: Text(
                title,
                key: titleKey,
                style: GainerTypography.display.copyWith(
                  color: colors.primaryText,
                ),
                textScaler: TextScaler.linear(
                  scale * _longestWordFit(context, scale, room),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Faktor, mit dem das längste Wort in [room] passt (höchstens 1). Flutter
  /// trennt keine Silben; ein zu langes Wort bräche sonst mitten im Wort um.
  double _longestWordFit(BuildContext context, double scale, double room) {
    var widest = 0.0;
    for (final word in RegExp(r'[^\s-]+-?').allMatches(title)) {
      final painter = TextPainter(
        text: TextSpan(text: word.group(0), style: GainerTypography.display),
        textScaler: TextScaler.linear(scale),
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    if (widest <= room || widest == 0) return 1;
    return room / widest;
  }
}

/// Deckkraft aus [opacity]; [inverted] nimmt den Rest (kompakter Titel).
/// Ganz ausgeblendet fällt das Element aus der Semantik.
class _Faded extends StatelessWidget {
  const _Faded({
    required this.opacity,
    required this.child,
    this.inverted = false,
  });

  final ValueNotifier<double> opacity;
  final Widget child;
  final bool inverted;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: opacity,
    child: child,
    builder: (context, value, child) =>
        Opacity(opacity: inverted ? 1 - value : value, child: child),
  );
}
