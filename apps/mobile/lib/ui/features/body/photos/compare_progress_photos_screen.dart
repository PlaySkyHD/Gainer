import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../domain/models/body/progress_photo.dart';
import '../../../core/components/components.dart';
import '../../../core/theme.dart';
import 'progress_photo_format.dart';
import 'progress_photo_image.dart';
import 'progress_photos_view_model.dart';

const compareProgressPhotosLabel = 'Vergleichen';

Future<void> openProgressPhotoComparison(
  BuildContext context, {
  required ProgressPhotosViewModel model,
  required DateTime Function() clock,
}) => Navigator.of(context).push<void>(
  CupertinoPageRoute<void>(
    builder: (_) => CompareProgressPhotosScreen(model: model, clock: clock),
  ),
);

/// Dieselbe Perspektive an zwei Tagen nebeneinander, ohne Zuschnitt und ohne
/// Bewertung. Zu Beginn das älteste und das neueste Foto.
class CompareProgressPhotosScreen extends StatefulWidget {
  const CompareProgressPhotosScreen({
    required this.model,
    required this.clock,
    super.key,
  });

  final ProgressPhotosViewModel model;
  final DateTime Function() clock;

  @override
  State<CompareProgressPhotosScreen> createState() =>
      _CompareProgressPhotosScreenState();
}

class _CompareProgressPhotosScreenState
    extends State<CompareProgressPhotosScreen> {
  ProgressPhotoPose? _pose;

  /// Gewählte Tage; ohne Wahl der älteste links und der neueste rechts.
  String? _left;
  String? _right;

  Future<void> _choose(
    List<String> days, {
    required bool left,
    required String current,
    required String other,
  }) async {
    final today = widget.clock();
    final day = await showGainerActionSheet<String>(
      context: context,
      title: left ? 'Linkes Foto' : 'Rechtes Foto',
      groups: [
        [
          for (final day in days.reversed)
            if (day != other)
              GainerSheetAction(
                label: formatPhotoDate(day, today),
                icon: day == current
                    ? CupertinoIcons.checkmark
                    : CupertinoIcons.calendar,
                value: day,
              ),
        ],
      ],
    );
    if (day == null || !mounted) return;
    setState(() => left ? _left = day : _right = day);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) =>
        GainerScaffold(title: compareProgressPhotosLabel, children: _content()),
  );

  List<Widget> _content() {
    if (widget.model.loadFailed) {
      return [
        GainerLoadError(
          message: progressPhotosLoadError,
          isLoading: widget.model.isLoading,
          onRetry: widget.model.load,
        ),
      ];
    }
    final poses = widget.model.comparable;
    if (poses.isEmpty) return const [];
    final pose = poses.contains(_pose) ? _pose! : poses.first;
    final days = widget.model.daysOf(pose);
    final left = days.contains(_left) ? _left! : days.first;
    final right = days.contains(_right) ? _right! : days.last;
    // Bei zwei Tagen stehen schon beide da.
    final choosable = days.length > 2;
    return [
      GainerSegmentedControl<ProgressPhotoPose>(
        options: {for (final pose in poses) pose: pose.label},
        value: pose,
        semanticsGroupLabel: 'Perspektive',
        onChanged: (pose) => setState(() {
          _pose = pose;
          _left = _right = null;
        }),
      ),
      const SizedBox(height: GainerSpacing.m),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _side(
              photo: widget.model.at(left, pose)!,
              isLeft: true,
              onChoose: choosable
                  ? () => _choose(days, left: true, current: left, other: right)
                  : null,
            ),
          ),
          const SizedBox(width: GainerSpacing.xs),
          Expanded(
            child: _side(
              photo: widget.model.at(right, pose)!,
              isLeft: false,
              onChoose: choosable
                  ? () =>
                        _choose(days, left: false, current: right, other: left)
                  : null,
            ),
          ),
        ],
      ),
    ];
  }

  Widget _side({
    required ProgressPhoto photo,
    required bool isLeft,
    required Future<void> Function()? onChoose,
  }) {
    final colors = GainerDesign.colorsOf(context);
    final today = widget.clock();
    final side = isLeft ? 'Links' : 'Rechts';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          image: true,
          label: '$side: ${describePhoto(photo.pose, photo.localDate, today)}',
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: ColoredBox(
              color: colors.elevatedSurface,
              child: ProgressPhotoImage(photo: photo),
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.xs),
        _date(photo, isLeft: isLeft, onChoose: onChoose),
      ],
    );
  }

  Widget _date(
    ProgressPhoto photo, {
    required bool isLeft,
    required Future<void> Function()? onChoose,
  }) {
    final colors = GainerDesign.colorsOf(context);
    final date = formatPhotoDate(photo.localDate, widget.clock());
    final label = Padding(
      padding: const EdgeInsets.all(GainerSpacing.s),
      child: Text(
        date,
        textAlign: TextAlign.center,
        style: GainerTypography.label.copyWith(color: colors.primaryText),
      ),
    );
    // Der Tag steht schon in der Beschreibung des Fotos.
    if (onChoose == null) return ExcludeSemantics(child: label);
    return GainerPressable(
      key: ValueKey(isLeft ? 'compare-left' : 'compare-right'),
      semanticLabel: '${isLeft ? 'Links' : 'Rechts'}, Tag wählen, $date',
      effect: GainerPressEffect.press,
      fill: colors.elevatedSurface,
      border: Border.all(color: colors.fieldBorder),
      borderRadius: BorderRadius.circular(GainerRadii.field),
      onTap: () => unawaited(onChoose()),
      child: label,
    );
  }
}
