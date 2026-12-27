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

/// Tag und Perspektive, unter denen ein Foto liegt.
typedef ProgressPhotoPlace = ({String localDate, ProgressPhotoPose pose});

/// Fügt ein Foto hinzu; [localDate] und [pose] sind vorausgewählt, etwa aus
/// einer leeren Kachel.
Future<void> showAddProgressPhoto(
  BuildContext context, {
  required ProgressPhotosViewModel model,
  required DateTime Function() clock,
  String? localDate,
  ProgressPhotoPose pose = ProgressPhotoPose.front,
}) async {
  final latest = LocalDay.of(clock()).toIso();
  final saved = await showGainerSheet<ProgressPhotoPlace>(
    context: context,
    respectPopScope: true,
    builder: (_) => ProgressPhotoSheet(
      model: model,
      clock: clock,
      // Nach einer Reise nach Westen kann es Fotos von morgen geben.
      localDate: localDate == null || localDate.compareTo(latest) > 0
          ? latest
          : localDate,
      pose: pose,
    ),
  );
  if (saved != null && context.mounted) {
    unawaited(showGainerConfirmation(context, 'Foto gesichert'));
  }
}

/// Ändert Tag oder Perspektive von [photo]; liefert, wo es danach liegt, oder
/// null, wenn es blieb.
Future<ProgressPhotoPlace?> showMoveProgressPhoto(
  BuildContext context, {
  required ProgressPhotosViewModel model,
  required DateTime Function() clock,
  required ProgressPhoto photo,
}) async {
  final moved = await showGainerSheet<ProgressPhotoPlace>(
    context: context,
    respectPopScope: true,
    builder: (_) => ProgressPhotoSheet(
      model: model,
      clock: clock,
      localDate: photo.localDate,
      pose: photo.pose,
      moving: photo,
    ),
  );
  if (moved != null && context.mounted) {
    unawaited(showGainerConfirmation(context, 'Foto geändert'));
  }
  return moved;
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

/// Schließt genau die Route von [context] mit [result], auch wenn inzwischen
/// eine andere darüber liegt (etwa das Training aus der Live-Aktivität). Ist
/// sie schon geschlossen, träfe ein `pop` sonst die Route darunter.
void finishRoute(BuildContext context, Object result) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  final navigator = Navigator.of(context);
  if (route.isCurrent) {
    navigator.pop(result);
  } else {
    navigator.removeRoute(route, result);
  }
}

Future<void> showProgressPhotoProblem(BuildContext context, String message) =>
    showGainerConfirmation(
      context,
      message,
      kind: GainerConfirmationKind.error,
    );

/// Tag und Perspektive eines Fotos: Ohne [moving] kommt ein neues aus Kamera
/// oder Mediathek dorthin, sonst zieht [moving] dorthin um.
class ProgressPhotoSheet extends StatefulWidget {
  const ProgressPhotoSheet({
    required this.model,
    required this.clock,
    required this.localDate,
    required this.pose,
    this.moving,
    super.key,
  });

  final ProgressPhotosViewModel model;
  final DateTime Function() clock;
  final String localDate;
  final ProgressPhotoPose pose;
  final ProgressPhoto? moving;

  @override
  State<ProgressPhotoSheet> createState() => _ProgressPhotoSheetState();
}

enum _Phase {
  idle,

  /// Rückfrage, Kamera oder Mediathek. Schließen bricht ab: Ein Bild, das
  /// danach kommt, verfällt. Das Ende hängt von iOS ab, deshalb darf das Sheet
  /// darauf nicht warten müssen.
  picking,

  /// Schreiben auf das Gerät. Kurz; das Sheet bleibt offen, damit ein Fehler
  /// nicht verloren geht.
  saving,
}

class _ProgressPhotoSheetState extends State<ProgressPhotoSheet> {
  late String _localDate = widget.localDate;
  late ProgressPhotoPose _pose = widget.pose;
  _Phase _phase = _Phase.idle;
  ProgressPhotoProblem? _problem;

  /// Zählt gescheiterte Versuche; ein erneuter Fehler wird wieder angesagt.
  int _failures = 0;

