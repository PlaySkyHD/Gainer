import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/sync/sync_repository.dart';
import '../../../data/repositories/sync/sync_status.dart';
import '../components/components.dart';
import '../theme.dart';
import 'sync_now_section.dart';

/// Legt über alle Tabs einen Hinweis, solange dieses iPhone nicht das
/// Schreibgerät ist, mit „Übernehmen“ im gleichen Ablauf wie unter Mehr.
/// Abgelehnte Änderungen zeigt er ebenfalls, damit sie nicht unbemerkt
/// fehlen. Der Inhalt behält seine Safe-Area; sie wandert nur unter den
/// Hinweis.
class SyncStatusBanner extends StatefulWidget {
  const SyncStatusBanner({
    required this.status,
    required this.synchronize,
    required this.child,
    this.onOpenConflicts,
    super.key,
  });

  final ValueListenable<SyncStatus> status;
  final Future<SyncRunReport> Function({bool takeOverWriting}) synchronize;
  final Widget child;

  /// Öffnet „Sync & Gerät“ mit den Konflikten; ohne Wert kein Konflikthinweis.
  final VoidCallback? onOpenConflicts;

  @override
  State<SyncStatusBanner> createState() => _SyncStatusBannerState();
}

class _SyncStatusBannerState extends State<SyncStatusBanner> {
  bool _busy = false;

