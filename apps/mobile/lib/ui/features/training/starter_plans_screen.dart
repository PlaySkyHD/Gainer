import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/starter_plans.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'active_workout_controller.dart';
import 'plan_editor_screen.dart';

const _missingCatalog =
    'Der Übungskatalog ist noch nicht geladen. '
    'Verbinde dich einmal mit dem Internet.';

/// Öffnet „Startplan wählen“ im aktuellen Tab und bestätigt danach eine
/// Übernahme. Beendet sich, wenn die Seite geschlossen ist.
Future<void> openStarterPlans(
  BuildContext context, {
  required TrainingLogRepository repository,
  required ActiveWorkoutController activeWorkout,
}) async {
  final adopted = await Navigator.of(context).push<bool>(
    CupertinoPageRoute<bool>(
      builder: (_) => StarterPlansScreen(
        repository: repository,
        activeWorkout: activeWorkout,
      ),
    ),
  );
  if (adopted != true || !context.mounted) return;
  unawaited(showGainerConfirmation(context, 'Startplan übernommen'));
}

/// Seite „Startplan wählen“: drei Programme zur Auswahl, darunter die
/// Vorschau der Pläne, fest am unteren Rand die Übernahme und „Selbst
/// zusammenstellen“. Schließt mit `true` nach einer Übernahme.
class StarterPlansScreen extends StatefulWidget {
  const StarterPlansScreen({
    required this.repository,
    required this.activeWorkout,
    super.key,
  });

  final TrainingLogRepository repository;
  final ActiveWorkoutController activeWorkout;

  @override
  State<StarterPlansScreen> createState() => _StarterPlansScreenState();
}

class _StarterPlansScreenState extends State<StarterPlansScreen> {
  StarterProgram _program = StarterProgram.fullBody;

  /// Programme, deren Übungen alle auf dem Gerät liegen.
  Set<StarterProgram> _available = const {};
  bool _hasRhythm = false;
  bool _loading = true;

  /// Der erste Ladeversuch ist vorbei.
  bool _checked = false;
  bool _loadFailed = false;
  bool _adopting = false;
  String? _error;

  /// Zählt Fehlversuche, damit derselbe Fehler erneut angesagt wird.
  int _failures = 0;

  bool get _catalogMissing =>
      _checked && !_loadFailed && !_available.contains(_program);

