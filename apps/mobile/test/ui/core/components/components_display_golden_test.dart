import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/components/gainer_display_window.dart';
import 'package:gainer_mobile/ui/core/components/gainer_readout.dart';
import 'package:gainer_mobile/ui/core/components/gainer_scale.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'display_harness.dart';

/// Abnahme der b2-Bausteine (Spec 6.3): Tasten, Anzeigen, Skalen,
/// Anzeigefenster, Bestätigung, Fehler und Warnung, Felder und die
/// Ernährungs-Zusammenfassung, je Hell, Dunkel, Hell HC, Dunkel HC und
/// Textgröße 2,0.
void main() {
  expectDisplayGoldens(
    'keys',
    () => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerPillButton(label: 'Sichern', expand: true, onPressed: () {}),
        const SizedBox(height: GainerSpacing.xs),
        GainerPillButton(
          label: 'Pause starten',
          icon: CupertinoIcons.timer,
          variant: GainerPillVariant.tonal,
          expand: true,
          onPressed: () {},
        ),
        const SizedBox(height: GainerSpacing.xs),
        GainerPillButton(
          label: 'Löschen',
          variant: GainerPillVariant.destructive,
          expand: true,
          onPressed: () {},
        ),
        const SizedBox(height: GainerSpacing.xs),
        // Deaktiviert: Feld mit Platzhalterschrift, ohne Signal.
        const GainerPillButton(
          label: 'Hinzufügen',
          expand: true,
          onPressed: null,
        ),
        const SizedBox(height: GainerSpacing.xs),
        Wrap(
          spacing: GainerSpacing.xs,
          runSpacing: GainerSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            GainerPillButton(
              label: 'Sichern',
              isLoading: true,
              onPressed: () {},
            ),
            GainerPillButton(
              label: 'Abbrechen',
              variant: GainerPillVariant.plain,
              onPressed: () {},
            ),
            GainerHeaderActionScope(
              child: GainerPillButton(label: 'Fertig', onPressed: () {}),
            ),
            GainerHeaderActionScope(
              child: GainerPillButton(
                label: 'Bearbeiten',
                variant: GainerPillVariant.tonal,
                onPressed: () {},
              ),
            ),
          ],
        ),
      ],
    ),
    // Der Spinner läuft endlos; ein Bild genügt.
    settle: false,
  );

  expectDisplayGoldens(
    'scales',
    () => const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerScale(progress: 0, semanticsLabel: '0 %'),
        SizedBox(height: GainerSpacing.m),
        GainerScale(
          progress: 0.527,
          endLabel: '2.400 Ziel',
          semanticsLabel: '1.264 von 2.400 Kilokalorien',
        ),
        SizedBox(height: GainerSpacing.m),
        GainerScale(progress: 1, semanticsLabel: '100 %'),
        SizedBox(height: GainerSpacing.m),
        // Über Ziel: Warnfüllung mit Kerbe, Zeiger am Ende.
        GainerScale(progress: 1.13, semanticsLabel: '113 %'),
        SizedBox(height: GainerSpacing.m),
        GainerScale(
          progress: 0.4,
          emphasis: GainerScaleEmphasis.secondary,
          semanticsLabel: 'Protein',
        ),
        SizedBox(height: GainerSpacing.m),
        GainerScale(
          progress: 1.2,
          emphasis: GainerScaleEmphasis.secondary,
          semanticsLabel: 'Fett über Ziel',
        ),
        SizedBox(height: GainerSpacing.m),
        GainerScale(
          progress: 0.5,
          emphasis: GainerScaleEmphasis.segmented,
          segments: 6,
          semanticsLabel: '1:30 von 3:00',
        ),
      ],
    ),
  );

  expectDisplayGoldens(
    'readouts',
    () => const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GainerReadout(
          value: '82,4',
          unit: 'kg',
          size: GainerReadoutSize.hero,
          semanticsLabel: '82,4 Kilogramm',
        ),
        GainerReadout(
          value: '82,5',
          unit: 'kg',
          size: GainerReadoutSize.hero,
          placeholder: true,
          semanticsLabel: 'zuletzt 82,5 Kilogramm',
        ),
        GainerReadout(
          value: '1:24',
          size: GainerReadoutSize.xl,
          animate: false,
          semanticsLabel: '1 Minute 24 Sekunden',
        ),
        GainerReadout(
          value: '1.136',
          unit: 'kcal',
          size: GainerReadoutSize.xl,
          semanticsLabel: '1.136 Kilokalorien übrig',
        ),
        GainerReadout(
          value: '75',
          unit: 'kg',
          size: GainerReadoutSize.m,
          semanticsLabel: '75 Kilogramm',
        ),
        GainerReadout(
          value: '1.264',
          size: GainerReadoutSize.s,
          semanticsLabel: '1.264',
        ),
      ],
    ),
  );

  expectDisplayGoldens(
    'messages',
    () => const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Fehler mit Achteck neben Warnung mit Dreieck (Rev. 2).
        GainerErrorText('Gewicht ist erforderlich.', haptic: false),
        SizedBox(height: GainerSpacing.s),
        GainerWarningText('Deutlich anders als zuletzt (82,5 kg)'),
        SizedBox(height: GainerSpacing.s),
        GainerWarningText('12 g über Ziel', style: GainerTypography.footnote),
      ],
    ),
  );

  expectDisplayGoldens(
    'fields',
    () => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerTextFieldRow(
          label: 'Gewicht',
          unit: 'kg',
          placeholder: '82,5',
        ),
        const GainerTextFieldRow(
          label: 'Name',
          placeholder: 'Lebensmittel',
          errorText: 'Bitte einen Namen eingeben.',
        ),
        const SizedBox(height: GainerSpacing.s),
        GainerSearchField(
          placeholder: 'Lebensmittel oder Marke',
          onScanBarcode: () {},
        ),
        const SizedBox(height: GainerSpacing.s),
        GainerNumericAccessoryBar(
          onPrevious: () {},
          onDone: () {},
          onHideKeyboard: () {},
        ),
      ],
    ),
  );

  expectDisplayGoldens(
    'summary',
    () => const SingleChildScrollView(
      child: GainerNutritionSummary(
        eaten: '1.264',
        target: '2.400',
        remaining: '1.136',
        progress: 0.527,
        secondary: 'Ballaststoffe nicht erfasst · Salz nicht erfasst',
        macros: [
          GainerMacroValue(
            name: 'Protein',
            value: '105 / 165 g',
            target: 105 / 165,
            remaining: 'noch 60 g',
          ),
          GainerMacroValue(
            name: 'Kohlenhydrate',
            value: '161 / 260 g',
            target: 161 / 260,
            remaining: 'noch 99 g',
          ),
          GainerMacroValue(
            name: 'Fett',
            value: '87 / 75 g',
            target: 87 / 75,
            exceeded: true,
            remaining: '12 g über Ziel',
          ),
        ],
      ),
    ),
    size: const Size(390, 760),
  );

  expectDisplayGoldens(
    'window',
    () => Align(
      alignment: Alignment.bottomCenter,
      child: GainerDisplayWindow(
        padding: const EdgeInsets.all(GainerSpacing.m),
        child: Builder(
          builder: (context) {
            final colors = GainerDesign.colorsOf(context);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const GainerScale(
                  progress: 0.53,
                  emphasis: GainerScaleEmphasis.segmented,
                  segments: 6,
                  semanticsLabel: '1:24 von 3:00',
                ),
                const SizedBox(height: GainerSpacing.s),
                Text(
                  'Pause',
                  style: GainerTypography.footnote.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
                const GainerReadout(
                  value: '1:24',
                  size: GainerReadoutSize.xl,
                  animate: false,
                  semanticsLabel: '1 Minute 24 Sekunden',
                ),
                const SizedBox(height: GainerSpacing.s),
                GainerPillButton(
                  label: '+15 s',
                  variant: GainerPillVariant.tonal,
                  onPressed: () {},
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  expectDisplayGoldens(
    'confirmation',
    () => const _ConfirmOnStart(),
    size: const Size(390, 240),
    after: (tester) async {
      // Haltezeit und Ausblenden laufen aus, damit kein Timer offen bleibt.
      await tester.pump(gainerConfirmationDuration);
      await tester.pumpAndSettle();
    },
  );
}

/// Zeigt beim Start eine Bestätigung, wie nach „Sichern“.
class _ConfirmOnStart extends StatefulWidget {
  const _ConfirmOnStart();

  @override
  State<_ConfirmOnStart> createState() => _ConfirmOnStartState();
}

class _ConfirmOnStartState extends State<_ConfirmOnStart> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showGainerConfirmation(context, 'Gespeichert');
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
