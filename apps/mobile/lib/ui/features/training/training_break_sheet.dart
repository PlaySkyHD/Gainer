import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_break.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'training_plans_view_model.dart';
import 'training_schedule_format.dart';

const _sheetPadding = EdgeInsets.fromLTRB(
  GainerSpacing.m,
  GainerSpacing.s,
  GainerSpacing.m,
  GainerSpacing.l,
);

/// Öffnet „Pause eintragen“ bzw. mit [existing] „Pause ändern“. Liefert true,
/// wenn eine Pause gespeichert oder gelöscht wurde.
Future<bool> showTrainingBreakSheet(
  BuildContext context, {
  required TrainingLogRepository repository,
  TrainingBreak? existing,
}) async {
  final changed = await showGainerSheet<bool>(
    context: context,
    builder: (_) =>
        TrainingBreakEditor(repository: repository, existing: existing),
  );
  return changed ?? false;
}

/// Öffnet die Liste „Pausen“. Änderungen darin gelten sofort; jede meldet
/// [onChanged].
Future<void> showTrainingBreaksSheet(
  BuildContext context, {
  required TrainingLogRepository repository,
  required VoidCallback onChanged,
}) => showGainerSheet<void>(
  context: context,
  heightFactor: 0.8,
  builder: (_) =>
      TrainingBreakList(repository: repository, onChanged: onChanged),
);

/// Rückfrage vor dem Löschen einer Pause.
Future<bool> _confirmDelete(BuildContext context) => confirmGainerDelete(
  context,
  title: 'Pause löschen?',
  message: 'Für diese Tage gilt wieder dein Rhythmus.',
);

const _deleteError = 'Die Pause konnte nicht gelöscht werden.';

/// Inhalt des Sheets für eine Pause: erster und letzter Tag, nie ein Grund.
class TrainingBreakEditor extends StatefulWidget {
  const TrainingBreakEditor({
    required this.repository,
    this.existing,
    super.key,
  });

  final TrainingLogRepository repository;

  /// Zu ändernde Pause; null trägt eine neue ein.
  final TrainingBreak? existing;

  @override
  State<TrainingBreakEditor> createState() => _TrainingBreakEditorState();
}

class _TrainingBreakEditorState extends State<TrainingBreakEditor> {
  late final LocalDay _today = widget.repository.schedule.today();
  late TrainingBreak _value =
      widget.existing ??
      TrainingBreak(
        from: _today,
        through: _today.addDays(suggestedTrainingBreakDays - 1),
      );
  bool _busy = false;
  String? _error;

  void _setFrom(DateTime picked) => setState(() {
    final from = LocalDay.of(picked);
    _value = TrainingBreak(
      from: from,
      // Ein Beginn nach dem Ende verschiebt die Pause mit gleicher Dauer.
      through: from.isAfter(_value.through)
          ? from.addDays(_value.days - 1)
          : _value.through,
    );
    _error = null;
  });

  void _setThrough(DateTime picked) => setState(() {
    _value = TrainingBreak(from: _value.from, through: LocalDay.of(picked));
    _error = null;
  });

