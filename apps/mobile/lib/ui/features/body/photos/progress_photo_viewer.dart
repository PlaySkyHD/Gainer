import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../domain/models/body/progress_photo.dart';
import '../../../core/components/components.dart';
import '../../../core/theme.dart';
import 'progress_photo_format.dart';
import 'progress_photo_image.dart';
import 'progress_photo_sheets.dart';
import 'progress_photos_view_model.dart';

/// Öffnet [photo] im Vollbild; true, wenn der Nutzer es dort gelöscht hat.
Future<bool> openProgressPhoto(
  BuildContext context, {
  required ProgressPhotosViewModel model,
  required ProgressPhoto photo,
  required DateTime Function() clock,
}) async {
  // Im Root-Navigator, damit Abmelden und Sperre das Vollbild schließen.
  final deleted = await Navigator.of(context, rootNavigator: true).push<bool>(
    CupertinoPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) =>
          ProgressPhotoViewer(model: model, photo: photo, clock: clock),
    ),
  );
  return deleted ?? false;
}

class ProgressPhotoViewer extends StatefulWidget {
  const ProgressPhotoViewer({
    required this.model,
    required this.photo,
    required this.clock,
    super.key,
  });

  final ProgressPhotosViewModel model;
  final ProgressPhoto photo;
  final DateTime Function() clock;

  @override
  State<ProgressPhotoViewer> createState() => _ProgressPhotoViewerState();
}

class _ProgressPhotoViewerState extends State<ProgressPhotoViewer> {
  late ProgressPhoto _photo = widget.photo;

  /// Nach dem Ändern liegt dasselbe Bild unter einem neuen Namen, deshalb
  /// folgt die Ansicht der jüngsten Fassung am gewählten Ziel.
  Future<void> _move() async {
    final before = {...?widget.model.photos};
    await showMoveProgressPhoto(
      context,
      model: widget.model,
      today: widget.clock(),
      photo: _photo,
    );
    if (!mounted) return;
    // Wo das Foto jetzt liegt, ist offen; die Seite darunter lädt neu.
    if (widget.model.photos == null) return finishRoute(context, false);
    final moved = widget.model.photos
        ?.where((photo) => !before.contains(photo))
        .firstOrNull;
    if (moved != null) setState(() => _photo = moved);
  }

  Future<void> _delete() async {
    final deleted = await deleteProgressPhoto(
      context,
      model: widget.model,
      today: widget.clock(),
      photo: _photo,
    );
    if (deleted && mounted) finishRoute(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final today = widget.clock();
    return CupertinoPageScaffold(
      backgroundColor: colors.background,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: colors.background,
        border: null,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: GainerSpacing.xs,
        ),
        leading: GainerToolbarButton(
          icon: CupertinoIcons.xmark,
          semanticLabel: 'Schließen',
          onPressed: () => Navigator.of(context).pop(),
        ),
        middle: Text(
          _photo.pose.label,
          style: GainerTypography.headline.copyWith(color: colors.primaryText),
        ),
        trailing: GainerMenuButton(
          buttonKey: const ValueKey('photo-menu'),
          icon: CupertinoIcons.ellipsis,
          semanticLabel: 'Optionen zum Foto',
          items: [
            GainerMenuItem(
              label: 'Datum oder Perspektive ändern',
              icon: CupertinoIcons.pencil,
              onPressed: () => unawaited(_move()),
            ),
            GainerMenuItem(
              label: 'Löschen',
              icon: CupertinoIcons.trash,
              destructive: true,
              onPressed: () => unawaited(_delete()),
            ),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                image: true,
                label: describePhoto(_photo.pose, _photo.localDate, today),
                child: InteractiveViewer(
                  maxScale: 5,
                  child: SizedBox.expand(
                    child: ProgressPhotoImage(photo: _photo),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Text(
                formatPhotoDate(_photo.localDate, today),
                textAlign: TextAlign.center,
                style: GainerTypography.body.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