  bool get _canAdopt =>
      _checked && !_loading && !_loadFailed && !_catalogMissing && !_adopting;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rhythm = await widget.repository.schedule.read();
      var available = await _readAvailable();
      if (available.length < StarterProgram.values.length) {
        await _refreshCatalog();
        available = await _readAvailable();
      }
      if (!mounted) return;
      setState(() {
        _hasRhythm = rhythm != null;
        _available = available;
        _loadFailed = false;
        _loading = false;
        _checked = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _loading = false;
        _checked = true;
      });
    }
  }

  Future<Set<StarterProgram>> _readAvailable() async => {
    for (final program in StarterProgram.values)
      if (await widget.repository.hasStarterExercises(program)) program,
  };

  Future<void> _refreshCatalog() async {
    try {
      await widget.repository.catalog.loadBaseCatalog();
    } catch (_) {
      // Offline: Die Seite sagt, dass der Katalog fehlt.
    }
  }

  void _select(StarterProgram program) => setState(() {
    _program = program;
    _error = null;
  });

  Future<void> _adopt() async {
    if (!_canAdopt) return;
    setState(() {
      _adopting = true;
      _error = null;
    });
    try {
      await widget.repository.adoptStarterPlans(_program);
    } on StarterCatalogMissingException {
      if (!mounted) return;
      setState(() {
        _adopting = false;
        _available = const {};
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _adopting = false;
        _failures++;
        _error = 'Der Startplan konnte nicht übernommen werden.';
      });
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  /// Öffnet den leeren Planeditor. Entsteht dort ein Plan, ist die Wahl
  /// getroffen, und die Seite schließt mit.
  Future<void> _composeOwn() async {
    final navigator = Navigator.of(context);
    final before = _planIds();
    await navigator.push<void>(
      CupertinoPageRoute<void>(
        builder: (_) => PlanEditorScreen(
          repository: widget.repository,
          activeWorkout: widget.activeWorkout,
        ),
      ),
    );
    final known = await before;
    final after = await _planIds();
    if (!mounted || known == null || after == null) return;
    if (after.difference(known).isEmpty) return;
    navigator.pop();
  }

  Future<Set<String>?> _planIds() async {
    try {
      return {
        for (final plan in await widget.repository.readPlans()) plan.planId,
      };
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_adopting,
      child: ColoredBox(
        color: GainerDesign.colorsOf(context).background,
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Expanded(
                child: GainerScaffold(
                  title: 'Startplan wählen',
                  children: _content(context),
                ),
              ),
              // Bei sehr großer Schrift scrollt die Leiste in sich, statt die
              // Programme zu verdrängen oder überzulaufen.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * 0.55,
                ),
                child: _actions(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) => [
    if (_loadFailed || _catalogMissing) ...[
      GainerCard(
        child: GainerLoadError(
          message: _loadFailed
              ? 'Die Startpläne konnten nicht geladen werden.'
              : _missingCatalog,
          retryKey: const ValueKey('starter-plans-retry'),
          isLoading: _loading,
          onRetry: _load,
        ),
      ),
      const SizedBox(height: GainerSpacing.m),
    ],
    for (final (index, program) in StarterProgram.values.indexed) ...[
      _ProgramPanel(
        key: ValueKey('starter-program-${program.name}'),
        program: program,
        selected: program == _program,
        position: '${index + 1} von ${StarterProgram.values.length}',
        onTap: _adopting ? null : () => _select(program),
      ),
      const SizedBox(height: GainerSpacing.panelGap),
    ],
    const SizedBox(height: GainerSpacing.xs),
    for (final plan in _program.plans) _PlanPreview(plan: plan),
  ];

  Widget _actions(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final error = _error;
    return SingleChildScrollView(
      reverse: true,
      // Unten läuft der Inhalt weich unter der Tableiste aus; die Tasten
      // bleiben darüber.
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        GainerSpacing.l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null)
            GainerErrorText(
              error,
              occurrence: _failures,
              padding: const EdgeInsets.only(bottom: GainerSpacing.s),
            ),
          if (_hasRhythm)
            Semantics(
              container: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: GainerSpacing.s),
                child: Text(
                  'Dein Rhythmus bleibt unverändert.',
                  style: GainerTypography.meta.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ),
            ),
          GainerPillButton(
            key: const ValueKey('starter-plans-adopt'),
            label: _hasRhythm
                ? 'Pläne übernehmen'
                : 'Pläne und Reihenfolge übernehmen',
            expand: true,
            isLoading: _adopting || _loading,
            onPressed: _canAdopt ? _adopt : null,
          ),
          const SizedBox(height: GainerSpacing.xs),
          GainerTextAction(
            key: const ValueKey('starter-plans-own'),
            label: 'Selbst zusammenstellen',
            chevron: true,
            onPressed: _adopting ? null : _composeOwn,
          ),
        ],
      ),
    );
  }
}

/// Wählbares Programm: Name, Tage je Woche und Pläne. Die Auswahl zeigt der
/// Rahmen wie bei Chip und Segment.
class _ProgramPanel extends StatelessWidget {
  const _ProgramPanel({
    required this.program,
    required this.selected,
    required this.position,
    required this.onTap,
    super.key,
  });

  final StarterProgram program;
  final bool selected;

  /// „1 von 3“ für VoiceOver.
  final String position;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.panel);
    final secondary = GainerTypography.meta.copyWith(
      color: colors.secondaryText,
    );
    return GainerPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: '${program.title}, ${program.spokenDays}, $position',
      borderRadius: radius,
      child: Container(
        padding: GainerSpacing.panelPadding,
        decoration: BoxDecoration(
          color: selected ? colors.selectionFill : colors.surface,
          border: Border.all(
            color: selected ? colors.selectionFill : colors.edge,
          ),
          borderRadius: radius,
        ),
        foregroundDecoration: GainerSelection.frame(
          colors,
          selected: selected,
          radius: radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              program.title,
              style: GainerTypography.headline.copyWith(
                color: colors.primaryText,
              ),
            ),
            const SizedBox(height: GainerSpacing.xxs),
            Text(program.days, style: secondary),
            const SizedBox(height: GainerSpacing.xxs),
            Text(program.summary, style: secondary),
          ],
        ),
      ),
    );
  }
}

/// „Ganzkörper A: Kniebeugen 3 × 6–12 · …“, für VoiceOver ein Element.
class _PlanPreview extends StatelessWidget {
  const _PlanPreview({required this.plan});

  final StarterPlan plan;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.s),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${plan.name}: ',
              style: GainerTypography.meta.copyWith(
                color: colors.primaryText,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(
              text: plan.exercises.map((item) => item.preview).join(' · '),
            ),
          ],
        ),
        style: GainerTypography.meta.copyWith(color: colors.secondaryText),
      ),
    );
  }
}
