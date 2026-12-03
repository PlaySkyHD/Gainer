import 'package:flutter/cupertino.dart';

import '../../../domain/models/release_notes/release_notes.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Sheet „Neu in Gainer X.Y.Z“: Abschnitte mit Punkten, scrollender Inhalt
/// und unten fest der primäre Button „Weiter“.
class ReleaseNotesSheet extends StatelessWidget {
  const ReleaseNotesSheet({
    required this.notes,
    required this.onContinue,
    super.key,
  });

  final ReleaseNotes notes;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerSheetHeader(title: 'Neu in Gainer ${notes.version}'),
        Flexible(
          child: SingleChildScrollView(
            key: const ValueKey('release-notes-scroll'),
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              GainerSpacing.m,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, section) in notes.sections.indexed)
                  Padding(
                    padding: EdgeInsets.only(
                      top: index == 0 ? 0 : GainerSpacing.l,
                    ),
                    child: _ReleaseNotesSection(section: section),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.m,
            GainerSpacing.m,
          ),
          child: GainerPillButton(
            key: const ValueKey('release-notes-continue'),
            label: 'Weiter',
            expand: true,
            onPressed: onContinue,
          ),
        ),
      ],
    );
  }
}

class _ReleaseNotesSection extends StatelessWidget {
  const _ReleaseNotesSection({required this.section});

  final ReleaseNotesSection section;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final body = GainerTypography.body.copyWith(color: colors.primaryText);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            section.title,
            style: GainerTypography.headline.copyWith(
              color: colors.primaryText,
            ),
          ),
        ),
        for (final item in section.items)
          Padding(
            padding: const EdgeInsets.only(top: GainerSpacing.xs),
            // Ein Element je Punkt; VoiceOver liest den Text ohne „•“.
            child: Semantics(
              container: true,
              label: item,
              excludeSemantics: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•', style: body),
                  const SizedBox(width: GainerSpacing.xs),
                  Expanded(child: Text(item, style: body)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