  Future<void> _run(Future<void> Function() change, String fallback) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await change();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = planErrorMessage(error, fallback);
      });
    }
  }

  Future<void> _save() => _run(
    () => widget.repository.schedule.saveBreak(
      _value,
      replacing: widget.existing,
    ),
    'Die Pause konnte nicht gespeichert werden.',
  );

  Future<void> _delete(TrainingBreak existing) async {
    if (!await _confirmDelete(context) || !mounted) return;
    await _run(
      () => widget.repository.schedule.deleteBreak(existing),
      _deleteError,
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final invalid = validateTrainingBreak(_value, _today);
    final canSave = !_busy && invalid == null && _value != existing;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(
            title: existing == null ? 'Pause eintragen' : 'Pause ändern',
            leading: GainerToolbarButton(
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Schließen',
              onPressed: () => Navigator.of(context).pop(false),
            ),
            trailing: GainerPillButton(
              key: const ValueKey('training-break-save'),
              label: 'Sichern',
              isLoading: _busy,
              onPressed: canSave ? _save : null,
            ),
          ),
          Padding(
            padding: _sheetPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _period(invalid),
                if (_error case final message?)
                  GainerErrorText(
                    message,
                    padding: const EdgeInsets.fromLTRB(
                      GainerSpacing.m,
                      GainerSpacing.s,
                      GainerSpacing.m,
                      0,
                    ),
                  ),
                if (existing != null) ...[
                  const SizedBox(height: GainerSpacing.l),
                  _deleteSection(existing),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// „Von“ und „Bis“, darunter die Dauer oder warum der Zeitraum nicht geht.
  Widget _period(String? invalid) {
    final earliest = _today.addDays(-maxTrainingBreakDistanceDays);
    final from = _value.from;
    String format(DateTime date) =>
        scheduleDateLabel(LocalDay.of(date), today: _today);
    return GainerGroupedSection(
      footer: invalid ?? trainingBreakDays(_value),
      children: [
        GainerDateRow(
          key: const ValueKey('training-break-from'),
          title: 'Von',
          value: from.toDateTime(),
          format: format,
          minimum: (from.isBefore(earliest) ? from : earliest).toDateTime(),
          maximum: _today.addDays(maxTrainingBreakDistanceDays).toDateTime(),
          shortcuts: gainerDefaultShortcuts(today: _today.toDateTime()),
          onChanged: _busy ? null : _setFrom,
        ),
        GainerDateRow(
          key: const ValueKey('training-break-through'),
          title: 'Bis',
          value: _value.through.toDateTime(),
          format: format,
          minimum: from.toDateTime(),
          maximum: from.addDays(maxTrainingBreakDays - 1).toDateTime(),
          shortcuts: const [],
          onChanged: _busy ? null : _setThrough,
        ),
      ],
    );
  }

  Widget _deleteSection(TrainingBreak existing) => GainerGroupedSection(
    children: [
      GainerListRow(
        key: const ValueKey('training-break-delete'),
        title: 'Pause löschen',
        isDestructive: true,
        onTap: _busy ? null : () => _delete(existing),
      ),
    ],
  );
}

/// Inhalt des Sheets „Pausen“: alle Pausen, neueste zuerst.
class TrainingBreakList extends StatefulWidget {
  const TrainingBreakList({
    required this.repository,
    required this.onChanged,
    super.key,
  });

  final TrainingLogRepository repository;
  final VoidCallback onChanged;

  @override
  State<TrainingBreakList> createState() => _TrainingBreakListState();
}

class _TrainingBreakListState extends State<TrainingBreakList> {
  late LocalDay _today = widget.repository.schedule.today();

  /// Null, solange geladen wird.
  List<TrainingBreak>? _breaks;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final schedule = await widget.repository.schedule.read();
      if (!mounted) return;
      setState(() {
        _today = widget.repository.schedule.today();
        _breaks = [...?schedule?.continuity.breaks.reversed];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _breaks ??= const [];
        _error = 'Die Pausen konnten nicht geladen werden.';
      });
    }
  }

  Future<void> _reload() async {
    widget.onChanged();
    await _load();
  }

  Future<void> _open(TrainingBreak? existing) async {
    final changed = await showTrainingBreakSheet(
      context,
      repository: widget.repository,
      existing: existing,
    );
    if (!changed || !mounted) return;
    setState(() => _error = null);
    await _reload();
  }

  Future<void> _delete(TrainingBreak value) async {
    // Die Zeile ist schon weggewischt; ein Fehler bringt sie zurück.
    setState(() {
      _breaks = [...?_breaks]..remove(value);
      _error = null;
    });
    try {
      await widget.repository.schedule.deleteBreak(value);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = planErrorMessage(error, _deleteError));
    }
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GainerSheetHeader(
          title: 'Pausen',
          leading: GainerToolbarButton(
            icon: CupertinoIcons.xmark,
            semanticLabel: 'Schließen',
            onPressed: () => Navigator.of(context).pop(),
          ),
          trailing: GainerToolbarButton(
            key: const ValueKey('training-breaks-add'),
            icon: CupertinoIcons.add,
            semanticLabel: 'Pause eintragen',
            onPressed: () => _open(null),
          ),
        ),
        Expanded(
          child: switch (_breaks) {
            null => const Center(child: CupertinoActivityIndicator()),
            final breaks => ListView(
              padding: _sheetPadding,
              children: [
                if (_error case final message?)
                  GainerErrorText(
                    message,
                    padding: const EdgeInsets.only(bottom: GainerSpacing.s),
                  ),
                GainerGroupedSection(
                  footer:
                      'In einer Pause entfallen geplante Trainings und die '
                      'Erinnerung daran. Die Tage zählen ohne Training als '
                      'Ruhetage. Deine Wochenserie bleibt.',
                  children: [
                    if (breaks.isEmpty)
                      const GainerListRow(title: 'Noch keine Pause'),
                    for (final value in breaks) _row(value),
                  ],
                ),
              ],
            ),
          },
        ),
      ],
    );
  }

  Widget _row(TrainingBreak value) => GainerSwipeToDelete(
    key: ValueKey('training-break-$value'),
    dismissKey: ValueKey('training-break-dismiss-$value'),
    confirm: () => _confirmDelete(context),
    onDeleted: () => _delete(value),
    child: GainerListRow(
      title: trainingBreakRange(value, _today),
      subtitle: [
        trainingBreakDays(value),
        if (value.contains(_today)) 'läuft',
        if (value.from.isAfter(_today)) 'geplant',
      ].join(' · '),
      showChevron: true,
      onTap: () => _open(value),
    ),
  );
}
