import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/models/timer/rest_timer_sound.dart';
import '../../../domain/models/timer/rest_timer_state.dart';
import '../../core/components/gainer_grouped_section.dart';
import '../../core/components/gainer_list_row.dart';
import '../../core/components/gainer_pill_button.dart';
import '../../core/components/gainer_section_header.dart';
import '../../core/components/gainer_sheet.dart';
import '../../core/components/gainer_swipe_to_delete.dart';
import '../../core/components/gainer_time_picker.dart';
import '../../core/components/gainer_toolbar_button.dart';
import '../../core/theme.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';
import 'rest_timer_settings_editor.dart';

/// Sheet „Timersound“: Liste der Töne mit Häkchen. Antippen spielt den Ton zur
/// Probe und wählt ihn; das Häkchen oben rechts schließt.
Future<void> showRestTimerSoundSheet(
  BuildContext context,
  RestTimerController controller,
) {
  return showGainerSheet<void>(
    context: context,
    builder: (_) => AnimatedBuilder(
      animation: controller,
      builder: (context, _) => _OptionSheetBody(
        title: 'Timersound',
        children: [
          GainerGroupedSection(
            children: [
              for (final sound in RestTimerSound.all)
                GainerListRow(
                  title: sound.label,
                  trailing: sound.id == controller.soundId
                      ? Icon(
                          CupertinoIcons.checkmark,
                          size: 18,
                          color: GainerDesign.colorsOf(context).primaryText,
                        )
                      : null,
                  onTap: () => controller.selectSound(sound.id),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Sheet „Timer bearbeiten“: zuerst die Pausenzeiten Aufwärmen und Normal
/// (nur mit Quelle der Vorgaben), darunter die Shortcuts: löschen, per
/// Ziehgriff sortieren und über die Minuten/Sekunden-Auswahl hinzufügen.
Future<void> showRestTimerEditSheet(
  BuildContext context,
  RestTimerController controller,
) {
  return showGainerSheet<void>(
    context: context,
    builder: (_) => AnimatedBuilder(
      animation: controller,
      builder: (context, _) => _OptionSheetBody(
        title: 'Timer bearbeiten',
        children: [
          if (controller.restSettings != null) ...[
            RestTimerSettingsEditor(controller: controller),
            const SizedBox(height: GainerSpacing.l),
            const Padding(
              padding: EdgeInsets.fromLTRB(
                GainerSpacing.m - GainerSpacing.xxs,
                0,
                GainerSpacing.m - GainerSpacing.xxs,
                GainerSpacing.xs,
              ),
              child: GainerSectionHeader(title: 'Schnellwahl'),
            ),
          ],
          _ShortcutList(controller: controller),
        ],
      ),
    ),
  );
}

/// Legt einen Shortcut mit [duration] an. Dauer außerhalb von 5 s bis
/// 30 min wird auf die Grenze gesetzt.
Future<void> addRestTimerShortcut(
  RestTimerController controller,
  Duration duration,
) => controller.addShortcut(_clampShortcut(duration.inSeconds));

int _clampShortcut(int seconds) {
  if (seconds < restTimerMinSeconds) return restTimerMinSeconds;
  if (seconds > restTimerMaxSeconds) return restTimerMaxSeconds;
  return seconds;
}

/// Vorauswahl für einen neuen Shortcut.
const restTimerNewShortcutDefault = Duration(minutes: 3);

/// Dauerwahl für einen neuen Shortcut: Minuten und Sekunden in 5-s-Schritten
/// mit Vorschlägen. Steht direkt im Sheet, nicht in einem weiteren.
class RestTimerDurationPicker extends StatelessWidget {
  const RestTimerDurationPicker({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final Duration value;
  final ValueChanged<Duration> onChanged;

  @override
  Widget build(BuildContext context) {
    // „3:00“ nach der Uhr-Regel, ohne „Minuten“ darunter; die Vorschläge
    // stehen in zwei Reihen zu drei gleich breiten Spalten.
    return GainerDurationPicker(
      value: value,
      step: const Duration(seconds: 5),
      minimum: const Duration(seconds: 5),
      maximum: const Duration(minutes: 30),
      presets: const [
        Duration(seconds: 30),
        Duration(minutes: 1),
        Duration(seconds: 90),
        Duration(minutes: 2),
        Duration(minutes: 3),
        Duration(minutes: 5),
      ],
      onChanged: onChanged,
    );
  }
}

/// Schlüssel des Häkchens oben rechts in den Unter-Sheets.
const restTimerOptionDoneKey = ValueKey('rest-timer-option-done');

/// Großer Titel links, „Fertig“ rechts oben, darunter scrollbarer Inhalt.
class _OptionSheetBody extends StatelessWidget {
  const _OptionSheetBody({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.7;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              GainerSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GainerTypography.largeTitle.copyWith(
                      color: colors.primaryText,
                    ),
                  ),
                ),
                // „Fertig“ als tonale Kopftaste (Spec 3.4); eine Fläche in
                // Textfarbe hieße Auswahl, nicht Aktion.
                GainerHeaderActionScope(
                  child: GainerPillButton(
                    key: restTimerOptionDoneKey,
                    label: 'Fertig',
                    variant: GainerPillVariant.tonal,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                0,
                GainerSpacing.m,
                GainerSpacing.m,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutList extends StatefulWidget {
  const _ShortcutList({required this.controller});

  final RestTimerController controller;

  @override
  State<_ShortcutList> createState() => _ShortcutListState();
}

class _ShortcutListState extends State<_ShortcutList> {
  /// Dauer des neuen Shortcuts, solange die Dauerwahl aufgeklappt ist.
  Duration? _draft;

  Future<void> _add(Duration duration) async {
    setState(() => _draft = null);
    await addRestTimerShortcut(widget.controller, duration);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final controller = widget.controller;
    final shortcuts = controller.shortcuts.seconds;
    final draft = _draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(GainerRadii.field),
          ),
          child: ReorderableList(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: shortcuts.length,
            onReorderItem: controller.moveShortcut,
            itemBuilder: (context, index) => _ShortcutRow(
              key: ValueKey(shortcuts[index]),
              seconds: shortcuts[index],
              index: index,
              count: shortcuts.length,
              onDelete: () => controller.removeShortcut(shortcuts[index]),
              onMove: (target) => controller.moveShortcut(index, target),
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        // „+“ klappt die Dauerwahl unter der Liste auf, statt ein weiteres
        // Sheet zu öffnen.
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: draft == null
              ? Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GainerToolbarButton(
                    icon: CupertinoIcons.plus,
                    semanticLabel: 'Shortcut hinzufügen',
                    onPressed: () =>
                        setState(() => _draft = restTimerNewShortcutDefault),
                  ),
                )
              : _NewShortcutPanel(
                  value: draft,
                  onChanged: (value) => setState(() => _draft = value),
                  onCancel: () => setState(() => _draft = null),
                  onAdd: () => _add(draft),
                ),
        ),
      ],
    );
  }
}

/// Aufgeklappte Dauerwahl im Sheet „Timer bearbeiten“.
class _NewShortcutPanel extends StatelessWidget {
  const _NewShortcutPanel({
    required this.value,
    required this.onChanged,
    required this.onCancel,
    required this.onAdd,
  });

  final Duration value;
  final ValueChanged<Duration> onChanged;
  final VoidCallback onCancel;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(GainerRadii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(GainerSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Neuer Timer',
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
            const SizedBox(height: GainerSpacing.s),
            RestTimerDurationPicker(value: value, onChanged: onChanged),
            const SizedBox(height: GainerSpacing.m),
            Row(
              children: [
                Expanded(
                  child: GainerPillButton(
                    label: 'Abbrechen',
                    variant: GainerPillVariant.tonal,
                    expand: true,
                    onPressed: onCancel,
                  ),
                ),
                const SizedBox(width: GainerSpacing.s),
                Expanded(
                  child: GainerPillButton(
                    label: 'Hinzufügen',
                    expand: true,
                    onPressed: onAdd,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({
    required this.seconds,
    required this.index,
    required this.count,
    required this.onDelete,
    required this.onMove,
    super.key,
  });

  final int seconds;
  final int index;
  final int count;
  final VoidCallback onDelete;

  /// Verschiebt den Shortcut an die Position; für VoiceOver-Aktionen.
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final label = formatRestTimerCountdown(seconds);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
        child: Row(
          children: [
            GainerDeleteMinusButton(
              semanticLabel: '$label löschen',
              onPressed: onDelete,
            ),
            Expanded(
              child: Text(
                label,
                style: GainerTypography.timer.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: '$label verschieben',
                customSemanticsActions: {
                  if (index > 0)
                    const CustomSemanticsAction(label: 'Nach oben'): () =>
                        onMove(index - 1),
                  if (index < count - 1)
                    const CustomSemanticsAction(label: 'Nach unten'): () =>
                        onMove(index + 1),
                },
                child: Padding(
                  padding: const EdgeInsets.all(GainerSpacing.xxs),
                  child: Icon(
                    CupertinoIcons.line_horizontal_3,
                    size: 22,
                    color: colors.secondaryText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dauerwähler für neue Shortcuts im Bereich 5 s bis 30 min.
