import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/mobility_catalog_provider.dart';
import '../../../domain/models/training/mobility_exercise.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'mobility_catalog_view.dart';

/// Auswahl einer Dehn-, Mobilitäts- oder Faszienrollen-Übung aus dem Katalog
/// mit Segment nach Art, Suche und Regionen-Filter. Liefert null, wenn ohne
/// Auswahl geschlossen wird.
Future<MobilityExercise?> showMobilityPicker(
  BuildContext context, {
  required MobilityCatalogProvider provider,
}) {
  return showGainerSheet<MobilityExercise>(
    context: context,
    heightFactor: 0.85,
    builder: (sheetContext) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerSheetHeader(title: 'Dehnen & Mobilität'),
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('mobility-picker-scroll'),
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.s,
              GainerSpacing.m,
              0,
            ),
            child: MobilityCatalogView(
              key: const ValueKey('mobility-picker'),
              provider: provider,
              onSelect: (exercise) => Navigator.of(sheetContext).pop(exercise),
            ),
          ),
        ),
      ],
    ),
  );
}
