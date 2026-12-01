import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_toolbar_button.dart';
import 'gainer_toolbar_slots.dart';

/// Seite mit großem Titel am Listenanfang, der beim Scrollen in eine kompakte Titelleiste übergeht.
class GainerScaffold extends StatefulWidget {
  const GainerScaffold({
    required this.title,
    required this.children,
    this.leading,
    this.trailing = const [],
    this.onRefresh,
    this.collapsedTitle = true,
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

  @override
  State<GainerScaffold> createState() => _GainerScaffoldState();
}

class _GainerScaffoldState extends State<GainerScaffold> {
  /// Die linke Aktion nimmt nur den Platz, den die rechten übrig lassen.
  final _toolbarLink = GainerToolbarLink();

  @override
  Widget build(BuildContext context) {
    final GainerScaffold(:title, :children, :leading, :trailing, :onRefresh) =
        widget;
    final colors = GainerDesign.colorsOf(context);
    final theme = CupertinoTheme.of(context);
    // Zurück sieht überall gleich aus: runder Knopf wie die übrigen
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
    return CupertinoTheme(
      data: theme.copyWith(
        textTheme: theme.textTheme.copyWith(
          navLargeTitleTextStyle: GainerTypography.largeTitle.copyWith(
            color: colors.primaryText,
          ),
          navTitleTextStyle: GainerTypography.title.copyWith(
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
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(title, maxLines: 1),
                ),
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
  }
}
