import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../../domain/models/nutrition/caffeine_sleep.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../profile/personal_data_view_model.dart' show formatCaffeineHalfLife;
import 'caffeine_curve_chart.dart';
import 'caffeine_history_chart.dart';
import 'caffeine_history_view_model.dart';
import 'caffeine_metrics_section.dart';
import 'nutrition_view_model.dart';

/// Hinweis, der immer unter der Kurve steht.
const caffeineEstimateNote =
    'Schätzung. Wie schnell Koffein abgebaut wird, ist sehr individuell '
    '(etwa 1,5 bis 9,5 Stunden Halbwertszeit). Keine medizinische Aussage.';

/// Hinweis, wenn die Tagessumme 400 mg übersteigt (BfR/EFSA).
const caffeineDailyLimitNote =
    'Mehr als 400 mg an diesem Tag. Laut BfR und EFSA sind bis 400 mg am '
    'Tag für gesunde Erwachsene unbedenklich.';

/// Zeile „Koffein“ unter dem Panel Tagesziel: Tagessumme und Restmenge zur
/// Schlafenszeit. Der Screen zeigt sie nur, wenn der Tag Koffein enthält
/// oder um 00:00 noch Restkoffein wirkt ([CaffeineCurve.visible]). Tippen
/// öffnet das Sheet.
class NutritionCaffeineRow extends StatelessWidget {
  const NutritionCaffeineRow({
    required this.curve,
    required this.onTap,
    super.key,
  });

  final CaffeineCurve curve;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GainerGroupedSection(
    children: [
      GainerListRow(
        key: const ValueKey('nutrition-caffeine-row'),
        title: 'Koffein',
        subtitle:
            'zur Schlafenszeit '
            '~${formatCaffeineMilligrams(curve.bedtimeMilligrams)}',
        value: formatCaffeineMilligrams(curve.dailyTotalMilligrams),
        showChevron: true,
        onTap: onTap,
      ),
    ],
  );
}

/// Öffnet das Koffein-Sheet des angezeigten Tags. Es folgt [viewModel],
/// damit geänderte Einstellungen sofort in der Kurve stehen. Ohne
/// [onOpenSettings] fehlt die Zeile „Einstellungen“.
Future<void> showCaffeineSheet(
  BuildContext context, {
  required NutritionViewModel viewModel,
  VoidCallback? onOpenSettings,
}) => showGainerSheet<void>(
  context: context,
  builder: (_) =>
      _CaffeineSheetHost(viewModel: viewModel, onOpenSettings: onOpenSettings),
);

/// Hält den Verlauf des Sheets ([CaffeineHistoryViewModel]) so lange, wie
/// das Sheet offen ist.
class _CaffeineSheetHost extends StatefulWidget {
  const _CaffeineSheetHost({required this.viewModel, this.onOpenSettings});

  final NutritionViewModel viewModel;
  final VoidCallback? onOpenSettings;

  @override
  State<_CaffeineSheetHost> createState() => _CaffeineSheetHostState();
}

class _CaffeineSheetHostState extends State<_CaffeineSheetHost> {
  late final CaffeineHistoryViewModel _history = CaffeineHistoryViewModel(
    repository: widget.viewModel.repository,
    selectedDate: widget.viewModel.localDate,
    settingsOf: () => widget.viewModel.caffeineSettings,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_history.load());
  }

  @override
  void dispose() {
    _history.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => switch (viewModel.caffeineCurve) {
        final curve? => CaffeineSheet(
          curve: curve,
          history: _history,
          past: viewModel.caffeineDayIsPast,
          onOpenSettings: widget.onOpenSettings,
        ),
        null => const SizedBox.shrink(),
      },
    );
  }
}

/// Inhalt des Koffein-Sheets: Tagessumme und Restmenge des gewählten Tags,
/// der wischbare Verlauf ([history]) mit seinen Kennzahlen, der
/// Tageshinweis zur Schlafenszeit, Hinweise, der einklappbare Bereich zur
/// Schlafwirkung, der Schätzungshinweis und der Weg zu den Einstellungen.
/// Scrollt bei großer Schrift. [past] markiert einen vergangenen Tag.
class CaffeineSheet extends StatelessWidget {
  const CaffeineSheet({
    required this.curve,
    required this.history,
    this.past = false,
    this.onOpenSettings,
    super.key,
  });

