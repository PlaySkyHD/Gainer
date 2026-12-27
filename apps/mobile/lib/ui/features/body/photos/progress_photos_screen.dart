import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../domain/models/body/progress_photo.dart';
import '../../../core/components/components.dart';
import '../../../core/german_date_time.dart';
import '../../../core/theme.dart';
import 'compare_progress_photos_screen.dart';
import 'progress_photo_format.dart';
import 'progress_photo_image.dart';
import 'progress_photo_sheets.dart';
import 'progress_photo_viewer.dart';
import 'progress_photos_view_model.dart';

const _deletedMessage = 'Foto gelöscht';

const _storageNote =
    'Die Fotos liegen nur auf diesem iPhone und in deinem iPhone-Backup, '
    'nicht auf dem Gainer-Server und nicht im Datenexport. Löschst du die App '
    'ohne Backup, sind sie weg.';

Future<void> openProgressPhotos(
  BuildContext context, {
  required ProgressPhotosViewModel model,
  required DateTime Function() clock,
}) => Navigator.of(context).push<void>(
  CupertinoPageRoute<void>(
    builder: (_) => ProgressPhotosScreen(model: model, clock: clock),
  ),
);

enum _PhotoAction { move, delete }

/// Tage mit Fotos, neueste zuerst, je Tag eine Kachel für „Vorne“, „Seite“
/// und „Hinten“.
class ProgressPhotosScreen extends StatefulWidget {
  const ProgressPhotosScreen({
    required this.model,
    required this.clock,
    super.key,
  });

  final ProgressPhotosViewModel model;
  final DateTime Function() clock;

  @override
  State<ProgressPhotosScreen> createState() => _ProgressPhotosScreenState();
}

class _ProgressPhotosScreenState extends State<ProgressPhotosScreen> {
  ProgressPhotosViewModel get _model => widget.model;

  void _add([String? localDate, ProgressPhotoPose? pose]) => unawaited(
    showAddProgressPhoto(
      context,
      model: _model,
      clock: widget.clock,
      localDate: localDate,
      pose: pose ?? ProgressPhotoPose.front,
    ),
  );

  /// Pfade der Fotos, deren Datei sich nicht lesen lässt. Ein neues Foto an
  /// derselben Stelle hat einen neuen Pfad.
  final _unreadable = <String>{};

