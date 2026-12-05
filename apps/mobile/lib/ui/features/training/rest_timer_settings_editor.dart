import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/training_rest_settings.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';
import 'rest_timer_option_sheets.dart';

/// Hinweis unter der Gruppe „Pausenzeiten“.
const restSettingsEditorFooter =
    'Gilt auf allen Geräten. Änderungen am laufenden Timer gelten nur für '
    'diese Pause.';

/// Hinweis, solange eine gespeicherte Änderung auf den Sync wartet.
const restSettingsPendingHint = 'Noch nicht synchronisiert';

/// Meldung, wenn das Speichern ohne eigene Nachricht scheitert.
const restSettingsSaveFailed = 'Pausenzeiten konnten nicht gespeichert werden.';

/// Gruppe „Pausenzeiten“ im Sheet „Timer bearbeiten“: Zeilen Aufwärmen und
/// Normal mit der Vorgabe. Antippen klappt die Dauerwahl in derselben Gruppe
/// auf; Änderungen bleiben ein Entwurf, bis „Speichern“ sie über
/// [RestTimerController.saveRestSettings] sichert. „Abbrechen“ verwirft ihn.
class RestTimerSettingsEditor extends StatefulWidget {
  const RestTimerSettingsEditor({required this.controller, super.key});

  final RestTimerController controller;

  @override
  State<RestTimerSettingsEditor> createState() =>
      _RestTimerSettingsEditorState();
}

class _RestTimerSettingsEditorState extends State<RestTimerSettingsEditor> {
  /// Art, deren Dauerwahl aufgeklappt ist.
  RestKind? _editing;

  /// Entwurf je Art; fehlende Arten zeigen die gespeicherte Vorgabe.
  final _draft = <RestKind, int>{};
  bool _saving = false;
  String? _error;
  int _errorCount = 0;

  RestTimerController get _controller => widget.controller;

  int _valueOf(RestKind kind) =>
      _draft[kind] ?? _controller.presetSeconds(kind);

  /// Entwurfswert, wenn er sich von der Vorgabe unterscheidet.
  int? _changed(RestKind kind) {
    final value = _draft[kind];
    if (value == null || value == _controller.presetSeconds(kind)) return null;
    return value;
  }

  bool get _dirty => RestKind.values.any((kind) => _changed(kind) != null);

  void _toggle(RestKind kind) =>
      setState(() => _editing = _editing == kind ? null : kind);

  void _change(RestKind kind, Duration value) =>
      setState(() => _draft[kind] = value.inSeconds);

  void _cancel() => setState(() {
    _draft.clear();
    _editing = null;
    _error = null;
  });

  Future<void> _save() async {
    if (_saving || !_dirty) return;
    setState(() => _saving = true);
    String? error;
    try {
      await _controller.saveRestSettings(
        warmupRestSeconds: _changed(RestKind.warmup),
        normalRestSeconds: _changed(RestKind.normal),
      );
    } on TrainingRestSettingsSaveException catch (e) {
      error = e.message;
    } catch (_) {
      error = restSettingsSaveFailed;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
      if (error == null) {
        _draft.clear();
        _editing = null;
      } else {
        _errorCount++;
      }
    });
    if (error == null) {
      unawaited(showGainerConfirmation(context, 'Pausenzeiten gespeichert'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: 'Pausenzeiten',
          footer: restSettingsEditorFooter,
          children: [
            for (final kind in RestKind.values) ...[
              GainerListRow(
                key: ValueKey('rest-settings-${kind.name}'),
                title: restKindLabel(kind),
                value: formatRestTimerCountdown(_valueOf(kind)),
                expanded: _editing == kind,
                onTap: () => _toggle(kind),
              ),
              if (_editing == kind)
                Padding(
                  padding: const EdgeInsets.all(GainerSpacing.m),
                  child: RestTimerDurationPicker(
                    value: Duration(seconds: _valueOf(kind)),
                    onChanged: (value) => _change(kind, value),
                  ),
                ),
            ],
          ],
        ),
        if (_controller.storedRestSettings.pending) const _PendingHint(),
        if (_dirty) ...[const SizedBox(height: GainerSpacing.s), _actions()],
        if (error != null)
          GainerErrorText(
            error,
            occurrence: _errorCount,
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
      ],
    );
  }

  Widget _actions() {
    return Row(
      children: [
        Expanded(
          child: GainerPillButton(
            key: const ValueKey('rest-settings-cancel'),
            label: 'Abbrechen',
            variant: GainerPillVariant.tonal,
            expand: true,
            onPressed: _saving ? null : _cancel,
          ),
        ),
        const SizedBox(width: GainerSpacing.s),
        Expanded(
          child: GainerPillButton(
            key: const ValueKey('rest-settings-save'),
            label: 'Speichern',
            expand: true,
            onPressed: _saving ? null : _save,
          ),
        ),
      ],
    );
  }
}

/// Dezenter Hinweis: lokal gespeichert, aber noch nicht vom Server bestätigt.
class _PendingHint extends StatelessWidget {
  const _PendingHint();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.xxs,
        GainerSpacing.m,
        0,
      ),
      child: Row(
        children: [
          Icon(
            CupertinoIcons.arrow_2_circlepath,
            size: 14,
            color: colors.secondaryText,
          ),
          const SizedBox(width: GainerSpacing.xxs),
          Flexible(
            child: Text(
              restSettingsPendingHint,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
