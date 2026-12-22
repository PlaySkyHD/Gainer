import 'package:flutter/cupertino.dart';

import '../../../data/services/native/reminder_scheduler.dart';
import '../../core/components/components.dart';
import 'reminders_screen.dart';

/// Gruppe „Mitteilungen“ in „Mehr“ mit der Zahl aktiver Erinnerungen.
class RemindersMoreSection extends StatelessWidget {
  const RemindersMoreSection({required this.scheduler, super.key});

  final ReminderScheduler scheduler;

  @override
  Widget build(BuildContext context) => GainerGroupedSection(
    header: 'Mitteilungen',
    children: [
      ValueListenableBuilder<ReminderState>(
        valueListenable: scheduler.state,
        builder: (context, state, _) => GainerListRow(
          key: const ValueKey('more-reminders'),
          title: 'Erinnerungen',
          leadingIcon: CupertinoIcons.bell,
          value: switch (state.activeCount) {
            0 => 'Aus',
            final count => '$count',
          },
          showChevron: true,
          onTap: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => RemindersScreen(scheduler: scheduler),
            ),
          ),
        ),
      ),
    ],
  );
}
