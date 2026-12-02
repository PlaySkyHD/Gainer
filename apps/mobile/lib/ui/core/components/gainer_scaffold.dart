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

class _GainerScaffoldState extends State<GainerScaffold> {
  /// Die linke Aktion nimmt nur den Platz, den die rechten übrig lassen.
  final _toolbarLink = GainerToolbarLink();

  @override
  Widget build(BuildContext context) {
    final GainerScaffold(
      :title,
      :children,
      :leading,
      :trailing,
      :onRefresh,
      :eyebrow,
    ) = widget;
    final colors = GainerDesign.colorsOf(context);
    final theme = CupertinoTheme.of(context);
    // Zurück sieht überall gleich aus: Werkzeugtaste wie die übrigen
    // Toolbar-Aktionen statt des blanken Systempfeils.
    // Modale Vollbilder schließen mit X.
    final route = ModalRoute.of(context);
    final modal = route is PageRoute && route.fullscreenDialog;
    final back =
        leading ??
        (route != null && route.canPop && route.impliesAppBarDismissal
            ? GainerToolbarButton(
                icon: modal
                    ? CupertinoIcons.xmark
                    : CupertinoIcons.chevron_left,
                semanticLabel: modal ? 'Schließen' : 'Zurück',
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null);
    final brightness = MediaQuery.platformBrightnessOf(context);
    final scaffold = CupertinoTheme(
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
      child: CupertinoPageScaffold(
        backgroundColor: colors.background,
        child: CustomScrollView(
          slivers: [
            CupertinoSliverNavigationBar(
              backgroundColor: colors.background,
              // Bei sehr großer Schrift passt sich der Titel der Breite an,
              // statt abgeschnitten zu werden.
              largeTitle: Padding(
                padding: const EdgeInsetsDirectional.only(end: GainerSpacing.m),
                child: eyebrow == null
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(title, maxLines: 1),
                      )
                    : _TitleWithEyebrow(title: title, eyebrow: eyebrow),
              ),
              automaticallyImplyLeading: false,
              middle: widget.collapsedTitle ? null : const SizedBox.shrink(),
              leading: back == null
                  ? null
                  : GainerToolbarLeadingSlot(link: _toolbarLink, child: back),
              trailing: trailing.isEmpty
                  ? null
                  : GainerToolbarTrailingSlot(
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
                    ),
            ),
            if (onRefresh case final refresh?)
              CupertinoSliverRefreshControl(onRefresh: refresh),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                GainerSpacing.xs,
                GainerSpacing.m,
                GainerSpacing.l,
              ),
              sliver: SliverList(delegate: SliverChildListDelegate(children)),
            ),
          ],
        ),
      ),
    );
    // Statusleiste nach der wirksamen Helligkeit: hell dunkle Symbole.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: scaffold,
    );
  }
}

/// Höhe des großen Titels in der Navigationsleiste wie in
/// `CupertinoSliverNavigationBar`: 52 pt, mit der Schrift gedämpft
/// wachsend (Faktor 1/3), abzüglich 8 pt Rand unten.
double _largeTitleRoom(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(52) / 52;
  final damped = scale < 1 ? scale : 1 + (scale - 1) / 3;
  return 52 * damped - 8;
}

/// So weit rücken Kennung und Titel in den Rand unter dem großen Titel,
/// damit beide bei Textgröße 1 ungekürzt Platz haben (16 + 4 + 30 pt).
const double _eyebrowShift = 6;

/// Kennung über dem großen Titel. Beide stehen im Platz des großen Titels
/// und werden gemeinsam kleiner, wenn sie bei großer Schrift nicht passen.
class _TitleWithEyebrow extends StatelessWidget {
  const _TitleWithEyebrow({required this.title, required this.eyebrow});

  final String title;
  final String eyebrow;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: const Offset(0, _eyebrowShift),
      child: SizedBox(
        height: _largeTitleRoom(context) + _eyebrowShift,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.bottomStart,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Ein zu langer Text fällt wie ein Abschnittskopf auf Geist
              // zurück, statt im Debug-Build am Assert zu scheitern.
              gainerSectionTitle(context, eyebrow),
              // Abstand für die Umlautpunkte („Übersicht“) unter der Kennung.
              const SizedBox(height: 4),
              // Ohne die Zeilenhöhe des Titels passen beide in den Platz.
              Text(title, maxLines: 1, style: const TextStyle(height: 1)),
            ],
          ),
        ),
      ),
    );
  }
}
