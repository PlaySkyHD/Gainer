import 'dart:io';

import 'package:flutter/cupertino.dart';

import '../../../../domain/models/body/progress_photo.dart';
import '../../../core/theme.dart';

/// Bild eines Fotos aus seiner Datei, für VoiceOver stumm: Die Umgebung nennt
/// Perspektive und Tag. Eine beschädigte Datei zeigt „Nicht lesbar“.
class ProgressPhotoImage extends StatelessWidget {
  const ProgressPhotoImage({
    required this.photo,
    this.fit = BoxFit.contain,
    this.thumbnail = false,
    this.onReadable,
    super.key,
  });

  final ProgressPhoto photo;
  final BoxFit fit;

  /// Dekodiert nur so groß, wie eine Kachel es braucht. Eine Vorschaudatei
  /// gibt es nicht.
  final bool thumbnail;

  /// Läuft beim Bauen, sobald feststeht, ob die Datei lesbar ist.
  final ValueChanged<bool>? onReadable;

  /// Breite für eine Kachel, die auch ein Querformat scharf füllt.
  static const _thumbnailWidth = 660;

  @override
  Widget build(BuildContext context) => Image(
    image: ResizeImage.resizeIfNeeded(
      thumbnail ? _thumbnailWidth : null,
      null,
      FileImage(File(photo.path)),
    ),
    fit: fit,
    excludeFromSemantics: true,
    gaplessPlayback: false,
    frameBuilder: (_, child, frame, _) {
      if (frame != null) onReadable?.call(true);
      return child;
    },
    errorBuilder: (context, _, _) {
      onReadable?.call(false);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(GainerSpacing.xxs),
          child: Text(
            'Nicht lesbar',
            textAlign: TextAlign.center,
            style: GainerTypography.footnote.copyWith(
              color: GainerDesign.colorsOf(context).secondaryText,
            ),
          ),
        ),
      );
    },
  );
}