  final CaffeineCurve curve;
  final CaffeineHistoryViewModel history;
  final bool past;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GainerSheetHeader(title: 'Koffein'),
      Flexible(
        child: SingleChildScrollView(
          key: const ValueKey('caffeine-sheet-scroll'),
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.s,
            GainerSpacing.m,
            GainerSpacing.l,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _figures(),
              const SizedBox(height: GainerSpacing.m),
              GainerCard(
                child: CaffeineHistoryChart(history: history, selected: curve),
              ),
              CaffeineMetricsSection(history: history),
              ..._notes(),
              const SizedBox(height: GainerSpacing.m),
              const CaffeineSleepInfoSection(),
              const SizedBox(height: GainerSpacing.m),
              const _CaffeineNote(
                text: caffeineEstimateNote,
                key: _estimateKey,
              ),
              if (onOpenSettings case final open?) ...[
                const SizedBox(height: GainerSpacing.l),
                _settings(open),
              ],
            ],
          ),
        ),
      ),
    ],
  );

  static const _estimateKey = ValueKey('caffeine-estimate-note');

  Widget _figures() => GainerGroupedSection(
    children: [
      GainerListRow(
        key: const ValueKey('caffeine-daily-total'),
        title: 'Tagessumme',
        value: formatCaffeineMilligrams(curve.dailyTotalMilligrams),
      ),
      GainerListRow(
        key: const ValueKey('caffeine-bedtime-amount'),
        title:
            'Zur Schlafenszeit '
            '(${formatCaffeineMinute(curve.bedtimeMinute)})',
        value: '~${formatCaffeineMilligrams(curve.bedtimeMilligrams)}',
      ),
    ],
  );

  List<Widget> _notes() {
    final bedtime = caffeineBedtimeSentence(
      milligrams: curve.bedtimeMilligrams,
      toleranceMilligrams: curve.settings.toleranceMilligrams,
      past: past,
    );
    return [
      const SizedBox(height: GainerSpacing.m),
      _CaffeineNote(
        key: const ValueKey('caffeine-bedtime-note'),
        text: bedtime.text,
        warning: bedtime.exceeds,
        prominent: true,
      ),
      if (curve.overDailyLimit) ...[
        const SizedBox(height: GainerSpacing.m),
        const _CaffeineNote(
          key: ValueKey('caffeine-daily-limit-note'),
          text: caffeineDailyLimitNote,
          warning: true,
        ),
      ],
    ];
  }

  Widget _settings(VoidCallback open) {
    final settings = curve.settings;
    return GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('caffeine-settings'),
          title: 'Einstellungen',
          subtitle:
              'Halbwertszeit ${formatCaffeineHalfLife(settings.halfLifeHours)}'
              ' · Schlafenszeit ${settings.bedtime.format()}'
              ' · Toleranz '
              '${formatCaffeineMilligrams(settings.toleranceMilligrams)}',
          showChevron: true,
          onTap: open,
        ),
      ],
    );
  }
}

/// Hinweistext; Warnungen tragen zusätzlich ein Symbol, damit die Farbe
/// nicht allein spricht. [prominent] setzt den Text ohne Warnung in
/// Fließtextgröße.
class _CaffeineNote extends StatelessWidget {
  const _CaffeineNote({
    required this.text,
    this.warning = false,
    this.prominent = false,
    super.key,
  });

  final String text;
  final bool warning;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = warning || prominent
        ? GainerTypography.body.copyWith(color: colors.primaryText)
        : GainerTypography.footnote.copyWith(color: colors.secondaryText);
    if (!warning) return Text(text, style: style);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            CupertinoIcons.exclamationmark_triangle,
            size: MediaQuery.textScalerOf(context).scale(18),
            color: colors.warning,
          ),
        ),
        const SizedBox(width: GainerSpacing.xs),
        Flexible(child: Text(text, style: style)),
      ],
    );
  }
}

/// Einklappbarer Bereich „Wie wirkt Koffein auf den Schlaf?“ mit den
/// Studienwerten aus [CaffeineSleepInfo]. Startet bei jedem Öffnen des
/// Sheets eingeklappt; der Zustand wird nicht gespeichert.
class CaffeineSleepInfoSection extends StatefulWidget {
  const CaffeineSleepInfoSection({super.key});

  @override
  State<CaffeineSleepInfoSection> createState() =>
      _CaffeineSleepInfoSectionState();
}

class _CaffeineSleepInfoSectionState extends State<CaffeineSleepInfoSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => GainerGroupedSection(
    children: [
      GainerListRow(
        key: const ValueKey('caffeine-sleep-info'),
        title: CaffeineSleepInfo.title,
        expanded: _open,
        onTap: () {
          GainerHaptics.selection();
          setState(() => _open = !_open);
        },
      ),
      if (_open) const _CaffeineSleepInfoBody(),
    ],
  );
}

class _CaffeineSleepInfoBody extends StatelessWidget {
  const _CaffeineSleepInfoBody();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final body = GainerTypography.body.copyWith(color: colors.primaryText);
    final footnote = GainerTypography.footnote.copyWith(
      color: colors.secondaryText,
    );
    return Padding(
      key: const ValueKey('caffeine-sleep-info-body'),
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        GainerSpacing.m,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(CaffeineSleepInfo.intro, style: body),
          for (final line in CaffeineSleepInfo.effects)
            _Bullet(text: line, style: body),
          const SizedBox(height: GainerSpacing.s),
          Text(CaffeineSleepInfo.spacingIntro, style: body),
          for (final line in CaffeineSleepInfo.spacing)
            _Bullet(text: line, style: body),
          const SizedBox(height: GainerSpacing.s),
          Text(CaffeineSleepInfo.averageNote, style: footnote),
          const SizedBox(height: GainerSpacing.xs),
          Text(CaffeineSleepInfo.source, style: footnote),
        ],
      ),
    );
  }
}

/// Listenpunkt; VoiceOver liest nur den Text.
class _Bullet extends StatelessWidget {
  const _Bullet({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: GainerSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text('•', style: style)),
        const SizedBox(width: GainerSpacing.s),
        Flexible(child: Text(text, style: style)),
      ],
    ),
  );
}
