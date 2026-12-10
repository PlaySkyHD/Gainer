import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/sharing/share_link_repository.dart';
import '../../../domain/models/sharing/share_link.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'share_link_feature.dart';

/// Texte der Verwaltung „Geteilte Links“.
abstract final class ShareLinksTexts {
  static const title = 'Geteilte Links';
  static const emptyTitle = 'Noch keine geteilten Links.';
  static const emptyHint =
      'Teile ein Training oder einen Tag über ‚Weitere Aktionen‘.';
  static const offline = 'Geteilte Links sind ohne Verbindung nicht verfügbar.';
  static const loadFailed = 'Geteilte Links konnten nicht geladen werden.';
  static const retry = 'Erneut versuchen';
  static const end = 'Beenden';
  static const endLink = 'Link beenden';
  static const confirmTitle = 'Link beenden?';
  static const confirmMessage =
      'Wer den Link öffnet, sieht danach nur ‚Link nicht mehr gültig‘.';
  static const ended = 'Link beendet';
  static const endFailed = 'Der Link konnte nicht beendet werden.';
  static const endOffline = 'Ohne Verbindung nicht möglich.';
}

/// Fragt vor dem Beenden nach; „Beenden“ ist destruktiv.
Future<bool> confirmEndShareLink(BuildContext context) => confirmGainerDelete(
  context,
  title: ShareLinksTexts.confirmTitle,
  message: ShareLinksTexts.confirmMessage,
  deleteLabel: ShareLinksTexts.end,
);

/// „bis 9. Jan.“ bzw. „bis beendet“.
String shareLinkUntil(ShareLinkSummary link, DateTime now) =>
    switch (link.expiresAt) {
      final expires? => 'bis ${formatGermanDate(expires, today: now)}',
      null => 'bis beendet',
    };

/// Aktive Teilen-Links unter „Mehr“ › „Daten & Sync“: neueste zuerst,
/// Wischen nach links beendet, Antippen zeigt die Details. Die Adresse zeigt
/// Gainer nicht erneut.
class ShareLinksScreen extends StatefulWidget {
  const ShareLinksScreen({required this.feature, super.key});

  final ShareLinkFeature feature;

  @override
  State<ShareLinksScreen> createState() => _ShareLinksScreenState();
}

class _ShareLinksScreenState extends State<ShareLinksScreen> {
  List<ShareLinkSummary> _links = const [];
  bool _loading = true;
  ShareLinkFailure? _loadFailure;
  bool _busy = false;
  String? _error;

  /// Zählt jedes Beenden. Die Wisch-Zeilen tragen ihn im Schlüssel: Kommt
  /// ein Link nach einem Fehler zurück, entsteht eine neue Zeile statt der
  /// schon weggewischten.
  int _endings = 0;

