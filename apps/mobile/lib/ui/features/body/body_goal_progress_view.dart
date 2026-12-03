import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/body_goal_progress.dart';
import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../training/training_today_card.dart' show TrainingDoneMark;

const _onTrackLabel = 'auf Kurs';
const _tooFewLabel = 'zu wenig Messungen';
const _reachedLabel = 'Ziel erreicht';
const _noWeightLabel = 'Kein Gewicht in den letzten 30 Tagen';
const _trendLabel = 'Trend seit Zielbeginn';

/// Geschütztes Leerzeichen und Wortverbinder: Wert und Einheit („78 kg“,
/// „26 %“) sowie Rate und Einheit („kg/“ und „Woche“) brechen bei großer
/// Schrift nicht auseinander.
const _keep = '\u00A0';
const _join = '\u2060';

/// Zeichen vor dem Statuswort; die Form trägt die Bewertung auch ohne Farbe.
enum _Mark { check, warning, done, none }

/// Ziel-Fortschritt (R5 F.2) im Gewichtspanel der Übersicht und im
/// Abschnitt „Körperziel“ des Check-ins: Rest bis zum Ziel, geschaffter
/// Anteil als Nebenskala, Bewertung mit Symbol und Wort und darunter die
/// Erklärung mit dem Trend seit Zielbeginn.
///
/// Kein Signal: Die Skala ist eine Nebenskala in `macro`, auch voll. Der
/// Trend heißt immer „Trend seit Zielbeginn“, weil der Trend-Chip daneben
/// ein anderes Fenster hat. VoiceOver liest das Ganze als ein Element.
class BodyGoalProgressView extends StatelessWidget {
  const BodyGoalProgressView({
    required this.progress,
    required this.goal,
    required this.unit,
    super.key,
  });

  final BodyGoalProgress progress;

  /// Das Ziel, aus dem [progress] gerechnet wurde (Zielgewicht, Zieldatum).
  final BodyGoalTarget goal;

  /// Kontoeinheit; gerechnet wird in kg.
  final WeightUnit unit;

  /// Schlüssel des ganzen Elements (auch für VoiceOver).
  static const panelKey = ValueKey('body-goal-progress');

  /// Haken-Quadrat bei erreichtem Ziel.
  static const doneMarkKey = ValueKey('body-goal-progress-done');

  /// Ab dieser Textgröße steht „26 % geschafft“ unter der Skala.
  static const stackFrom = 1.3;

