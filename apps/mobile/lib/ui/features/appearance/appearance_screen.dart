import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/services/appearance/appearance_controller.dart';
import '../../../domain/models/appearance/appearance_settings.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'appearance_texts.dart';

/// Seite „Darstellung“ in Mehr (Spec 8.3).
///
/// Ein Tipp wirkt sofort auf die ganze App, ohne Sichern und ohne
/// Animation; rückgängig ist ein Tipp auf die vorige Wahl. Die Seite hat
/// keine Hauptaktion und damit kein Signal.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({required this.controller, super.key});

  final AppearanceController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => GainerScaffold(
        title: 'Darstellung',
        children: [
          _ModeSection(
            mode: controller.value.mode,
            onChanged: (mode) => unawaited(controller.setMode(mode)),
          ),
          // Farbwelten (T2): Kennung „FARBWELT“ und die drei Panels folgen
          // hier, ihre Fußnote ergänzt die Zeilen unten.
          const SizedBox(height: GainerSpacing.l),
          const _Footnote(lines: [appearanceAccessibilityNote]),
        ],
      ),
    );
  }
}

/// Kennung „ERSCHEINUNGSBILD“, darunter „Automatisch | Hell | Dunkel“ und
/// die Fußnote. Ab Textgröße 1,5 stehen die Wahlen als drei Zeilen mit
/// Häkchen, an derselben Schwelle wie der Wert in `GainerListRow`.
class _ModeSection extends StatelessWidget {
  const _ModeSection({required this.mode, required this.onChanged});

  final AppearanceMode mode;
  final ValueChanged<AppearanceMode> onChanged;

  static bool _stacked(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(17) >= 17 * 1.5;

  @override
  Widget build(BuildContext context) {
    // VoiceOver liest erst die Überschrift, dann die Wahlen der Gruppe.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Header('Erscheinungsbild'),
          if (_stacked(context)) _rows() else _segment(),
          const SizedBox(height: GainerSpacing.xs),
          const _Footnote(lines: [appearanceSystemNote]),
        ],
      ),
    );
  }

  Widget _segment() => GainerSegmentedControl<AppearanceMode>(
    options: {
      for (final option in AppearanceMode.values)
        option: appearanceModeLabel(option),
    },
    value: mode,
    onChanged: onChanged,
  );

  Widget _rows() => GainerGroupedSection(
    children: [
      for (final option in AppearanceMode.values)
        GainerListRow(
          key: ValueKey('appearance-mode-${option.name}'),
          title: appearanceModeLabel(option),
          selected: option == mode,
          onTap: () => _selectRow(option),
        ),
    ],
  );

  /// Wie das Segment: Haptik nur bei einer neuen Wahl.
  void _selectRow(AppearanceMode option) {
    if (option == mode) return;
    unawaited(GainerHaptics.selection());
    onChanged(option);
  }
}

/// Abschnittskopf auf der Flucht der Zeilentitel, wie in
/// `GainerGroupedSection`, für VoiceOver als Überschrift.
class _Header extends StatelessWidget {
  const _Header(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m - GainerSpacing.xxs,
        0,
        GainerSpacing.m - GainerSpacing.xxs,
        GainerSpacing.xs,
      ),
      child: Semantics(header: true, child: GainerSectionHeader(title: title)),
    );
  }
}

/// Fußnote in `footnote` und Sekundärtext, eine Zeile je Hinweis.
class _Footnote extends StatelessWidget {
  const _Footnote({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final style = GainerTypography.footnote.copyWith(
      color: GainerDesign.colorsOf(context).secondaryText,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) const SizedBox(height: GainerSpacing.xxs),
            Text(lines[i], style: style),
          ],
        ],
      ),
    );
  }
}