  bool get _busy => _phase != _Phase.idle;
  bool get _saving => _phase == _Phase.saving;

  bool get _unchanged => widget.moving?.isAt(_localDate, _pose) ?? false;

  /// Fragt vor dem Ersetzen, holt das Bild und speichert es an der Stelle,
  /// für die der Nutzer das Ersetzen erlaubt hat.
  Future<void> _add(ProgressPhotoSource source) async {
    final target = (localDate: _localDate, pose: _pose);
    _enter(_Phase.picking);
    if (!await _isListKnown()) return;
    if (!await _mayReplace(target)) return _enter(_Phase.idle);
    final (:bytes, :problem) = await widget.model.pick(source);
    if (bytes == null) return _enter(_Phase.idle, problem);
    await _save(
      target,
      () => widget.model.save(
        bytes,
        localDate: target.localDate,
        pose: target.pose,
      ),
    );
  }

  Future<void> _move(ProgressPhoto photo) async {
    final target = (localDate: _localDate, pose: _pose);
    _enter(_Phase.picking);
    if (!await _isListKnown()) return;
    if (!await _mayReplace(target)) return _enter(_Phase.idle);
    await _save(
      target,
      () => widget.model.move(
        photo,
        localDate: target.localDate,
        pose: target.pose,
      ),
    );
  }

  /// Inzwischen geschlossen heißt abgebrochen, auch während es ausblendet.
  bool get _isOpen => mounted && (ModalRoute.of(context)?.isActive ?? false);

  /// Während der Auswahl kann die Uhr zurückgehen, etwa auf einer Reise. Ein
  /// vorhandenes Foto darf an seinem künftigen Tag bleiben.
  bool _isFuture(String localDate) =>
      localDate != widget.moving?.localDate &&
      localDate.compareTo(LocalDay.of(widget.clock()).toIso()) > 0;

  Future<void> _save(
    ProgressPhotoPlace target,
    Future<ProgressPhotoProblem?> Function() action,
  ) async {
    if (!_isOpen) return;
    if (_isFuture(target.localDate)) {
      _localDate = LocalDay.of(widget.clock()).toIso();
      return _enter(_Phase.idle, ProgressPhotoProblem.futureDay);
    }
    _enter(_Phase.saving);
    final problem = await action();
    if (problem == null && mounted) return finishRoute(context, target);
    _enter(_Phase.idle, problem);
  }

  void _enter(_Phase phase, [ProgressPhotoProblem? problem]) {
    if (!mounted) return;
    setState(() {
      _phase = phase;
      _problem = problem;
      if (problem != null) _failures++;
    });
  }

  /// Ohne gelesene Liste ist offen, ob am Ziel schon ein Foto liegt; dann
  /// liest sie das Sheet erneut und macht nur mit ihr weiter.
  Future<bool> _isListKnown() async {
    if (widget.model.photos == null) await widget.model.load();
    if (!_isOpen) return false;
    if (widget.model.photos != null) return true;
    _enter(_Phase.idle, ProgressPhotoProblem.failed);
    return false;
  }

  /// Fragt nach genau dem [target], das danach geschrieben wird.
  Future<bool> _mayReplace(ProgressPhotoPlace target) async =>
      widget.model.at(target.localDate, target.pose) == null ||
      await confirmGainerDelete(
        context,
        title: 'Foto ersetzen?',
        message:
            'Für den ${formatPhotoDate(target.localDate, widget.clock())} gibt es '
            'schon ein Foto „${target.pose.label}“. Es wird durch das neue ersetzt.',
        deleteLabel: 'Ersetzen',
      );

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !_saving,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerSheetHeader(
          title: widget.moving == null ? addProgressPhotoLabel : 'Foto ändern',
          leading: GainerToolbarButton(
            icon: CupertinoIcons.xmark,
            semanticLabel: 'Schließen',
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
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
                  today: widget.clock(),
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
                    // Eine schon begonnene Berührung hält IgnorePointer nicht
                    // auf.
                    onChanged: (pose) {
                      if (!_busy) setState(() => _pose = pose);
                    },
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