  @override
  Widget build(BuildContext context) {
    final texts = _ProgressTexts(progress, goal, unit);
    final colors = GainerDesign.colorsOf(context);
    final achieved = progress.achievedPercent;
    final explanation = texts.explanation;
    return Semantics(
      key: panelKey,
      container: true,
      excludeSemantics: true,
      label: texts.spoken,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            texts.headline(_written),
            style: texts.quiet
                ? GainerTypography.meta.copyWith(color: colors.secondaryText)
                : GainerTypography.headline.copyWith(color: colors.primaryText),
          ),
          if (achieved != null && !texts.quiet) ...[
            const SizedBox(height: GainerSpacing.xs),
            _AchievedScale(percent: achieved),
          ],
          if (texts.word case final word?) ...[
            const SizedBox(height: GainerSpacing.xs),
            _Status(word: word, mark: texts.mark),
          ],
          if (explanation != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              explanation,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// „78 kg“ mit geschütztem Leerzeichen: Bei großer Schrift bricht die
  /// Einheit nicht allein in die nächste Zeile (Council R4 Nit 8).
  String _written(double kg) =>
      formatBodyWeight(kg, unit).replaceAll(' ', _keep);
}

/// Texte des Fortschritts, einmal für die Anzeige und einmal gesprochen.
final class _ProgressTexts {
  _ProgressTexts(this.progress, this.goal, this.unit);

  final BodyGoalProgress progress;
  final BodyGoalTarget goal;
  final WeightUnit unit;

  /// Ohne Gewicht in 30 Tagen steht nur ein leiser Hinweis.
  bool get quiet => progress.current == null;

  bool get _maintain => progress.offsetFromTargetKg != null;

  /// „noch 4,4 kg bis 78 kg“, „Ziel 78 kg erreicht“, „0,4 kg über 82 kg“;
  /// [weight] schreibt ein Gewicht aus.
  String headline(String Function(double kg) weight) {
    if (quiet) return _noWeightLabel;
    final target = weight(goal.targetWeightKg);
    if (progress.offsetFromTargetKg case final offset?) {
      final shown = formatGermanNumber(unit.fromKg(offset.abs()));
      if (shown == '0') return 'genau bei $target';
      final side = offset > 0 ? 'über' : 'unter';
      return '${weight(offset.abs())} $side $target';
    }
    if (progress.status == BodyGoalPace.reached) return 'Ziel $target erreicht';
    return 'noch ${weight(progress.remainingKg ?? 0)} bis $target';
  }

  /// Statuswort; null ohne Gewicht.
  String? get word {
    if (quiet) return null;
    return switch (progress.status) {
      BodyGoalPace.onTrack => _maintain ? 'stabil' : _onTrackLabel,
      BodyGoalPace.tooSlow =>
        goal.targetDate == null ? 'kaum Bewegung' : 'zu langsam',
      BodyGoalPace.wrongDirection =>
        _maintain ? 'entfernt sich' : 'falsche Richtung',
      BodyGoalPace.reached => _reachedLabel,
      BodyGoalPace.insufficientData => _tooFewLabel,
    };
  }

  _Mark get mark => switch (progress.status) {
    BodyGoalPace.onTrack => _Mark.check,
    BodyGoalPace.tooSlow || BodyGoalPace.wrongDirection => _Mark.warning,
    BodyGoalPace.reached => _Mark.done,
    BodyGoalPace.insufficientData => _Mark.none,
  };

  /// Erklärung unter dem Status: Trend seit Zielbeginn und nötige Rate bei
  /// „auf Kurs“ und „zu langsam“, sonst wann es eine Bewertung gibt.
  String? get explanation {
    if (quiet) return null;
    final trend = progress.rate.trendKgPerWeek;
    final required = progress.rate.requiredKgPerWeek;
    return switch (progress.status) {
      BodyGoalPace.insufficientData =>
        'Bewertung ab ${BodyGoalProgress.minWeighInDays} Messungen '
            'seit Zielbeginn',
      BodyGoalPace.onTrack || BodyGoalPace.tooSlow when trend != null => [
        '$_trendLabel ${_rate(trend)}',
        if (required != null) 'nötig$_keep${_rate(required)}',
      ].join(' · '),
      _ => null,
    };
  }

  /// „−0,29 kg/Woche“ als Einheit, die nie umbricht: geschütztes
  /// Leerzeichen vor der Einheit, Wortverbinder nach dem Schrägstrich.
  String _rate(double kgPerWeek) => formatBodyWeightTrend(
    kgPerWeek,
    unit,
    maxDecimals: 2,
  ).replaceAll(' ', _keep).replaceAll('/', '/$_join');

  /// Ein Element für VoiceOver: „Körperziel: noch 4,4 Kilogramm bis 78
  /// Kilogramm, 26 Prozent geschafft, auf Kurs“.
  String get spoken {
    final achieved = quiet ? null : progress.achievedPercent;
    return [
      'Körperziel: ${headline(_spokenWeight)}',
      if (achieved != null) '$achieved Prozent geschafft',
      ?word,
    ].join(', ');
  }

  String _spokenWeight(double kg) =>
      '${formatGermanNumber(unit.fromKg(kg))} '
      '${unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund'}';
}

/// Nebenskala mit dem geschafften Anteil, rechts „26 % geschafft“; bei
/// großer Schrift steht der Text darunter.
class _AchievedScale extends StatelessWidget {
  const _AchievedScale({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final label = Text(
      '$percent$_keep% geschafft',
      style: GainerTypography.footnote.copyWith(
        color: colors.secondaryText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final scale = GainerScale(
      key: const ValueKey('body-goal-progress-scale'),
      progress: percent / 100,
      emphasis: GainerScaleEmphasis.secondary,
      semanticsLabel: '',
    );
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >=
        BodyGoalProgressView.stackFrom;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          scale,
          const SizedBox(height: GainerSpacing.xxs),
          label,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: scale),
        const SizedBox(width: GainerSpacing.s),
        label,
      ],
    );
  }
}

/// Bewertung mit Symbol und Wort: Häkchen in Textfarbe, Warndreieck in
/// `warning`, Haken-Quadrat bei erreichtem Ziel, ohne Symbol bei zu wenig
/// Messungen.
class _Status extends StatelessWidget {
  const _Status({required this.word, required this.mark});

  final String word;
  final _Mark mark;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final strong = GainerTypography.meta.copyWith(fontWeight: FontWeight.w600);
    final Widget? symbol = switch (mark) {
      _Mark.check => Icon(
        CupertinoIcons.checkmark_alt,
        size: GainerDesign.glyph(context, 18),
        color: colors.primaryText,
      ),
      _Mark.done => const KeyedSubtree(
        key: BodyGoalProgressView.doneMarkKey,
        child: TrainingDoneMark(),
      ),
      _Mark.warning || _Mark.none => null,
    };
    if (mark == _Mark.warning) {
      return Align(
        alignment: Alignment.centerLeft,
        child: GainerWarningText(word, style: strong),
      );
    }
    final color = mark == _Mark.none
        ? colors.secondaryText
        : colors.primaryText;
    return Row(
      children: [
        if (symbol != null) ...[
          symbol,
          const SizedBox(width: GainerSpacing.xs),
        ],
        Flexible(
          child: Text(
            word,
            style: mark == _Mark.none
                ? GainerTypography.meta.copyWith(color: color)
                : strong.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
