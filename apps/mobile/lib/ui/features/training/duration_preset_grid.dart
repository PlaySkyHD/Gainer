import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'rest_timer_format.dart';

/// Vorgaben einer Dauerwahl in gleich breiten Spalten (drei je Reihe), statt
/// eines Umbruchs 4 + 2. Beschriftung nach [formatClockDuration]. Die
/// Schlüssel entsprechen denen von `GainerDurationPicker`.
class DurationPresetGrid extends StatelessWidget {
  const DurationPresetGrid({
    required this.presets,
    required this.value,
    required this.onChanged,
    this.columns = 3,
    super.key,
  });

  final List<Duration> presets;
  final Duration value;
  final ValueChanged<Duration> onChanged;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = <List<Duration>>[
      for (var start = 0; start < presets.length; start += columns)
        presets.sublist(start, (start + columns).clamp(0, presets.length)),
    ];
    // Wie die Dauerwahl darüber begrenzt, damit die Spalten auch bei großer
    // Schrift nebeneinander passen.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const SizedBox(height: GainerSpacing.xs),
            Row(
              children: [
                for (var column = 0; column < columns; column++) ...[
                  if (column > 0) const SizedBox(width: GainerSpacing.xs),
                  Expanded(
                    child: column < row.length
                        ? GainerChoiceChip(
                            key: ValueKey(
                              'gainer-duration-preset-${row[column].inSeconds}',
                            ),
                            label: formatClockDuration(row[column]),
                            selected: row[column] == value,
                            onTap: () {
                              GainerHaptics.selection();
                              onChanged(row[column]);
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
