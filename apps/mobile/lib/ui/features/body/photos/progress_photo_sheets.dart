import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../domain/models/body/progress_photo.dart';
import '../../../../domain/models/training/training_schedule.dart'
    show LocalDay;
import '../../../core/components/components.dart';
import '../../../core/theme.dart';
import '../check_in_date_chips.dart';
import 'progress_photo_format.dart';
import 'progress_photos_view_model.dart';

const addProgressPhotoLabel = 'Foto hinzufügen';

/// Fügt ein Foto hinzu; [localDate] und [pose] sind vorausgewählt, etwa aus
/// einer leeren Kachel.
Future<void> showAddProgressPhoto(
  BuildContext context, {
  required ProgressPhotosViewModel model,
  required DateTime today,
  String? localDate,
  ProgressPhotoPose pose = ProgressPhotoPose.front,
}) async {
  final saved = await showGainerSheet<bool>(
    context: context,
    respectPopScope: true,
    builder: (_) => ProgressPhotoSheet(
      model: model,
      today: today,
      localDate: localDate ?? LocalDay.of(today).toIso(),
      pose: pose,
    ),
  );
  if (saved == true && context.mounted) {
    unawaited(showGainerConfirmation(context, 'Foto gesichert'));
  }
}

/// Ändert Tag oder Perspektive von [photo].
Future<void> showMoveProgressPhoto(
  BuildContext context, {
  required ProgressPhotosViewModel model,
  required DateTime today,
  required ProgressPhoto photo,
}) async {
  final saved = await showGainerSheet<bool>(
    context: context,
    respectPopScope: true,
    builder: (_) => ProgressPhotoSheet(
      model: model,
      today: today,
      localDate: photo.localDate,
      pose: photo.pose,
      moving: photo,
    ),
  );
  if (saved == true && context.mounted) {
    unawaited(showGainerConfirmation(context, 'Foto geändert'));
  }
}

/// Fragt nach und löscht [photo]; true, wenn es weg ist.
Future<bool> deleteProgressPhoto(
  BuildContext context, {
  required ProgressPhotosViewModel model,
  required DateTime today,
  required ProgressPhoto photo,
}) async {
  final confirmed = await confirmGainerDelete(
    context,
    title: 'Foto löschen?',
    message:
        '„${photo.pose.label}“ vom '
        '${formatPhotoDate(photo.localDate, today)} wird von diesem iPhone '
        'gelöscht. In älteren iPhone-Backups kann es noch enthalten sein.',
  );
  if (!confirmed) return false;
  final problem = await model.delete(photo);
  if (problem != null && context.mounted) {
    unawaited(showProgressPhotoProblem(context, 'Löschen fehlgeschlagen'));
  }
  return problem == null;
}

/// Schließt die Route von [context] mit [result], wenn sie noch oben liegt.
/// Endet eine Aktion erst, nachdem sie geschlossen wurde (Abmelden, Sperre),
/// träfe ein `pop` sonst die Route darunter.
void popIfCurrent(BuildContext context, bool result) {
  if (ModalRoute.of(context)?.isCurrent ?? false) {
    Navigator.of(context).pop(result);
  }
}

Future<void> showProgressPhotoProblem(BuildContext context, String message) =>
    showGainerConfirmation(
      context,
      message,
      kind: GainerConfirmationKind.error,
    );

/// Tag und Perspektive eines Fotos: Ohne [moving] kommt ein neues aus Kamera
/// oder Mediathek dorthin, sonst zieht [moving] dorthin um. Bis die Aktion
/// endet, bleibt das Sheet offen, damit ihr Ergebnis nie verloren geht.
class ProgressPhotoSheet extends StatefulWidget {
  const ProgressPhotoSheet({
    required this.model,
    required this.today,
    required this.localDate,
    required this.pose,
    this.moving,
    super.key,
  });

  final ProgressPhotosViewModel model;
  final DateTime today;
  final String localDate;
  final ProgressPhotoPose pose;
  final ProgressPhoto? moving;

  @override
  State<ProgressPhotoSheet> createState() => _ProgressPhotoSheetState();
}

class _ProgressPhotoSheetState extends State<ProgressPhotoSheet> {
  late String _localDate = widget.localDate;
  late ProgressPhotoPose _pose = widget.pose;
  bool _busy = false;
  ProgressPhotoProblem? _problem;

