import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../data/repositories/health/health_waist_sync.dart';
import '../../../../data/repositories/health/waist_health_coordinator.dart';
import '../../../core/components/components.dart';
import '../../../core/theme.dart';

const _deleteTitle = 'Beim Löschen';

/// Abschnitt „Taille“ unter „Mehr → Apple Health“: Schalter der automatischen
/// Übernahme und die gemerkte Auswahl beim Löschen.
class HealthWaistSection extends StatefulWidget {
  const HealthWaistSection({
    required this.sync,
    required this.waistHealth,
    super.key,
  });

  final HealthWaistSync sync;
  final WaistHealthCoordinator waistHealth;

  @override
  State<HealthWaistSection> createState() => _HealthWaistSectionState();
}

class _HealthWaistSectionState extends State<HealthWaistSection> {
  /// Ohne Apple Health auf diesem Gerät fehlt der Abschnitt.
  bool _available = true;

  /// Null, solange unbekannt; der Schalter ist dann deaktiviert.
  bool? _autoImport;
  HealthWaistDelete _deletion = HealthWaistDelete.ask;

  @override
  void initState() {
    super.initState();
    unawaited(_readAvailability());
    unawaited(_readAutoImport());
    unawaited(_readDeletion());
  }

  Future<void> _readAvailability() async {
    try {
      final available = await widget.sync.platform.isAvailable();
      if (mounted) setState(() => _available = available);
    } on Object {
      // Unbekannt: Der Abschnitt bleibt; jeder Zugriff prüft selbst.
    }
  }

  Future<void> _readAutoImport() async {
    try {
      final enabled = await widget.sync.enabled;
      if (mounted) setState(() => _autoImport = enabled);
    } on Object {
      // Ohne lesbaren Stand bleibt der Schalter deaktiviert.
      if (mounted) setState(() => _autoImport = null);
    }
  }

  Future<void> _readDeletion() async {
    final choice = await widget.waistHealth.rememberedChoice();
    if (mounted) setState(() => _deletion = choice);
  }

  /// Einschalten stellt die gemeinsame Health-Anfrage und übernimmt sofort.
  Future<void> _setAutoImport(bool value) async {
    setState(() => _autoImport = value);
    try {
      await widget.sync.setEnabled(value);
    } on Object {
      // Ungespeichert: der gelesene Stand gilt wieder.
    }
    await _readAutoImport();
  }

  Future<void> _chooseDeletion() async {
    final choice = await showGainerActionSheet<HealthWaistDelete>(
      context: context,
      title: _deleteTitle,
      groups: [
        [
          for (final choice in HealthWaistDelete.values)
            GainerSheetAction(
              label: _label(choice),
              icon: _icon(choice),
              value: choice,
            ),
        ],
      ],
    );
    if (choice == null) return;
    await widget.waistHealth.remember(choice);
    await _readDeletion();
  }

  static String _label(HealthWaistDelete choice) => switch (choice) {
    HealthWaistDelete.ask => 'Nachfragen',
    HealthWaistDelete.delete => 'Auch in Apple Health löschen',
    HealthWaistDelete.keep => 'Nur in Gainer löschen',
  };

  static IconData _icon(HealthWaistDelete choice) => switch (choice) {
    HealthWaistDelete.ask => CupertinoIcons.question_circle,
    HealthWaistDelete.delete => CupertinoIcons.heart,
    HealthWaistDelete.keep => CupertinoIcons.device_phone_portrait,
  };

  @override
  Widget build(BuildContext context) => _available
      ? Padding(
          padding: const EdgeInsets.only(bottom: GainerSpacing.m),
          child: _section(),
        )
      : const SizedBox.shrink();

  Widget _section() => GainerGroupedSection(
    header: 'Taille',
    footer:
        'Beim Öffnen kommen neue Messungen anderer Apps in deine Körpermaße; '
        'eine eingetragene Taille bleibt. In Gainer eingetragene Werte gehen '
        'nach Apple Health.',
    children: [
      GainerListRow(
        key: const ValueKey('health-waist-auto-import'),
        title: 'Taille automatisch übernehmen',
        leadingIcon: CupertinoIcons.arrow_down_circle,
        trailing: GainerSwitch(
          value: _autoImport ?? false,
          onChanged: _autoImport == null ? null : _setAutoImport,
        ),
      ),
      GainerListRow(
        key: const ValueKey('health-waist-delete'),
        title: _deleteTitle,
        leadingIcon: CupertinoIcons.trash,
        value: _label(_deletion),
        showChevron: true,
        onTap: _chooseDeletion,
      ),
    ],
  );
}
