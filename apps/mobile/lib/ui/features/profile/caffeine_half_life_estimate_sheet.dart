import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/caffeine_half_life_estimate.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Öffnet den Assistenten „Halbwertszeit schätzen“. Liefert die übernommene
/// Halbwertszeit oder null bei Abbrechen und Wischen.
Future<double?> showCaffeineHalfLifeEstimate(
  BuildContext context, {
  required double current,
  required Future<String?> Function(double hours) onSave,
}) => showGainerSheet<double>(
  context: context,
  builder: (_) =>
      CaffeineHalfLifeEstimateSheet(current: current, onSave: onSave),
);

/// Zwei Ja/Nein-Fragen, Ergebnis mit Hinweis und Quellen. Die Antworten
/// leben nur im State dieses Sheets; gespeichert wird allein die
/// Halbwertszeit über [onSave].
class CaffeineHalfLifeEstimateSheet extends StatefulWidget {
  const CaffeineHalfLifeEstimateSheet({
    required this.current,
    required this.onSave,
    super.key,
  });

  /// Wirksame gespeicherte Halbwertszeit; bei gleichem Ergebnis wird nicht
  /// gespeichert.
  final double current;

  /// Speichert die Halbwertszeit; liefert einen Fehlertext oder null.
  final Future<String?> Function(double hours) onSave;

  @override
  State<CaffeineHalfLifeEstimateSheet> createState() =>
      _CaffeineHalfLifeEstimateSheetState();
}

class _CaffeineHalfLifeEstimateSheetState
    extends State<CaffeineHalfLifeEstimateSheet> {
  static const _answers = {true: 'Ja', false: 'Nein'};

  bool? _smokes;
  bool? _oralContraceptive;
  bool _showSources = false;
  bool _saving = false;
  String? _error;

  double? get _estimate => switch ((_smokes, _oralContraceptive)) {
    (final bool smokes, final bool pill) => CaffeineHalfLifeEstimate.estimate(
      smokes: smokes,
      oralContraceptive: pill,
    ),
    _ => null,
  };

  Future<void> _apply(double hours) async {
    if (hours == widget.current) {
      Navigator.of(context).pop(hours);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(hours);
    // Weggewischt während des Speicherns: Das Sheet ist schon zu, ein pop
    // schlösse das Sheet darunter.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    if (error == null) {
      Navigator.of(context).pop(hours);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final estimate = _estimate;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: GainerSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(
            title: 'Halbwertszeit schätzen',
            leading: GainerToolbarButton(
              key: const ValueKey('caffeine-estimate-cancel'),
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Abbrechen',
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
            ),
            trailing: GainerPillButton(
              key: const ValueKey('caffeine-estimate-apply'),
              label: 'Übernehmen',
              compact: true,
              isLoading: _saving,
              onPressed: estimate == null || _saving
                  ? null
                  : () => _apply(estimate),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.m,
              GainerSpacing.m,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error case final message?)
                  GainerErrorText(
                    message,
                    padding: const EdgeInsets.only(bottom: GainerSpacing.s),
                  ),
                const _Footnote(
                  'Zwei Fragen für einen groben Richtwert. Deine Antworten '
                  'werden nicht gespeichert.',
                ),
                _Question(
                  key: const ValueKey('caffeine-estimate-smoking'),
                  question: 'Rauchst du regelmäßig?',
                  value: _smokes,
                  options: _answers,
                  onChanged: (value) => setState(() => _smokes = value),
                ),
                _Question(
                  key: const ValueKey('caffeine-estimate-pill'),
                  question:
                      'Nimmst du die Pille (hormonelle Verhütung zum '
                      'Einnehmen)?',
                  value: _oralContraceptive,
                  options: _answers,
                  onChanged: (value) =>
                      setState(() => _oralContraceptive = value),
                ),
                if (estimate != null) _Result(hours: estimate),
                const SizedBox(height: GainerSpacing.m),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GainerTextAction(
                    key: const ValueKey('caffeine-estimate-sources'),
                    label: _showSources ? 'Quellen ausblenden' : 'Quellen',
                    onPressed: () =>
                        setState(() => _showSources = !_showSources),
                  ),
                ),
                if (_showSources)
                  const _Footnote(
                    'Rauchen × 0,65, Pille × 1,5, beides multipliziert, '
                    'Basis 5 Stunden. Quellen: ',
                    sources: true,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Frage über einer Ja/Nein-Auswahl ohne Vorauswahl; VoiceOver liest die
/// Frage vor jedem Segment.
class _Question extends StatelessWidget {
  const _Question({
    required this.question,
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
  });

  final String question;
  final bool? value;
  final Map<bool, String> options;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Text(
              question,
              style: GainerTypography.body.copyWith(color: colors.primaryText),
            ),
          ),
          const SizedBox(height: GainerSpacing.xs),
          GainerSegmentedControl<bool>(
            options: options,
            value: value,
            onChanged: onChanged,
            semanticsGroupLabel: question,
          ),
        ],
      ),
    );
  }
}

/// Ergebnis und Hinweis, für VoiceOver ein Element.
class _Result extends StatelessWidget {
  const _Result({required this.hours});

  final double hours;

  static const _notice =
      'Schätzung. Wie schnell Koffein abgebaut wird, ist sehr individuell, '
      'vor allem durch die Genetik. Keine medizinische Aussage.';

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final result =
        'Geschätzte Halbwertszeit: ${formatGermanNumber(hours)} '
        'Stunden';
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.l),
      child: Semantics(
        container: true,
        label: '$result. $_notice',
        excludeSemantics: true,
        child: GainerCard(
          key: const ValueKey('caffeine-estimate-result'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                result,
                style: GainerTypography.headline.copyWith(
                  color: colors.primaryText,
                ),
              ),
              const SizedBox(height: GainerSpacing.xs),
              const _Footnote(_notice),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fußnote in Sekundärtext; mit [sources] folgt die Quellenliste.
class _Footnote extends StatelessWidget {
  const _Footnote(this.text, {this.sources = false});

  final String text;
  final bool sources;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: EdgeInsets.only(top: sources ? GainerSpacing.xs : 0),
      child: Text(
        sources ? '$text${caffeineHalfLifeSources.join('; ')}.' : text,
        key: sources ? const ValueKey('caffeine-estimate-source-list') : null,
        style: GainerTypography.footnote.copyWith(color: colors.secondaryText),
      ),
    );
  }
}
