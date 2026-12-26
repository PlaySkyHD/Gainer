import 'package:flutter/cupertino.dart';

import '../../../data/repositories/nutrition/bls_food_catalog.dart';
import '../../../data/repositories/nutrition/caffeine_reference_values.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'font_license_screen.dart';

/// Namensnennung nach CC BY-SA 4.0, Abschnitt 3; ausführlich in
/// `assets/exercises/LICENSE.txt`.
const _drawingAttribution =
    'Originalzeichnungen von Everkinetic (github.com/everkinetic/data), '
    'bearbeitet von Bryl Lim (© 2026, github.com/bryllim/workout-guide). '
    'Lizenz: Creative Commons Attribution-ShareAlike 4.0 International '
    '(creativecommons.org/licenses/by-sa/4.0), ohne Gewährleistung. Für '
    'Gainer ausgewählt, an die Farbwelt angepasst und in der Größe '
    'angeglichen.\n\n'
    'Du darfst diese Zeichnungen unter derselben Lizenz kopieren, ändern und '
    'weitergeben, auch aus der App heraus. Für die Zeichnungen geht diese '
    'Lizenz den Nutzungsbedingungen der App vor. Die Dateien liegen offen unter '
    'github.com/PlaySkyHD/Gainer, Ordner apps/mobile/assets/exercises.';

/// Quellen und Lizenzen der mitgelieferten und abgefragten Lebensmitteldaten,
/// der Übungszeichnungen sowie der gebündelten Schriften Geist und Geist Mono.
class LicensesScreen extends StatelessWidget {
  const LicensesScreen({super.key});

  @override
  Widget build(BuildContext context) => GainerScaffold(
    title: 'Lizenzen',
    children: [
      const GainerGroupedSection(
        header: 'Lebensmittel (BLS)',
        footer: BlsFoodCatalog.attribution,
        children: [
          GainerListRow(
            key: ValueKey('licenses-bls'),
            title: 'Bundeslebensmittelschlüssel 4.0',
            subtitle: 'Max Rubner-Institut · CC BY 4.0',
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      const GainerGroupedSection(
        header: 'Koffein',
        footer: caffeineReferenceSource,
        children: [
          GainerListRow(
            key: ValueKey('licenses-caffeine'),
            title: 'BfR-FAQ Koffein',
            subtitle: 'Stand 05/2026 · nach EFSA 2015',
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      // Die Quelle nennt die Zeile darunter; der Kopf bleibt als Kennung
      // kurz (Spec 4.3).
      const GainerGroupedSection(
        header: 'Produkte',
        footer:
            'Produktdaten von Open Food Facts (openfoodfacts.org), '
            'Open Database License (ODbL); einzelne Inhalte unter der '
            'Database Contents License.',
        children: [
          GainerListRow(
            key: ValueKey('licenses-open-food-facts'),
            title: 'Open Food Facts',
            subtitle: 'ODbL 1.0',
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      const GainerGroupedSection(
        header: 'Übungen',
        footer: _drawingAttribution,
        children: [
          GainerListRow(
            key: ValueKey('licenses-exercise-drawings'),
            title: 'Übungszeichnungen',
            subtitle: 'Everkinetic, Bryl Lim · CC BY-SA 4.0',
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Schriften',
        footer:
            'Schriften der App von The Geist Project Authors '
            '(github.com/vercel/geist-font), unverändert mitgeliefert.',
        children: [
          GainerListRow(
            key: const ValueKey('licenses-geist'),
            title: 'Geist und Geist Mono',
            subtitle: 'SIL Open Font License 1.1',
            showChevron: true,
            onTap: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => const FontLicenseScreen(),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