  ShareLinkRepository get _repository => widget.feature.repository;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [quiet] lädt nach, ohne die Liste durch den Ladeindikator zu ersetzen.
  Future<void> _load({bool quiet = false}) async {
    setState(() {
      if (!quiet) _loading = true;
      _loadFailure = null;
    });
    try {
      final links = await _repository.list();
      if (mounted) setState(() => _links = links);
    } on ShareLinkException catch (error) {
      if (mounted) setState(() => _loadFailure = error.failure);
    } catch (_) {
      if (mounted) setState(() => _loadFailure = ShareLinkFailure.failed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    await _load(quiet: true);
  }

  Future<void> _openDetail(ShareLinkSummary link) async {
    final end = await showGainerSheet<bool>(
      context: context,
      builder: (_) =>
          ShareLinkDetailSheet(link: link, now: widget.feature.clock()),
    );
    if (end == true && mounted && !_busy) await _end(link);
  }

  /// Nimmt den Link sofort aus der Liste; scheitert das Beenden, lädt die
  /// Liste neu und nennt den Grund.
  Future<void> _end(ShareLinkSummary link) async {
    setState(() {
      _busy = true;
      _error = null;
      _endings++;
      _links = [
        for (final item in _links)
          if (item.id != link.id) item,
      ];
    });
    String? error;
    try {
      await _repository.revoke(link.id);
    } on ShareLinkException catch (failure) {
      error = failure.failure == ShareLinkFailure.offline
          ? ShareLinksTexts.endOffline
          : ShareLinksTexts.endFailed;
    } catch (_) {
      error = ShareLinksTexts.endFailed;
    }
    if (!mounted) return;
    if (error == null) {
      unawaited(
        showGainerConfirmation(
          context,
          ShareLinksTexts.ended,
          kind: GainerConfirmationKind.deleted,
        ),
      );
      setState(() => _busy = false);
      return;
    }
    setState(() => _error = error);
    await _load(quiet: true);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: ShareLinksTexts.title,
      onRefresh: _repository.online ? _refresh : null,
      children: [
        _section(),
        if (_error case final message?)
          GainerErrorText(
            message,
            key: const ValueKey('share-links-error'),
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
      ],
    );
  }

  Widget _section() {
    if (_loading) {
      return const GainerGroupedSection(
        children: [
          Padding(
            padding: EdgeInsets.all(GainerSpacing.l),
            child: Center(child: CupertinoActivityIndicator()),
          ),
        ],
      );
    }
    if (_loadFailure case final failure?) return _failureSection(failure);
    if (_links.isEmpty) return _emptySection();
    return GainerGroupedSection(
      children: [for (final link in _links) _row(link)],
    );
  }

  Widget _failureSection(ShareLinkFailure failure) {
    final offline = failure == ShareLinkFailure.offline;
    return GainerGroupedSection(
      key: const ValueKey('share-links-load-failed'),
      footer: offline ? ShareLinksTexts.offline : ShareLinksTexts.loadFailed,
      children: [
        GainerListRow(
          key: const ValueKey('share-links-retry'),
          title: ShareLinksTexts.retry,
          leadingIcon: CupertinoIcons.arrow_clockwise,
          // Ohne Verbindung des Kontos hilft es nicht; die Fußnote nennt
          // den Grund.
          enabled: _repository.online,
          onTap: _load,
        ),
      ],
    );
  }

  Widget _emptySection() => const GainerGroupedSection(
    key: ValueKey('share-links-empty'),
    children: [
      GainerListRow(
        title: ShareLinksTexts.emptyTitle,
        subtitle: ShareLinksTexts.emptyHint,
        leadingIcon: CupertinoIcons.link,
      ),
    ],
  );

  Widget _row(ShareLinkSummary link) {
    final row = GainerListRow(
      key: ValueKey('share-link-row-${link.id}'),
      title: link.title,
      subtitle:
          '${link.kind.label} · '
          '${shareLinkUntil(link, widget.feature.clock())}',
      showChevron: true,
      onTap: _busy ? null : () => _openDetail(link),
    );
    // Während ein Beenden läuft, lässt sich nichts weiter beenden.
    if (_busy) return row;
    return GainerSwipeToDelete(
      dismissKey: ValueKey('share-link-${link.id}-$_endings'),
      label: ShareLinksTexts.end,
      confirm: () => confirmEndShareLink(context),
      onDeleted: () => _end(link),
      child: row,
    );
  }
}

/// Details eines Links: Inhalte, Erstellt, Gültig bis und „Link beenden“.
/// Liefert `true`, wenn der Nutzer das Beenden bestätigt hat.
class ShareLinkDetailSheet extends StatelessWidget {
  const ShareLinkDetailSheet({
    required this.link,
    required this.now,
    super.key,
  });

  final ShareLinkSummary link;
  final DateTime now;

  Future<void> _end(BuildContext context) async {
    if (!await confirmEndShareLink(context)) return;
    if (context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final expires = link.expiresAt;
    final name = link.displayName;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerSheetHeader(title: link.title),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              GainerSpacing.m,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GainerGroupedSection(
                  children: [
                    GainerListRow(
                      key: const ValueKey('share-link-detail-contents'),
                      title: 'Inhalte',
                      subtitle: link.contents.describe(link.kind),
                    ),
                    if (name != null)
                      GainerListRow(title: 'Anzeigename', value: name),
                    GainerListRow(
                      key: const ValueKey('share-link-detail-created'),
                      title: 'Erstellt',
                      value: formatGermanDateTime(link.createdAt, today: now),
                    ),
                    GainerListRow(
                      key: const ValueKey('share-link-detail-expires'),
                      title: 'Gültig bis',
                      value: expires == null
                          ? 'du ihn beendest'
                          : formatGermanDate(expires, today: now),
                    ),
                  ],
                ),
                const SizedBox(height: GainerSpacing.l),
                GainerGroupedSection(
                  children: [
                    GainerListRow(
                      key: const ValueKey('share-link-detail-end'),
                      title: ShareLinksTexts.endLink,
                      leadingIcon: CupertinoIcons.xmark_circle,
                      isDestructive: true,
                      onTap: () => _end(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
