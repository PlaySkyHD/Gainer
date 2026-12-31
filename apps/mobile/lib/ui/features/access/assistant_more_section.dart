import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/connectors/assistant_connections.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';
import '../../core/view_models/mobile_shell_view_model.dart';
import '../training_import/training_import_screen.dart';
import 'assistant_sheets.dart';
import 'connected_apps_screen.dart';
import 'connector_guide_screen.dart';

enum _BringChoice { screenshots, assistant, close }

/// Gruppe „KI-Assistent“ in „Mehr“: Stand der Verbindung und die Auswahl
/// „Trainings mitbringen“. Lädt den Stand, sobald der Tab erscheint, nach der
/// Rückkehr aus einer Unterseite und wenn die App wieder nach vorn kommt:
/// Verbunden wird im Browser.
class AssistantMoreSection extends StatefulWidget {
  const AssistantMoreSection({
    required this.controller,
    required this.assistants,
    super.key,
  });

  final MobileAuthController controller;
  final AssistantConnections assistants;

  @override
  State<AssistantMoreSection> createState() => _AssistantMoreSectionState();
}

class _AssistantMoreSectionState extends State<AssistantMoreSection> {
  late final MobileShellViewModel _shell;
  late final AppLifecycleListener _lifecycle;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _shell = widget.controller.shell..addListener(_onTabChanged);
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_visible) unawaited(widget.assistants.refresh());
      },
    );
    _onTabChanged();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _shell.removeListener(_onTabChanged);
    super.dispose();
  }

  void _onTabChanged() {
    final visible = _shell.selectedArea == MobileArea.more;
    if (visible && !_visible) unawaited(widget.assistants.refresh());
    _visible = visible;
  }

  Future<void> _openAssistants() async {
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => ConnectedAppsScreen(controller: widget.controller),
      ),
    );
    if (mounted) await widget.assistants.refresh();
  }

  Future<void> _bringTrainings() async {
    final choice = await showGainerSheet<_BringChoice>(
      context: context,
      builder: (sheetContext) {
        void pick(_BringChoice choice) =>
            Navigator.of(sheetContext).pop(choice);
        return BringTrainingsSheet(
          onScreenshots: () => pick(_BringChoice.screenshots),
          onConnect: () => pick(_BringChoice.assistant),
          onClose: () => pick(_BringChoice.close),
          closeLabel: 'Schließen',
        );
      },
    );
    if (!mounted) return;
    if (choice == _BringChoice.screenshots) {
      return openTrainingImport(context, widget.controller);
    }
    if (choice != _BringChoice.assistant) return;
    await openConnectorGuide(context, widget.controller);
    await widget.assistants.refresh();
  }

  @override
  Widget build(BuildContext context) => GainerGroupedSection(
    header: 'KI-Assistent',
    children: [
      ValueListenableBuilder<bool?>(
        valueListenable: widget.assistants.connected,
        builder: (context, connected, _) => GainerListRow(
          key: const ValueKey('account-connected-apps'),
          title: 'KI-Assistent',
          leadingIcon: CupertinoIcons.sparkles,
          value: switch (connected) {
            true => 'Verbunden',
            false => 'Nicht verbunden',
            null => null,
          },
          showChevron: true,
          onTap: _openAssistants,
        ),
      ),
      GainerListRow(
        key: const ValueKey('more-bring-trainings'),
        title: 'Trainings mitbringen',
        leadingIcon: CupertinoIcons.tray_arrow_down,
        showChevron: true,
        onTap: _bringTrainings,
      ),
    ],
  );
}
