import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/models/api/feedback_api_models.dart';
import '../../../data/repositories/feedback/feedback_review_repository.dart';
import '../../../data/services/api/api_client.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/feedback/feedback.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'feedback_review_screen.dart';

const feedbackUnitHint = 'Markierte Werte vor der Übernahme entfernen.';
const feedbackAdoptLabel = 'Als GitHub-Issue übernehmen';
const feedbackDiscardLabel = 'Verwerfen';

/// Detail eines Feedbacks mit vollem Text. Zahlen mit Einheit sind markiert;
/// neue und angeschaute Einträge lassen sich nach GitHub übernehmen oder
/// verwerfen.
class FeedbackDetailScreen extends StatefulWidget {
  const FeedbackDetailScreen({
    required this.id,
    required this.repository,
    required this.externalUrls,
    super.key,
  });

  final String id;
  final FeedbackReviewRepository repository;
  final ExternalUrlPlatform externalUrls;

  @override
  State<FeedbackDetailScreen> createState() => _FeedbackDetailScreenState();
}

class _FeedbackDetailScreenState extends State<FeedbackDetailScreen> {
  ApiFeedbackDetail? _detail;
  bool _loading = true;
  bool _loadFailed = false;

  /// Sperrt beide Aktionen, solange eine läuft.
  bool _busy = false;
  String? _error;
  int _errorCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final detail = await widget.repository.detail(widget.id);
      if (mounted) setState(() => _detail = detail);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fail(String message) => setState(() {
    _error = message;
    _errorCount++;
  });

  Future<void> _adopt(ApiFeedbackDetail detail) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      try {
        await widget.externalUrls.openExternalUrl(
          buildGitHubIssueUrl(
            category: detail.category,
            source: detail.source,
            text: detail.text,
            area: detail.area,
            client: detail.client,
          ),
        );
      } catch (_) {
        if (mounted) _fail('GitHub konnte nicht geöffnet werden.');
        return;
      }
      await _setStatus(
        detail,
        FeedbackStatus.adopted,
        'Als übernommen markiert',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discard(ApiFeedbackDetail detail) async {
    if (_busy) return;
    final confirmed = await confirmGainerDelete(
      context,
      title: 'Feedback verwerfen?',
      message: 'Es wird nicht übernommen und nach 30 Tagen gelöscht. Das lässt sich nicht rückgängig machen.',
      deleteLabel: feedbackDiscardLabel,
    );
    if (!confirmed || !mounted || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _setStatus(detail, FeedbackStatus.discarded, 'Feedback verworfen');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(
    ApiFeedbackDetail detail,
    FeedbackStatus status,
    String confirmation,
  ) async {
    try {
      await widget.repository.setStatus(detail.id, status);
      if (!mounted) return;
      setState(() => _detail = detail.withStatus(status));
      unawaited(showGainerConfirmation(context, confirmation));
    } catch (error) {
      if (!mounted) return;
      _fail(_statusMessageFor(error));
      // Ein anderer Admin war schneller: aktuellen Stand zeigen.
      if (error is ApiException && error.statusCode == 409) await _load();
    }
  }

  static String _statusMessageFor(Object error) {
    if (error is! ApiException) return 'Status konnte nicht geändert werden.';
    return switch (error) {
      ApiException(code: 'network_error') =>
        'Online erforderlich. Prüfe deine Verbindung.',
      ApiException(statusCode: 409) => 'Dieses Feedback ist schon erledigt.',
      ApiException(statusCode: 404) => 'Dieses Feedback gibt es nicht mehr.',
      _ => 'Status konnte nicht geändert werden.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(title: 'Feedback', children: _children());
  }

  List<Widget> _children() {
    final detail = _detail;
    if (detail != null) return _detailChildren(detail);
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CupertinoActivityIndicator()),
        ),
      ];
    }
    return [
      if (_loadFailed) const GainerErrorText(feedbackLoadError, haptic: false),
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

  List<Widget> _detailChildren(ApiFeedbackDetail detail) {
    final units = findUnitValues(detail.text);
    return [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FeedbackBadge(label: detail.category.label),
      ),
      const SizedBox(height: GainerSpacing.s),
      GainerGroupedSection(
        children: [
          _InfoRow(title: 'Bereich', value: detail.area ?? '–'),
          _InfoRow(title: 'Quelle', value: detail.source.label),
          _InfoRow(title: 'Client', value: detail.client ?? '–'),
          _InfoRow(title: 'E-Mail', value: detail.email),
          _InfoRow(
            title: 'Eingang',
            value: formatGermanDateTime(detail.createdAt, relative: false),
          ),
          _InfoRow(title: 'Status', value: detail.status.label),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Text',
        footer: units.isEmpty ? null : feedbackUnitHint,
        children: [_HighlightedText(text: detail.text, ranges: units)],
      ),
      if (detail.status.isOpen) ...[
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('feedback-adopt'),
              title: feedbackAdoptLabel,
              leadingIcon: CupertinoIcons.arrow_up_right_square,
              isAction: true,
              enabled: !_busy,
              onTap: () => _adopt(detail),
            ),
            GainerListRow(
              key: const ValueKey('feedback-discard'),
              title: feedbackDiscardLabel,
              leadingIcon: CupertinoIcons.trash,
              isDestructive: true,
              enabled: !_busy,
              onTap: () => _discard(detail),
            ),
          ],
        ),
      ],
      if (_error case final message?)
        GainerErrorText(
          message,
          occurrence: _errorCount,
          padding: const EdgeInsets.only(top: GainerSpacing.s),
        ),
    ];
  }
}

/// Beschriftete Angabe; bei großer Schrift steht der Wert unter dem Titel.
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: GainerSpacing.s,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: GainerSpacing.s,
          runSpacing: GainerSpacing.xxs,
          children: [
            Text(
              title,
              style: GainerTypography.body.copyWith(color: colors.primaryText),
            ),
            Text(
              value,
              style: GainerTypography.body.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Voller Text; Zahlen mit Einheit stehen fett und unterstrichen in
/// Warnfarbe, damit sie nicht nur an der Farbe erkennbar sind.
class _HighlightedText extends StatelessWidget {
  const _HighlightedText({required this.text, required this.ranges});

  final String text;
  final List<UnitValueRange> ranges;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final base = GainerTypography.body.copyWith(color: colors.primaryText);
    final marked = base.copyWith(
      color: colors.warning,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: colors.warning,
    );
    final spans = <TextSpan>[];
    var position = 0;
    for (final range in ranges) {
      if (range.start > position) {
        spans.add(TextSpan(text: text.substring(position, range.start)));
      }
      spans.add(
        TextSpan(text: text.substring(range.start, range.end), style: marked),
      );
      position = range.end;
    }
    if (position < text.length) {
      spans.add(TextSpan(text: text.substring(position)));
    }
    return Padding(
      padding: const EdgeInsets.all(GainerSpacing.m),
      child: Text.rich(
        TextSpan(style: base, children: spans),
        key: const ValueKey('feedback-text'),
      ),
    );
  }
}
