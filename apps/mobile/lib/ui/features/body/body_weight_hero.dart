import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';

/// Kopf des Check-in-Tabs ohne Dashboard: Panel mit Kennung „GEWICHT“, das
/// zuletzt eingetragene Gewicht als Anzeige, sein Tag und das Zielgewicht.
/// Zeigt nur gespeicherte Werte.
///
/// Ist heute gewogen, ersetzt [header] („Heute erfasst“ mit „Bearbeiten“)
/// die Kennung und den Tag; die Kopfzeile liest das Gewicht vor, die
/// Anzeige schweigt (Council R4 N4).
class BodyWeightHero extends StatelessWidget {
  const BodyWeightHero({
    required this.latestWeightKg,
    required this.latestDate,
    required this.today,
    required this.unit,
    this.targetWeightKg,
    this.header,
    super.key,
  });

  /// Gewicht des jüngsten Check-ins; `null` ohne Check-in.
  final double? latestWeightKg;

  /// Tag dieses Check-ins.
  final DateTime? latestDate;
  final DateTime today;
  final WeightUnit unit;
  final double? targetWeightKg;

  /// Kopfzeile statt der Kennung, wenn heute gewogen ist.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final weight = latestWeightKg;
    final head = header;
    final details = [
      ?_dateText(),
      if (targetWeightKg case final target?)
        'Ziel ${formatBodyWeight(target, unit)}',
    ].join(' · ');
    final Widget figure = switch (weight) {
      null => Text(
        'Noch kein Gewicht',
        style: GainerTypography.body.copyWith(color: colors.secondaryText),
      ),
      // Unter der Kopfzeile liest diese das Gewicht vor.
      final kg when head != null => ExcludeSemantics(child: _figure(kg)),
      final kg => _figure(kg),
    };
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        figure,
        if (details.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            details,
            style: GainerTypography.meta.copyWith(color: colors.secondaryText),
          ),
        ],
      ],
    );
    return SizedBox(
      width: double.infinity,
      child: GainerCard(
        key: const ValueKey('body-weight-hero'),
        header: head == null
            ? const GainerPanelHeader(kennung: 'Gewicht')
            : null,
        child: head == null ? content : _withHeader(head, content),
      ),
    );
  }

  /// „Heute“, „Gestern“ bzw. „Zuletzt …“; unter der Kopfzeile „Heute
  /// erfasst“ nichts.
  String? _dateText() {
    final date = latestDate;
    if (date == null || header != null) return null;
    final relative = formatGermanRelativeDate(date, today: today);
    return relative == 'Heute' || relative == 'Gestern'
        ? relative
        : 'Zuletzt $relative';
  }

  /// Kopfzeile „Heute erfasst“ über dem Inhalt. Der Inhalt ist ein eigener
  /// Knoten, damit VoiceOver die Kopfzeile zuerst liest.
  static Widget _withHeader(Widget head, Widget content) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      head,
      const SizedBox(height: GainerSpacing.s),
      Semantics(container: true, child: content),
    ],
  );

  /// „82,4 kg“ als Anzeige (Spec 4.2, `readoutXL`), gelesen als „82,4
  /// Kilogramm“.
  Widget _figure(double kilograms) {
    final value = formatGermanNumber(unit.fromKg(kilograms));
    final spoken = unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund';
    return GainerReadout(
      value: value,
      unit: unit.label,
      size: GainerReadoutSize.xl,
      semanticsLabel: '$value $spoken',
    );
  }
}
