import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_import_repository.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';
import '../../core/privacy/ai_consent_prompt.dart';
import '../../core/theme.dart';
import '../../core/view_models/mobile_shell_view_model.dart';
import '../training/active_workout_controller.dart';
import '../training/plan_editor_screen.dart';
import 'training_import_format.dart';
import 'training_import_review_screen.dart';
import 'training_import_view_model.dart';

/// Öffnet „Screenshots“. Nach einer Übernahme zeigt die App den Trainings-Tab
/// und bestätigt die Zahl der Pläne.
Future<void> openTrainingImport(
  BuildContext context,
  MobileAuthController controller,
) async {
  final account = controller.account;
  final repository = account?.trainingImport;
  if (account == null || repository == null) return;
  final adopted = await Navigator.of(context).push<int>(
    CupertinoPageRoute<int>(
      builder: (_) => TrainingImportScreen(
        repository: repository,
        activeWorkout: account.activeWorkout,
      ),
    ),
  );
  if (adopted == null || !context.mounted) return;
  controller.shell.selectTab(MobileArea.training.index);
  unawaited(
    showGainerConfirmation(context, '${plansLabel(adopted)} übernommen'),
  );
}

/// Seite „Screenshots“: Bilder wählen und auslesen. Schließt mit der Zahl der
/// übernommenen Pläne.
class TrainingImportScreen extends StatefulWidget {
  const TrainingImportScreen({
    required this.repository,
    required this.activeWorkout,
    super.key,
  });

  final TrainingImportRepository repository;
  final ActiveWorkoutController activeWorkout;

  @override
  State<TrainingImportScreen> createState() => _TrainingImportScreenState();
}

class _TrainingImportScreenState extends State<TrainingImportScreen> {
  late final _viewModel = TrainingImportViewModel(widget.repository);

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _addImages() => _choose(_viewModel.addImages);

  Future<void> _chooseOthers() => _choose(_viewModel.replaceImages);

  Future<void> _choose(Future<void> Function() choose) async {
    // Vor der Bildauswahl: Ohne Zustimmung soll niemand Bilder vorbereiten.
    if (!await ensureAiConsent(context, widget.repository.consent)) return;
    if (mounted) await choose();
  }

  Future<void> _read() async {
    if (!await ensureAiConsent(context, widget.repository.consent)) return;
    if (!mounted) return;
    final draft = await _viewModel.read(
      renewConsent: () async =>
          mounted && await renewAiConsent(context, widget.repository.consent),
    );
    if (draft == null || !mounted) return;
    unawaited(gainerAnnounce(context, 'Vorschlag bereit'));
    final navigator = Navigator.of(context);
    final adopted = await navigator.push<int>(
      CupertinoPageRoute<int>(
        builder: (_) => TrainingImportReviewScreen(
          repository: widget.repository,
          draft: draft,
        ),
      ),
    );
    if (adopted != null && mounted) navigator.pop(adopted);
  }