  Future<void> _takeOver() async {
    if (!await confirmTakeOverWriting(context) || !mounted) return;
    setState(() => _busy = true);
    String? problem;
    var becameWriter = false;
    var confirmation = 'Dieses iPhone ist jetzt dein Schreibgerät.';
    try {
      final report = await widget.synchronize(takeOverWriting: true);
      problem = takeOverProblemMessage(report.state);
      // Wie unter Mehr: Schreibgerät, aber die Änderungen folgen erst.
      if (report.state == SyncRunState.retryPending) {
        confirmation = syncRunMessage(report.state, takeOverWriting: true);
      }
      becameWriter =
          problem == null && report.state != SyncRunState.upgradeRequired;
    } catch (error) {
      problem = syncFailureMessage(error);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (becameWriter) {
      // Der Hinweis verschwindet; die Bestätigung sagt, warum.
      await showGainerConfirmation(context, confirmation);
    } else if (problem != null) {
      await showGainerStackedDialog<bool>(
        context: context,
        title: 'Übernehmen nicht möglich',
        message: problem,
        actions: const [GainerDialogAction(label: 'OK', value: true)],
      );
    }
  }

  /// Ein nötiges Update geht vor, dann der Schreibgerät-Hinweis, zuletzt
  /// die abgelehnten Änderungen.
  Widget _card(SyncStatus status, VoidCallback? openConflicts) {
    if (status.upgradeRequired) return const _UpgradeCard();
    if (!status.isWriter) {
      return _BannerCard(busy: _busy, onTakeOver: _takeOver);
    }
    return _ConflictCard(count: status.conflictCount, onOpen: openConflicts!);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SyncStatus>(
      valueListenable: widget.status,
      builder: (context, status, child) {
        final media = MediaQuery.of(context);
        // Ein nötiges Update geht vor: Ohne es synchronisiert nichts mehr.
        final openConflicts = widget.onOpenConflicts;
        final showConflicts = openConflicts != null && status.conflictCount > 0;
        final showBanner =
            status.upgradeRequired || !status.isWriter || showConflicts;
        // Gleicher Aufbau mit und ohne Hinweis, damit die Tabs ihren Zustand
        // (Navigation, Scrollposition) behalten.
        return Column(
          children: [
            if (showBanner)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  GainerSpacing.m,
                  media.padding.top + GainerSpacing.xs,
                  GainerSpacing.m,
                  GainerSpacing.xs,
                ),
                child: _card(status, openConflicts),
              )
            else
              const SizedBox.shrink(),
            Expanded(
              child: MediaQuery(
                data: showBanner ? media.removePadding(removeTop: true) : media,
                child: child!,
              ),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

/// Hinweis für Admins der Kontoverwaltung über den Tabs, solange Konten auf
/// ihre Löschung warten. „Ansehen“ öffnet die Kontoverwaltung. Bei 0 bleibt
/// der Aufbau gleich, damit die Tabs ihren Zustand behalten.
class DeletionRequestsBanner extends StatelessWidget {
  const DeletionRequestsBanner({
    required this.count,
    required this.onOpen,
    required this.child,
    super.key,
  });

  final ValueListenable<int> count;
  final VoidCallback onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: count,
      builder: (context, count, child) {
        final media = MediaQuery.of(context);
        final show = count > 0;
        return Column(
          children: [
            if (show)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  GainerSpacing.m,
                  media.padding.top + GainerSpacing.xs,
                  GainerSpacing.m,
                  GainerSpacing.xs,
                ),
                child: _WarningActionCard(
                  key: const ValueKey('deletion-requests-banner'),
                  title: deletionRequestsTitle(count),
                  subtitle: 'Lösche sie in der Kontoverwaltung.',
                  liveRegion: true,
                  button: GainerPillButton(
                    key: const ValueKey('deletion-requests-open'),
                    label: 'Ansehen',
                    variant: GainerPillVariant.tonal,
                    onPressed: onOpen,
                  ),
                ),
              )
            else
              const SizedBox.shrink(),
            Expanded(
              child: MediaQuery(
                data: show ? media.removePadding(removeTop: true) : media,
                child: child!,
              ),
            ),
          ],
        );
      },
      child: child,
    );
  }
}

/// „1 Konto wartet auf Löschung“, „3 Konten warten auf Löschung“.
String deletionRequestsTitle(int count) => count == 1
    ? '1 Konto wartet auf Löschung'
    : '$count Konten warten auf Löschung';

/// Der Server hat Daten, die diese App-Version nicht kennt. Lokale Änderungen
/// bleiben gespeichert; nach dem Update geht der Sync weiter.
class _UpgradeCard extends StatelessWidget {
  const _UpgradeCard();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      container: true,
      liveRegion: true,
      child: GainerCard(
        key: const ValueKey('sync-upgrade-banner'),
        padding: const EdgeInsets.all(GainerSpacing.s),
        child: Row(
          children: [
            const _WarningGlyph(),
            const SizedBox(width: GainerSpacing.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bitte App aktualisieren',
                    style: GainerTypography.cardTitle.copyWith(
                      color: colors.primaryText,
                    ),
                  ),
                  const SizedBox(height: GainerSpacing.xxs),
                  Text(
                    'Neue Daten brauchen eine neuere Version. Lokale '
                    'Änderungen bleiben gespeichert.',
                    style: GainerTypography.label.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Der Server hat Änderungen abgelehnt; bis zur Auflösung fehlen sie dort.
class _ConflictCard extends StatelessWidget {
  const _ConflictCard({required this.count, required this.onOpen});

  final int count;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => _WarningActionCard(
    key: const ValueKey('sync-conflict-banner'),
    title: count == 1
        ? '1 Änderung nicht gespeichert'
        : '$count Änderungen nicht gespeichert',
    subtitle: 'Der Server hat sie abgelehnt.',
    liveRegion: true,
    button: GainerPillButton(
      label: 'Ansehen',
      variant: GainerPillVariant.tonal,
      onPressed: onOpen,
    ),
  );
}

/// Ein anderes Gerät schreibt; dieses kann das Schreiben übernehmen.
class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.busy, required this.onTakeOver});

  final bool busy;
  final VoidCallback onTakeOver;

  @override
  Widget build(BuildContext context) => _WarningActionCard(
    title: 'Dieses iPhone lädt nichts hoch',
    subtitle: 'Ein anderes Gerät schreibt.',
    button: GainerPillButton(
      key: const ValueKey('sync-banner-take-over'),
      label: 'Übernehmen',
      variant: GainerPillVariant.tonal,
      isLoading: busy,
      onPressed: onTakeOver,
    ),
  );
}

/// Breite je Textskalierung, ab der Text und Knopf eines Hinweises
/// nebeneinander passen.
const _sideBySideWidth = 300.0;

/// Hinweiskarte mit Warnsymbol, Titel, Untertitel und Knopf. Reicht die
/// Breite nicht für Text und Knopf nebeneinander (schmales Gerät oder große
/// Schrift), steht der Knopf unter dem Text, damit die Textspalte nicht zu
/// einem schmalen Streifen wird.
class _WarningActionCard extends StatelessWidget {
  const _WarningActionCard({
    required this.title,
    required this.subtitle,
    required this.button,
    this.liveRegion = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget button;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    const icon = _WarningGlyph();
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GainerTypography.cardTitle.copyWith(color: colors.primaryText),
        ),
        const SizedBox(height: GainerSpacing.xxs),
        Text(
          subtitle,
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
      ],
    );
    return Semantics(
      container: true,
      liveRegion: liveRegion,
      child: GainerCard(
        padding: const EdgeInsets.all(GainerSpacing.s),
        child: LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth < _sideBySideWidth * scale
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        icon,
                        const SizedBox(width: GainerSpacing.s),
                        Expanded(child: text),
                      ],
                    ),
                    const SizedBox(height: GainerSpacing.s),
                    button,
                  ],
                )
              : Row(
                  children: [
                    icon,
                    const SizedBox(width: GainerSpacing.s),
                    Expanded(child: text),
                    const SizedBox(width: GainerSpacing.s),
                    button,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Warnung als Dreieck in Warnfarbe (Spec 3.4), so groß wie ein SF Symbol
/// neben dem Titel; die Form unterscheidet sie auch ohne Farbe von Fehlern.
class _WarningGlyph extends StatelessWidget {
  const _WarningGlyph();

  @override
  Widget build(BuildContext context) => GainerGlyphIcon(
    GainerGlyph.warning,
    size: GainerDesign.glyph(context, 24),
    color: GainerDesign.colorsOf(context).warning,
  );
}
