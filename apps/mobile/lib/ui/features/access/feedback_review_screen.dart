import 'package:flutter/cupertino.dart';

import '../../../data/models/api/feedback_api_models.dart';
import '../../../data/repositories/feedback/feedback_review_repository.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/feedback/feedback.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'feedback_detail_screen.dart';

const feedbackEmptyMessage = 'Kein Feedback in diesem Status';
const feedbackUnitBadge = 'kg/kcal';
const feedbackLoadError =
    'Feedback konnte nicht geladen werden. Prüfe deine Verbindung und Rolle.';

/// Feedback aller Konten für Admins der Kontoverwaltung, nach Status
/// „Neu“, „Angeschaut“ und „Erledigt“.
class FeedbackReviewScreen extends StatefulWidget {
  const FeedbackReviewScreen({
    required this.repository,
    required this.externalUrls,
    super.key,
  });

  final FeedbackReviewRepository repository;
  final ExternalUrlPlatform externalUrls;

  @override
  State<FeedbackReviewScreen> createState() => _FeedbackReviewScreenState();
}

class _FeedbackReviewScreenState extends State<FeedbackReviewScreen> {
  FeedbackListFilter _filter = FeedbackListFilter.newEntries;
  List<ApiFeedbackSummary> _items = const [];
  int? _newCount;
  bool _loading = true;
  bool _failed = false;

  /// Zählt Anfragen, damit eine langsame alte Antwort keine neuere
  /// überschreibt.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final list = await widget.repository.list(_filter);
      if (!mounted || request != _request) return;
      setState(() {
        _items = list.items;
        _newCount = list.newCount;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _items = const [];
        _failed = true;
      });
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _select(FeedbackListFilter filter) {
    if (filter == _filter) return;
    setState(() => _filter = filter);
    _load();
  }

  Future<void> _open(ApiFeedbackSummary item) async {
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => FeedbackDetailScreen(
          id: item.id,
          repository: widget.repository,
          externalUrls: widget.externalUrls,
        ),
      ),
    );
    if (mounted) await _load();
  }

  String _segmentLabel(FeedbackListFilter filter) =>
      switch ((filter, _newCount)) {
        (FeedbackListFilter.newEntries, final count?) => 'Neu $count',
        _ => filter.label,
      };

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: 'Feedback',
      onRefresh: _load,
      children: [
        GainerSegmentedControl<FeedbackListFilter>(
          key: const ValueKey('feedback-filter'),
          semanticsGroupLabel: 'Status',
          options: {
            for (final filter in FeedbackListFilter.values)
              filter: _segmentLabel(filter),
          },
          value: _filter,
          onChanged: _select,
        ),
        const SizedBox(height: GainerSpacing.l),
        ..._content(),
      ],
    );
  }

  List<Widget> _content() {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CupertinoActivityIndicator()),
        ),
      ];
    }
    if (_failed) {
      return [
        const GainerErrorText(feedbackLoadError, haptic: false),
        const SizedBox(height: GainerSpacing.s),
        GainerGroupedSection(
          children: [
            GainerListRow(
              title: 'Erneut versuchen',
              leadingIcon: CupertinoIcons.arrow_clockwise,
              onTap: _load,
            ),
          ],
        ),
      ];
    }
    if (_items.isEmpty) {
      return [const _EmptyState()];
    }
    return [
      GainerGroupedSection(
        children: [
          for (final item in _items)
            FeedbackSummaryRow(
              key: ValueKey('feedback-${item.id}'),
              item: item,
              onTap: () => _open(item),
            ),
        ],
      ),
    ];
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: GainerSpacing.l),
      child: Text(
        feedbackEmptyMessage,
        textAlign: TextAlign.center,
        style: GainerTypography.body.copyWith(color: colors.secondaryText),
      ),
    );
  }
}

/// „Bereich · Quelle/Client · Datum“; fehlende Teile entfallen.
String feedbackMeta(ApiFeedbackSummary item) => [
  ?item.area,
  feedbackOrigin(item.source, item.client),
  formatGermanDateTime(item.createdAt),
].join(' · ');

/// „App/1.4.0 (212)“ oder „Verbundene App/Claude“; ohne Client nur die
/// Quelle.
String feedbackOrigin(FeedbackSource source, String? client) =>
    client == null ? source.label : '${source.label}/$client';

/// Zeile der Feedback-Liste: Art als Text-Badge, Metadaten, E-Mail, zwei
/// Zeilen Vorschau und „kg/kcal“, wenn der Text Zahlen mit Einheit enthält.
class FeedbackSummaryRow extends StatelessWidget {
  const FeedbackSummaryRow({
    required this.item,
    required this.onTap,
    super.key,
  });

  final ApiFeedbackSummary item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final hasUnits = findUnitValues(item.preview).isNotEmpty;
    final secondary = GainerTypography.footnote.copyWith(
      color: colors.secondaryText,
    );
    return GainerPressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: GainerSpacing.s,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: GainerSpacing.xs,
              runSpacing: GainerSpacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FeedbackBadge(label: item.category.label),
                if (hasUnits)
                  const FeedbackBadge(label: feedbackUnitBadge, warning: true),
                Text(feedbackMeta(item), style: secondary),
              ],
            ),
            const SizedBox(height: GainerSpacing.xxs),
            Text(item.email, style: secondary),
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              item.preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GainerTypography.body.copyWith(color: colors.primaryText),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kleines Etikett mit Text; die Bedeutung trägt der Text, nicht die Farbe.
class FeedbackBadge extends StatelessWidget {
  const FeedbackBadge({required this.label, this.warning = false, super.key});

  final String label;

  /// Hinweis auf Gesundheitswerte im Text, in Warnfarbe.
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final color = warning ? colors.warning : colors.primaryText;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.xs,
          vertical: 1,
        ),
        child: Text(
          label,
          style: GainerTypography.footnote.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