  /// Zählt gescheiterte Versuche; ein erneuter Fehler wird wieder angesagt.
  int _failures = 0;

  bool get _unchanged => widget.moving?.isAt(_localDate, _pose) ?? false;

  /// Sperrt die Eingaben, fragt vor dem Ersetzen und führt [action] aus.
  /// Tag und Perspektive bleiben dabei fest.
  Future<void> _run(Future<ProgressPhotoAddResult> Function() action) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final result = await _mayReplace()
        ? await action()
        : (saved: false, problem: null);
    if (!mounted) return;
    if (result.saved) {
      popIfCurrent(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _problem = result.problem;
      if (result.problem != null) _failures++;
    });
  }

  Future<bool> _mayReplace() async =>
      widget.model.at(_localDate, _pose) == null ||
      await confirmGainerDelete(
        context,
        title: 'Foto ersetzen?',
        message:
            'Für den ${formatPhotoDate(_localDate, widget.today)} gibt es '
            'schon ein Foto „${_pose.label}“. Es wird durch das neue ersetzt.',
        deleteLabel: 'Ersetzen',
      );

  Future<void> _add(ProgressPhotoSource source) => _run(
    () => widget.model.add(localDate: _localDate, pose: _pose, source: source),
  );

  Future<void> _move(ProgressPhoto photo) => _run(() async {
    final problem = await widget.model.move(
      photo,
      localDate: _localDate,
      pose: _pose,
    );
    return (saved: problem == null, problem: problem);
  });

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !_busy,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerSheetHeader(
          title: widget.moving == null ? addProgressPhotoLabel : 'Foto ändern',
          leading: GainerToolbarButton(
            icon: CupertinoIcons.xmark,
            semanticLabel: 'Schließen',
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.s,
              GainerSpacing.m,
              GainerSpacing.l,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CheckInDateChips(
                  value: DateTime.parse(_localDate),
                  today: widget.today,
                  onChanged: _busy
                      ? null
                      : (day) => setState(
                          () => _localDate = LocalDay.of(day).toIso(),
                        ),
                ),
                const SizedBox(height: GainerSpacing.m),
                IgnorePointer(
                  ignoring: _busy,
                  child: GainerSegmentedControl<ProgressPhotoPose>(
                    options: {
                      for (final pose in ProgressPhotoPose.values)
                        pose: pose.label,
                    },
                    value: _pose,
                    semanticsGroupLabel: 'Perspektive',
                    onChanged: (pose) => setState(() => _pose = pose),
                  ),
                ),
                if (_problem case final problem?) ..._error(problem),
                const SizedBox(height: GainerSpacing.l),
                ..._actions(),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  List<Widget> _error(ProgressPhotoProblem problem) => [
    GainerErrorText(
      problem.message,
      occurrence: _failures,
      padding: const EdgeInsets.only(top: GainerSpacing.m),
    ),
    if (problem == ProgressPhotoProblem.cameraDenied)
      if (widget.model.openSettings case final openSettings?)
        Padding(
          padding: const EdgeInsets.only(top: GainerSpacing.xs),
          child: GainerPillButton(
            label: 'Einstellungen öffnen',
            variant: GainerPillVariant.tonal,
            onPressed: () => unawaited(openSettings()),
          ),
        ),
  ];

  List<Widget> _actions() => switch (widget.moving) {
    final photo? => [
      GainerPillButton(
        key: const ValueKey('photo-move'),
        label: 'Sichern',
        expand: true,
        isLoading: _busy,
        onPressed: _busy || _unchanged ? null : () => _move(photo),
      ),
    ],
    null => [
      GainerPillButton(
        key: const ValueKey('photo-camera'),
        label: 'Foto aufnehmen',
        icon: CupertinoIcons.camera,
        expand: true,
        isLoading: _busy,
        onPressed: _busy ? null : () => _add(ProgressPhotoSource.camera),
      ),
      const SizedBox(height: GainerSpacing.s),
      GainerPillButton(
        key: const ValueKey('photo-library'),
        label: 'Aus Mediathek wählen',
        icon: CupertinoIcons.photo,
        variant: GainerPillVariant.tonal,
        expand: true,
        onPressed: _busy ? null : () => _add(ProgressPhotoSource.library),
      ),
    ],
  };
}