  /// Kommt beim Bauen der Kachel; die Beschreibung folgt im nächsten Bild.
  void _setReadable(ProgressPhoto photo, bool readable) {
    if (_unreadable.contains(photo.path) != readable) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(
        () => readable
            ? _unreadable.remove(photo.path)
            : _unreadable.add(photo.path),
      );
    });
  }

  Future<void> _open(ProgressPhoto photo) async {
    final deleted = await openProgressPhoto(
      context,
      model: _model,
      photo: photo,
      clock: widget.clock,
    );
    if (deleted) _confirmDeleted(_deletedMessage);
  }

  Future<void> _showActions(ProgressPhoto photo) async {
    final today = widget.clock();
    final action = await showGainerActionSheet<_PhotoAction>(
      context: context,
      title: '${photo.pose.label} · ${formatPhotoDate(photo.localDate, today)}',
      groups: const [
        [
          GainerSheetAction(
            label: 'Datum oder Perspektive ändern',
            icon: CupertinoIcons.pencil,
            value: _PhotoAction.move,
          ),
        ],
        [
          GainerSheetAction(
            label: 'Löschen',
            icon: CupertinoIcons.trash,
            value: _PhotoAction.delete,
            destructive: true,
          ),
        ],
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _PhotoAction.move:
        await showMoveProgressPhoto(
          context,
          model: _model,
          clock: widget.clock,
          photo: photo,
        );
      case _PhotoAction.delete:
        final deleted = await deleteProgressPhoto(
          context,
          model: _model,
          today: today,
          photo: photo,
        );
        if (deleted) _confirmDeleted(_deletedMessage);
      case null:
        break;
    }
  }

  Future<void> _deleteAll() async {
    final confirmed = await confirmGainerDelete(
      context,
      title: 'Alle Fotos löschen?',
      message:
          'Alle Fortschrittsfotos werden von diesem iPhone gelöscht. In '
          'älteren iPhone-Backups können sie noch enthalten sein.',
      deleteLabel: 'Alle löschen',
    );
    if (!confirmed) return;
    final problem = await _model.deleteAll();
    if (problem == null) {
      _confirmDeleted('Fotos gelöscht');
    } else if (mounted) {
      await showProgressPhotoProblem(
        context,
        'Nicht alle Fotos wurden gelöscht',
      );
    }
  }

  void _confirmDeleted(String message) {
    if (!mounted) return;
    unawaited(
      showGainerConfirmation(
        context,
        message,
        kind: GainerConfirmationKind.deleted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) {
      final loaded = _model.photos != null;
      return GainerScaffold(
        title: progressPhotosTitle,
        trailing: [
          if (_model.days.isNotEmpty)
            GainerMenuButton(
              buttonKey: const ValueKey('photos-menu'),
              icon: CupertinoIcons.ellipsis,
              semanticLabel: 'Weitere Optionen',
              items: [
                GainerMenuItem(
                  label: 'Alle Fotos löschen',
                  icon: CupertinoIcons.trash,
                  destructive: true,
                  onPressed: () => unawaited(_deleteAll()),
                ),
              ],
            ),
          GainerToolbarButton(
            key: const ValueKey('photos-add'),
            icon: CupertinoIcons.add,
            semanticLabel: addProgressPhotoLabel,
            onPressed: loaded ? _add : null,
          ),
        ],
        children: loaded ? _content() : [_placeholder()],
      );
    },
  );

  Widget _placeholder() => _model.loadFailed
      ? GainerLoadError(
          message: progressPhotosLoadError,
          isLoading: _model.isLoading,
          onRetry: _model.load,
        )
      : const Center(child: CupertinoActivityIndicator());

  List<Widget> _content() {
    final days = _model.days;
    if (days.isEmpty) return _empty();
    return [
      if (_model.comparable.isNotEmpty) ...[
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('photos-compare'),
              title: compareProgressPhotosLabel,
              subtitle: 'Zwei Tage nebeneinander',
              showChevron: true,
              onTap: () => unawaited(
                openProgressPhotoComparison(
                  context,
                  model: _model,
                  clock: widget.clock,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
      ],
      for (final day in days) _day(day),
      _note(_storageNote),
    ];
  }

  List<Widget> _empty() => [
    Text(
      'Halte deinen Fortschritt fest: vorne, Seite und hinten.',
      style: GainerTypography.body.copyWith(
        color: GainerDesign.colorsOf(context).primaryText,
      ),
    ),
    const SizedBox(height: GainerSpacing.s),
    _note(_storageNote),
    const SizedBox(height: GainerSpacing.m),
    GainerPillButton(
      key: const ValueKey('photos-first'),
      label: addProgressPhotoLabel,
      expand: true,
      onPressed: _add,
    ),
  ];

  Widget _note(String text) => Text(
    text,
    style: GainerTypography.footnote.copyWith(
      color: GainerDesign.colorsOf(context).secondaryText,
    ),
  );

  Widget _day(String localDate) => Padding(
    padding: const EdgeInsets.only(bottom: GainerSpacing.l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerSectionHeader(
          title: formatGermanWeekdayDate(
            DateTime.parse(localDate),
            today: widget.clock(),
          ),
        ),
        const SizedBox(height: GainerSpacing.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final pose in ProgressPhotoPose.values) ...[
              if (pose != ProgressPhotoPose.values.first)
                const SizedBox(width: GainerSpacing.xs),
              Expanded(child: _tile(localDate, pose)),
            ],
          ],
        ),
      ],
    ),
  );

  Widget _tile(String localDate, ProgressPhotoPose pose) {
    final colors = GainerDesign.colorsOf(context);
    final photo = _model.at(localDate, pose);
    final description = describePhoto(pose, localDate, widget.clock());
    return GainerPressable(
      key: ValueKey('photo-$localDate-${pose.name}'),
      semanticLabel: switch (photo) {
        null => '$description, kein Foto',
        _ when _unreadable.contains(photo.path) => '$description, nicht lesbar',
        _ => description,
      },
      semanticHint: photo == null ? addProgressPhotoLabel : null,
      onTap: photo == null
          ? () => _add(localDate, pose)
          : () => unawaited(_open(photo)),
      onLongPress: photo == null ? null : () => unawaited(_showActions(photo)),
      borderRadius: BorderRadius.circular(GainerRadii.field),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 3 / 4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(GainerRadii.field),
              child: ColoredBox(
                color: colors.elevatedSurface,
                child: photo == null
                    ? Icon(
                        CupertinoIcons.add,
                        size: GainerDesign.glyph(context, 22),
                        color: colors.secondaryText,
                      )
                    : ProgressPhotoImage(
                        photo: photo,
                        fit: BoxFit.cover,
                        thumbnail: true,
                        onReadable: (readable) => _setReadable(photo, readable),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: GainerSpacing.xxs),
            child: Text(
              pose.label,
              textAlign: TextAlign.center,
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
