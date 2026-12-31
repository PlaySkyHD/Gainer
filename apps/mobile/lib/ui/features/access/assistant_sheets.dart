import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Einmaliger Hinweis nach dem Start für bestehende Konten ohne verbundenen
/// Assistenten.
class AssistantHintSheet extends StatelessWidget {
  const AssistantHintSheet({
    required this.onSetUp,
    required this.onLater,
    super.key,
  });

  final VoidCallback onSetUp;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) => _AssistantSheet(
    title: 'Gainer mit deinem KI-Assistenten nutzen',
    text:
        'Frag ChatGPT oder Claude nach deinem Fortschritt oder lass dir '
        'Pläne und Trainings eintragen. Du entscheidest, ob er nur lesen '
        'oder auch eintragen darf.',
    buttons: [
      GainerPillButton(
        key: const ValueKey('assistant-hint-set-up'),
        label: 'Einrichten',
        expand: true,
        onPressed: onSetUp,
      ),
      GainerPillButton(
        key: const ValueKey('assistant-hint-later'),
        label: 'Später',
        variant: GainerPillVariant.plain,
        expand: true,
        onPressed: onLater,
      ),
    ],
  );
}

/// Auswahl „Bisherige Trainings mitbringen“: nach dem Start für neue Konten,
/// jederzeit unter „Mehr“.
class BringTrainingsSheet extends StatelessWidget {
  const BringTrainingsSheet({
    required this.onScreenshots,
    required this.onConnect,
    required this.onClose,
    required this.closeLabel,
    super.key,
  });

  final VoidCallback onScreenshots;
  final VoidCallback onConnect;
  final VoidCallback onClose;

  /// „Ohne Übernahme starten“ nach dem Start, „Schließen“ unter „Mehr“.
  final String closeLabel;

  @override
  Widget build(BuildContext context) => _AssistantSheet(
    title: 'Bisherige Trainings mitbringen',
    text: 'Übernimm deine Pläne aus einer anderen App.',
    sections: [
      GainerGroupedSection(
        header: 'Empfohlen',
        children: [
          GainerListRow(
            key: const ValueKey('bring-trainings-screenshots'),
            title: 'Aus Screenshots übernehmen',
            subtitle:
                'Gainer liest Pläne und das letzte Training aus deinen '
                'Bildern. Du prüfst alles vor dem Speichern.',
            leadingIcon: CupertinoIcons.photo_on_rectangle,
            showChevron: true,
            onTap: onScreenshots,
          ),
        ],
      ),
      GainerGroupedSection(
        header: 'Weitere Möglichkeit',
        children: [
          GainerListRow(
            key: const ValueKey('bring-trainings-assistant'),
            title: 'KI-Assistent verbinden',
            subtitle:
                'ChatGPT oder Claude trägt deine Pläne aus Screenshots ein. '
                'Einrichtung im Browser.',
            leadingIcon: CupertinoIcons.sparkles,
            showChevron: true,
            onTap: onConnect,
          ),
        ],
      ),
    ],
    buttons: [
      GainerPillButton(
        key: const ValueKey('bring-trainings-close'),
        label: closeLabel,
        variant: GainerPillVariant.plain,
        expand: true,
        onPressed: onClose,
      ),
    ],
  );
}

/// Kopf, scrollender Inhalt und unten fest stehende Tasten.
class _AssistantSheet extends StatelessWidget {
  const _AssistantSheet({
    required this.title,
    required this.text,
    required this.buttons,
    this.sections = const [],
  });

  final String title;
  final String text;
  final List<Widget> sections;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerSheetHeader(title: title),
        Flexible(
          child: SingleChildScrollView(
            key: const ValueKey('assistant-sheet-scroll'),
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              GainerSpacing.m,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  text,
                  style: GainerTypography.body.copyWith(
                    color: colors.primaryText,
                  ),
                ),
                for (final group in sections) ...[
                  const SizedBox(height: GainerSpacing.l),
                  group,
                ],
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, button) in buttons.indexed) ...[
                if (index > 0) const SizedBox(height: GainerSpacing.xs),
                button,
              ],
            ],
          ),
        ),
      ],
    );
  }
}