  Future<void> _composeOwn() => Navigator.of(context).push<void>(
    CupertinoPageRoute<void>(
      builder: (_) => PlanEditorScreen(
        repository: widget.repository.training,
        activeWorkout: widget.activeWorkout,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _viewModel,
    builder: (context, _) => GainerScaffold(
      title: 'Screenshots',
      children: _viewModel.isReading ? _readingCard() : _selection(),
    ),
  );

  List<Widget> _readingCard() {
    final colors = GainerDesign.colorsOf(context);
    final count = _viewModel.images.length;
    return [
      GainerCard(
        key: const ValueKey('training-import-reading'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: GainerSpacing.m),
            const CupertinoActivityIndicator(),
            const SizedBox(height: GainerSpacing.m),
            Text(
              count == 1
                  ? '1 Screenshot wird gelesen'
                  : '${screenshotsLabel(count)} werden gelesen',
              textAlign: TextAlign.center,
              style: GainerTypography.headline.copyWith(
                color: colors.primaryText,
              ),
            ),
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              'Das kann eine Minute dauern.',
              textAlign: TextAlign.center,
              style: GainerTypography.body.copyWith(
                color: colors.secondaryText,
              ),
            ),
            const SizedBox(height: GainerSpacing.m),
            GainerPillButton(
              key: const ValueKey('training-import-cancel'),
              label: 'Abbrechen',
              variant: GainerPillVariant.tonal,
              expand: true,
              onPressed: _viewModel.cancel,
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _selection() {
    final colors = GainerDesign.colorsOf(context);
    final body = GainerTypography.body.copyWith(color: colors.primaryText);
    final note = GainerTypography.meta.copyWith(color: colors.secondaryText);
    final images = _viewModel.images;
    return [
      Text(
        'Mach in der anderen App je einen Screenshot vom Plan und vom letzten '
        'Training. Übungen, Sätze, Gewicht und Wiederholungen müssen lesbar '
        'sein.',
        style: body,
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerSectionHeader(
        title: '${images.length} von $maxImportScreenshots Bildern',
      ),
      const SizedBox(height: GainerSpacing.xs),
      _ScreenshotGrid(
        viewModel: _viewModel,
        onAdd: _viewModel.canAdd ? _addImages : null,
      ),
      if (_viewModel.unreadable > 0) ...[
        const SizedBox(height: GainerSpacing.s),
        GainerErrorText(
          _viewModel.unreadable == 1
              ? 'Ein Bild ließ sich nicht laden.'
              : '${_viewModel.unreadable} Bilder ließen sich nicht laden.',
        ),
      ],
      const SizedBox(height: GainerSpacing.m),
      Text(
        'Die Bilder gehen zum Auslesen an OpenAI. Gainer speichert sie nicht. '
        'Schneide weg, was niemand sehen soll.',
        style: note,
      ),
      const SizedBox(height: GainerSpacing.l),
      ..._failureOrRead(),
      // Den verbrauchten Tag nennt dann schon der Fehler über der Taste.
      if (_viewModel.failure != TrainingImportFailure.limitReached) ...[
        const SizedBox(height: GainerSpacing.s),
        Text(
          _viewModel.online
              ? remainingImportsLabel(_viewModel.remainingToday)
              : aiConsentOnlineRequired,
          key: const ValueKey('training-import-remaining'),
          textAlign: TextAlign.center,
          style: note,
        ),
      ],
    ];
  }

  List<Widget> _failureOrRead() => switch (_viewModel.failure) {
    TrainingImportFailure.failed => [
      _error(
        'Die Screenshots ließen sich nicht auslesen. Deine Bilder sind noch '
        'gewählt.',
      ),
      _readButton('Erneut versuchen'),
      const SizedBox(height: GainerSpacing.xs),
      GainerPillButton(
        key: const ValueKey('training-import-own'),
        label: 'Plan selbst anlegen',
        variant: GainerPillVariant.plain,
        expand: true,
        onPressed: _composeOwn,
      ),
    ],
    TrainingImportFailure.noTraining => [
      _error('Auf den Bildern ist kein Trainingsplan zu erkennen.'),
      GainerPillButton(
        key: const ValueKey('training-import-others'),
        label: 'Andere Bilder wählen',
        expand: true,
        // Sonst zeigt die Kachel „+“ das Laden.
        isLoading: _viewModel.isChoosing && !_viewModel.canAdd,
        onPressed: _chooseOthers,
      ),
    ],
    TrainingImportFailure.limitReached => [
      _error(importLimitReached),
      _readButton(_readLabel),
    ],
    null => [_readButton(_readLabel)],
  };

  static const _readLabel = 'Screenshots auslesen';

  Widget _error(String message) => GainerErrorText(
    message,
    key: const ValueKey('training-import-error'),
    occurrence: _viewModel.failures,
    padding: const EdgeInsets.only(bottom: GainerSpacing.m),
  );

  Widget _readButton(String label) => GainerPillButton(
    key: const ValueKey('training-import-read'),
    label: label,
    expand: true,
    onPressed: _viewModel.canRead ? _read : null,
  );
}

/// Gewählte Bilder, am Ende „+“; bei großer Schrift zwei statt vier je Zeile.
class _ScreenshotGrid extends StatelessWidget {
  const _ScreenshotGrid({required this.viewModel, required this.onAdd});

  final TrainingImportViewModel viewModel;
  final VoidCallback? onAdd;

  /// Hochkant wie ein Screenshot, etwas gestaucht.
  static const _aspectRatio = 0.62;

  @override
  Widget build(BuildContext context) {
    final columns = MediaQuery.textScalerOf(context).scale(1) >= 1.5 ? 2 : 4;
    final images = viewModel.images;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            (constraints.maxWidth - (columns - 1) * GainerSpacing.xs) / columns;
        return Wrap(
          spacing: GainerSpacing.xs,
          runSpacing: GainerSpacing.xs,
          children: [
            for (final (index, image) in images.indexed)
              SizedBox(
                key: ObjectKey(image),
                width: width,
                height: width / _aspectRatio,
                child: _ScreenshotTile(
                  image: MemoryImage(image.bytes),
                  label: 'Bild ${index + 1} von ${images.length}, entfernen',
                  onRemove: () => viewModel.removeImage(index),
                ),
              ),
            if (onAdd case final add?)
              SizedBox(
                width: width,
                height: width / _aspectRatio,
                child: _AddTile(loading: viewModel.isChoosing, onTap: add),
              ),
          ],
        );
      },
    );
  }
}

class _ScreenshotTile extends StatelessWidget {
  const _ScreenshotTile({
    required this.image,
    required this.label,
    required this.onRemove,
  });

  final ImageProvider image;
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.field);
    return GainerPressable(
      onTap: onRemove,
      semanticLabel: label,
      borderRadius: radius,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: colors.elevatedSurface),
            Image(
              // Bis 2048 px große Bilder nur in Kachelgröße entpacken.
              image: ResizeImage(image, width: 400),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, _, _) =>
                  Icon(CupertinoIcons.photo, color: colors.secondaryText),
            ),
            Positioned(
              top: GainerSpacing.xxs,
              right: GainerSpacing.xxs,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  size: 24,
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

class _AddTile extends StatelessWidget {
  const _AddTile({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.field);
    return GainerPressable(
      key: const ValueKey('training-import-add'),
      onTap: loading ? null : onTap,
      semanticLabel: loading ? 'Bilder werden geladen' : 'Bilder hinzufügen',
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.edge),
          borderRadius: radius,
        ),
        child: Center(
          child: loading
              ? const CupertinoActivityIndicator()
              : Icon(CupertinoIcons.add, size: 28, color: colors.accent),
        ),
      ),
    );
  }
}
