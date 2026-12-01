import 'package:flutter/cupertino.dart';

import '../../../data/repositories/profile/personal_data.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'personal_data_view_model.dart';

/// Kompakte Karte oben auf der Übersicht, solange Pflichtangaben fehlen: eine
/// Zeile mit Pfeil, nicht wegwischbar. Verschwindet, sobald alles eingetragen
/// ist.
class PersonalDataHintCard extends StatelessWidget {
  const PersonalDataHintCard({
    required this.personalData,
    required this.onOpen,
    super.key,
  });

  final PersonalData personalData;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PersonalDataState>(
      valueListenable: personalData.state,
      builder: (context, state, _) {
        final missing = state.missingRequired;
        if (missing.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: GainerSpacing.m),
          child: GainerGroupedSection(
            children: [
              GainerListRow(
                key: const ValueKey('personal-data-hint'),
                title: personalDataMissingText(missing),
                leadingIcon: CupertinoIcons.person_crop_circle_badge_exclam,
                showChevron: true,
                onTap: onOpen,
              ),
            ],
          ),
        );
      },
    );
  }
}
