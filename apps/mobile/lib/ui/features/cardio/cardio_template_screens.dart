import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../data/repositories/cardio/cardio_preferences.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/cardio/cardio_zones.dart';
import '../../core/components/components.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import '../training/duration_preset_grid.dart';
import 'cardio_format.dart';

Future<void> openCardioTemplates(
  BuildContext context, {
  required CardioPreferences preferences,
}) {
  return pushSingleInstance<void>(
    context,
    key: 'cardio-templates',
    rootNavigator: false,
    fullscreenDialog: false,
    builder: (_) => CardioTemplatesScreen(preferences: preferences),
  );
}

String _newTemplateId() => 'tpl-${DateTime.now().microsecondsSinceEpoch}';

enum _TemplateAction { edit, duplicate, delete }

const _limitText =
    'Höchstens ${CardioPreferenceValues.maxTemplates} eigene Vorlagen. '
    'Lösche eine, um eine neue anzulegen.';

/// Liste der Vorlagen: mitgelieferte (nicht löschbar, duplizierbar) und eigene
/// (Tippen bearbeitet, Wischen oder langes Drücken löscht).
class CardioTemplatesScreen extends StatefulWidget {
  const CardioTemplatesScreen({required this.preferences, super.key});

  final CardioPreferences preferences;

  @override
  State<CardioTemplatesScreen> createState() => _CardioTemplatesScreenState();
}

class _CardioTemplatesScreenState extends State<CardioTemplatesScreen> {
  CardioPreferences get _preferences => widget.preferences;

  @override
  void initState() {
    super.initState();
    _preferences.read();
  }

  /// Mehr eigene Vorlagen verwirft das Lesen still; am Limit gibt es keine neue.
  static bool _atLimit(CardioPreferenceValues values) =>
      values.templates.length >= CardioPreferenceValues.maxTemplates;

  /// Speichert die Vorlage. Ist das Limit eigener Vorlagen erreicht, bleibt
  /// alles unverändert und das Ergebnis ist der Hinweis dazu, sonst null.
  Future<String?> _save(CardioTemplate template) async {
    var full = false;
    await _preferences.update((current) {
      final index = current.templates.indexWhere((e) => e.id == template.id);
      if (index < 0) {
        full = _atLimit(current);
        if (full) return current;
        return current.copyWith(templates: [...current.templates, template]);
      }
      final next = [...current.templates]..[index] = template;
      return current.copyWith(templates: next);
    });
    return full ? _limitText : null;
  }

  /// Löscht die Vorlage und liefert, ob das gelang; ein Fehler wird gemeldet
  /// statt still verschluckt. Aus dem Aktions-Sheet bestätigt eine Pille das
  /// Löschen; beim Wischen verschwindet die Zeile sichtbar und der Baustein
  /// gibt die Haptik.
  Future<bool> _delete(
    CardioTemplate template, {
    bool confirmation = true,
  }) async {
    try {
      await _preferences.update(
        (current) => current.copyWith(
          templates: [
            for (final entry in current.templates)
              if (entry.id != template.id) entry,
          ],
        ),
      );
    } on Object {
      if (mounted) {
        await showGainerConfirmation(
          context,
          'Die Vorlage konnte nicht gelöscht werden.',
          kind: GainerConfirmationKind.error,
        );
      }
      return false;
    }
    if (confirmation && mounted) {
      await showGainerConfirmation(
        context,
        'Vorlage gelöscht',
        kind: GainerConfirmationKind.deleted,
      );
    }
    return true;
  }

  /// Wischen: erst nachfragen, dann löschen, und erst nach Erfolg die Zeile
  /// entfernen. Scheitert das Löschen, gleitet die Zeile zurück.
  Future<bool> _confirmAndDeleteBySwipe(CardioTemplate template) async {
    if (!await _confirmDelete(template) || !mounted) return false;
    return _delete(template, confirmation: false);
  }

  // Der Editor speichert selbst und bleibt offen, wenn das scheitert.
  Future<void> _create() async {
    await showCardioTemplateEditor(
      context,
      zones: _preferences.values.value.zones,
      onSave: _save,
    );
  }

  Future<void> _edit(CardioTemplate template) async {
    await showCardioTemplateEditor(
      context,
      template: template,
      zones: _preferences.values.value.zones,
      onSave: _save,
    );
  }

  Future<void> _duplicate(CardioTemplate template) async {
    if (_atLimit(_preferences.values.value)) return;
    final name = '${template.name} Kopie';
    String? problem;
    try {
      problem = await _save(
        template.copyWith(id: _newTemplateId(), name: name),
      );
    } on Object {
      problem = 'Die Vorlage konnte nicht dupliziert werden.';
    }
    if (!mounted) return;
    // Die Kopie steht unten in „Eigene“; die Bestätigung nennt ihren Namen.
    await showGainerConfirmation(
      context,
      problem ?? '„$name“ angelegt',
      kind: problem == null
          ? GainerConfirmationKind.success
          : GainerConfirmationKind.error,
    );
  }

  Future<bool> _confirmDelete(CardioTemplate template) {
    return confirmGainerDelete(
      context,
      title: '„${template.name}“ löschen?',
      message: 'Die Vorlage wird entfernt. Gespeicherte Einheiten bleiben.',
    );
  }

  String? _duplicateHint(CardioTemplate template, {required bool full}) {
    if (full) return _limitText;
    if (template.builtIn) {
      return 'Mitgelieferte Vorlagen sind fest. Die Kopie lässt sich ändern.';
    }
    return null;
  }

  Future<void> _showActions(CardioTemplate template) async {
    final full = _atLimit(_preferences.values.value);
    final action = await showGainerActionSheet<_TemplateAction>(
      context: context,
      title: template.name,
      groups: [
        [
          if (!template.builtIn)
            const GainerSheetAction(
              label: 'Bearbeiten',
              icon: CupertinoIcons.pencil,
              value: _TemplateAction.edit,
            ),
          GainerSheetAction(
            label: 'Duplizieren',
            icon: CupertinoIcons.doc_on_doc,
            value: _TemplateAction.duplicate,
            enabled: !full,
            hint: _duplicateHint(template, full: full),
          ),
          if (!template.builtIn)
            const GainerSheetAction(
              label: 'Löschen',
              icon: CupertinoIcons.delete,
              value: _TemplateAction.delete,
              destructive: true,
            ),
        ],
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _TemplateAction.edit:
        await _edit(template);
      case _TemplateAction.duplicate:
        await _duplicate(template);
      case _TemplateAction.delete:
        if (await _confirmDelete(template)) await _delete(template);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CardioPreferenceValues>(
      valueListenable: _preferences.values,
      builder: (context, values, _) => GainerScaffold(
        title: 'Vorlagen',
        trailing: [
          GainerToolbarButton(
            key: const ValueKey('cardio-template-add'),
            icon: CupertinoIcons.add,
            semanticLabel: 'Neue Vorlage',
            onPressed: _atLimit(values) ? null : _create,
          ),
        ],
        children: [_content(values)],
      ),
    );
  }

  Widget _row(CardioTemplate template, CardioPreferenceValues values) {
    final row = GainerListRow(
      key: ValueKey('cardio-template-${template.id}'),
      title: template.name,
      subtitle:
          '${template.phases.length} '
          '${template.phases.length == 1 ? 'Phase' : 'Phasen'} · '
          '${formatTemplateTotal(template.totalSeconds)}',
      showChevron: !template.builtIn,
    );
    // Langes Drücken öffnet die Aktionen mit Haptik; VoiceOver erreicht sie
    // als Aktion „Optionen“.
    final pressable = GainerPressable(
      onTap: template.builtIn
          ? () => _showActions(template)
          : () => _edit(template),
      onLongPress: () => _showActions(template),
      child: row,
    );
    if (template.builtIn) return pressable;
    return GainerSwipeToDelete(
      dismissKey: ValueKey('cardio-template-dismiss-${template.id}'),
      confirm: () => _confirmAndDeleteBySwipe(template),
      // Gelöscht ist schon in confirm; die Liste baut sich ohne die Zeile neu.
      onDeleted: () {},
      child: pressable,
    );
  }

  Widget _content(CardioPreferenceValues values) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: 'Mitgeliefert',
          footer:
              'Halte eine Vorlage gedrückt, um sie zu duplizieren und '
              'anzupassen.',
          children: [
            for (final template in CardioTemplate.builtIns)
              _row(template, values),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        if (values.templates.isEmpty)
          const GainerGroupedSection(
            header: 'Eigene',
            children: [
              Padding(
                padding: EdgeInsets.all(GainerSpacing.m),
                child: _Caption(
                  'Noch keine eigenen Vorlagen. Tippe oben auf „+“, um eine '
                  'anzulegen.',
                ),
              ),
            ],
          )
        else
          GainerGroupedSection(
            header: 'Eigene',
            footer: _atLimit(values) ? _limitText : null,
            children: [
              for (final template in values.templates) _row(template, values),
            ],
          ),
      ],
    );
  }
}

/// Speichert die Vorlage aus dem Editor; liefert null bei Erfolg, sonst den
/// Hinweis, warum nicht gespeichert wurde.
typedef CardioTemplateSave = Future<String?> Function(CardioTemplate template);

/// Öffnet den Editor als Sheet; liefert die gesicherte Vorlage oder null. Mit
/// [onSave] speichert der Editor selbst und schließt nur bei Erfolg.
Future<CardioTemplate?> showCardioTemplateEditor(
  BuildContext context, {
  CardioTemplate? template,
  List<CardioZone> zones = const [],
  CardioTemplateSave? onSave,
}) {
  return showGainerSheet<CardioTemplate>(
    context: context,
    heightFactor: 0.92,
    builder: (_) =>
        CardioTemplateEditor(template: template, zones: zones, onSave: onSave),
  );
}

enum _PhaseAction { moveUp, moveDown, duplicate, delete }

/// Editor einer Vorlage: Name und Phasen. „Sichern“ ist erst aktiv, wenn die
/// Vorlage dem Vertrag entspricht; der Grund steht darunter.
class CardioTemplateEditor extends StatefulWidget {
  const CardioTemplateEditor({
    this.template,
    this.zones = const [],
    this.onSave,
    super.key,
  });

  final CardioTemplate? template;
  final List<CardioZone> zones;

  /// Speichert beim Sichern; ohne Wert gibt der Editor die Vorlage nur zurück.
  final CardioTemplateSave? onSave;

  @override
  State<CardioTemplateEditor> createState() => _CardioTemplateEditorState();
}

class _CardioTemplateEditorState extends State<CardioTemplateEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.template?.name ?? '',
  );
  late List<CardioTemplatePhase> _phases = [
    ...?widget.template?.phases,
    if (widget.template == null)
      const CardioTemplatePhase(
        name: 'Belastung',
        durationSeconds: 300,
        target: CardioZoneTarget(2),
      ),
  ];

  bool _saving = false;

  /// Ob der Name schon bearbeitet wurde. Vorher sagt der deaktivierte
  /// Sichern-Knopf genug; „Der Name fehlt.“ wäre ein Hinweis auf Vorrat.
  bool _nameEdited = false;

  /// Grund, warum das letzte Sichern nicht gespeichert hat.
  String? _saveError;

  /// Seiten innerhalb des Sheets: die Vorlage und darüber eine Phase. So
  /// liegt nie ein zweites Sheet über dem ersten.
  final _pages = GlobalKey<NavigatorState>();

  /// Die Vorlagenseite ist eine eigene Route und baut über diesen Zähler
  /// neu, wenn sich Name, Phasen oder der Sichern-Zustand ändern.
  final _revision = ValueNotifier<int>(0);

  void _update(VoidCallback change) {
    change();
    _revision.value++;
  }

  @override
  void dispose() {
    _name.dispose();
    _revision.dispose();
    super.dispose();
  }

  /// Schließt das ganze Sheet; [context] liegt außerhalb der inneren Seiten.
  void _close([CardioTemplate? result]) => Navigator.of(context).pop(result);

  /// Öffnet eine Phase als Seite im selben Sheet.
  Future<CardioTemplatePhase?> _pushPhase(
    CardioTemplatePhase phase, {
    bool isNew = false,
  }) => _pages.currentState!.push<CardioTemplatePhase>(
    CupertinoPageRoute(
      builder: (_) =>
          CardioPhaseEditor(phase: phase, zones: widget.zones, isNew: isNew),
    ),
  );

  Future<void> _submit(CardioTemplate draft) async {
    final onSave = widget.onSave;
    if (onSave == null) {
      _close(draft);
      return;
    }
    _update(() {
      _saving = true;
      _saveError = null;
    });
    String? error;
    try {
      error = await onSave(draft);
    } on Object {
      error = 'Die Vorlage konnte nicht gesichert werden.';
    }
    if (!mounted) return;
    if (error == null) {
      _close(draft);
      return;
    }
    _update(() {
      _saving = false;
      _saveError = error;
    });
  }

  CardioTemplate get _draft => CardioTemplate(
    id: widget.template?.id ?? _newTemplateId(),
    name: _name.text.trim(),
    phases: _phases,
  );

  Future<void> _editPhase(int index) async {
    final edited = await _pushPhase(_phases[index]);
    if (edited == null || !mounted) return;
    _update(() => _phases = [..._phases]..[index] = edited);
  }

  Future<void> _addPhase() async {
    final edited = await _pushPhase(
      CardioTemplatePhase(
        name: _phases.isEmpty ? 'Belastung' : 'Erholung',
        durationSeconds: 300,
        target: const CardioZoneTarget(2),
      ),
      isNew: true,
    );
    if (edited == null || !mounted) return;
    _update(() => _phases = [..._phases, edited]);
  }

  Future<void> _phaseActions(int index) async {
    final action = await showGainerActionSheet<_PhaseAction>(
      context: context,
      title: _phases[index].name,
      groups: [
        [
          if (index > 0)
            const GainerSheetAction(
              label: 'Nach oben',
              icon: CupertinoIcons.arrow_up,
              value: _PhaseAction.moveUp,
            ),
          if (index < _phases.length - 1)
            const GainerSheetAction(
              label: 'Nach unten',
              icon: CupertinoIcons.arrow_down,
              value: _PhaseAction.moveDown,
            ),
          if (_phases.length < CardioPhase.maxPhases)
            const GainerSheetAction(
              label: 'Duplizieren',
              icon: CupertinoIcons.doc_on_doc,
              value: _PhaseAction.duplicate,
            ),
          const GainerSheetAction(
            label: 'Löschen',
            icon: CupertinoIcons.delete,
            value: _PhaseAction.delete,
            destructive: true,
          ),
        ],
      ],
    );
    if (action == null || !mounted) return;
    _update(() {
      final next = [..._phases];
      switch (action) {
        case _PhaseAction.moveUp:
          next.insert(index - 1, next.removeAt(index));
        case _PhaseAction.moveDown:
          next.insert(index + 1, next.removeAt(index));
        case _PhaseAction.duplicate:
          next.insert(index + 1, next[index]);
        case _PhaseAction.delete:
          next.removeAt(index);
      }
      _phases = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: _pages,
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => _SheetPage(
          child: ValueListenableBuilder<int>(
            valueListenable: _revision,
            builder: (pageContext, _, _) => _templatePage(pageContext),
          ),
        ),
      ),
    );
  }

  Widget _templatePage(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final draft = _draft;
    final invalid = draft.validate();
    final untouchedName = !_nameEdited && _name.text.trim().isEmpty;
    final error = (untouchedName ? null : invalid) ?? _saveError;
    final summary =
        '${_phases.length} ${_phases.length == 1 ? 'Phase' : 'Phasen'} · '
        '${formatTemplateTotal(draft.totalSeconds)}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerSheetHeader(
          title: widget.template == null ? 'Neue Vorlage' : 'Vorlage',
          leading: GainerToolbarButton(
            icon: CupertinoIcons.xmark,
            semanticLabel: 'Schließen',
            onPressed: _close,
          ),
          trailing: GainerPillButton(
            key: const ValueKey('cardio-template-save'),
            label: 'Sichern',
            isLoading: _saving,
            onPressed: invalid == null && !_saving
                ? () => _submit(draft)
                : null,
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(GainerSpacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GainerGroupedSection(
                  children: [
                    GainerTextFieldRow(
                      label: 'Name',
                      controller: _name,
                      fieldKey: const ValueKey('cardio-template-name'),
                      placeholder: 'z. B. Intervalle',
                      textAlign: TextAlign.right,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          CardioTemplate.maxNameLength,
                        ),
                      ],
                      onChanged: (_) => _update(() => _nameEdited = true),
                    ),
                  ],
                ),
                const SizedBox(height: GainerSpacing.l),
                GainerGroupedSection(
                  header: 'Phasen',
                  footer:
                      '$summary. Halte eine Phase gedrückt zum Verschieben '
                      'oder Löschen.',
                  children: [
                    for (var i = 0; i < _phases.length; i++)
                      GainerPressable(
                        key: ValueKey('cardio-template-phase-$i'),
                        onTap: () => _editPhase(i),
                        onLongPress: () => _phaseActions(i),
                        child: GainerListRow(
                          title: _phases[i].name,
                          // Dauer im Untertitel, damit der Name bei großer
                          // Schrift die ganze Zeilenbreite nutzt.
                          subtitle:
                              '${formatPhaseDuration(_phases[i].durationSeconds)}'
                              ' · ${formatTemplateTarget(_phases[i].target, widget.zones)}',
                          showChevron: true,
                        ),
                      ),
                    GainerListRow(
                      key: const ValueKey('cardio-template-add-phase'),
                      title: 'Phase hinzufügen',
                      leadingIcon: CupertinoIcons.add_circled_solid,
                      onTap: _phases.length >= CardioPhase.maxPhases
                          ? null
                          : _addPhase,
                    ),
                  ],
                ),
                if (_phases.length >= CardioPhase.maxPhases)
                  const Padding(
                    padding: EdgeInsets.only(top: GainerSpacing.xs),
                    child: _Caption(
                      'Mehr als 30 Phasen sind nicht möglich. Lösche eine '
                      'Phase, um eine neue anzulegen.',
                    ),
                  ),
                if (error != null) ...[
                  const SizedBox(height: GainerSpacing.s),
                  Text(
                    error,
                    key: const ValueKey('cardio-template-error'),
                    style: GainerTypography.label.copyWith(
                      color: colors.destructive,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

enum _TargetType { zone, bpm, none }

/// Eine Phase: Name, Dauer (Minuten:Sekunden) und Ziel.
class CardioPhaseEditor extends StatefulWidget {
  const CardioPhaseEditor({
    required this.phase,
    this.zones = const [],
    this.isNew = false,
    super.key,
  });

  final CardioTemplatePhase phase;
  final List<CardioZone> zones;
  final bool isNew;

  @override
  State<CardioPhaseEditor> createState() => _CardioPhaseEditorState();
}

class _CardioPhaseEditorState extends State<CardioPhaseEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.phase.name,
  );
  late final TextEditingController _low = TextEditingController(
    text: switch (widget.phase.target) {
      CardioBpmTarget(:final low) => '$low',
      _ => '120',
    },
  );
  late final TextEditingController _high = TextEditingController(
    text: switch (widget.phase.target) {
      CardioBpmTarget(:final high) => '$high',
      _ => '140',
    },
  );
  late int _seconds = widget.phase.durationSeconds;
  late _TargetType _type = switch (widget.phase.target) {
    CardioZoneTarget() => _TargetType.zone,
    CardioBpmTarget() => _TargetType.bpm,
    CardioNoTarget() => _TargetType.none,
  };
  late int _zoneNumber = switch (widget.phase.target) {
    CardioZoneTarget(:final number) => number,
    _ => 2,
  };

  @override
  void dispose() {
    _name.dispose();
    _low.dispose();
    _high.dispose();
    super.dispose();
  }

  CardioPhaseTarget? get _target => switch (_type) {
    _TargetType.zone => CardioZoneTarget(_zoneNumber),
    _TargetType.none => const CardioNoTarget(),
    _TargetType.bpm => () {
      final low = int.tryParse(_low.text.trim());
      final high = int.tryParse(_high.text.trim());
      if (low == null || high == null) return null;
      final target = CardioBpmTarget(low, high);
      return CardioTargetZone(lowBpm: low, highBpm: high).isValid
          ? target
          : null;
    }(),
  };

  String? get _error {
    final name = _name.text.trim();
    if (name.isEmpty) return 'Die Phase braucht einen Namen.';
    if (_seconds < CardioPhase.minDurationSeconds ||
        _seconds > CardioPhase.maxDurationSeconds) {
      return 'Die Dauer muss zwischen 0:30 und 60:00 liegen.';
    }
    if (_target == null) return zoneRangeMessage;
    return null;
  }

  static const zoneRangeMessage =
      'Der Pulsbereich liegt zwischen 40 und 230 bpm, „von“ muss kleiner als '
      '„bis“ sein.';

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final error = _error;
    final digits = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ];
    final zone = widget.zones
        .where((entry) => entry.number == _zoneNumber)
        .firstOrNull;
    void accept() => Navigator.of(context).pop(
      CardioTemplatePhase(
        name: _name.text.trim(),
        durationSeconds: _seconds,
        target: _target!,
      ),
    );
    return _SheetPage(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Seite im Vorlagen-Sheet: zurück zur Vorlage statt Schließen.
          GainerSheetHeader(
            title: widget.isNew ? 'Neue Phase' : 'Phase',
            leading: GainerToolbarButton(
              icon: CupertinoIcons.chevron_back,
              semanticLabel: 'Zurück',
              onPressed: () => Navigator.of(context).pop(),
            ),
            trailing: GainerPillButton(
              key: const ValueKey('cardio-phase-save'),
              // Kurz, damit der Titel im Kopf Platz behält.
              label: 'Fertig',
              onPressed: error != null ? null : accept,
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GainerGroupedSection(
                    children: [
                      GainerTextFieldRow(
                        label: 'Name',
                        controller: _name,
                        fieldKey: const ValueKey('cardio-phase-name'),
                        placeholder: 'z. B. Belastung',
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            CardioPhase.maxNameLength,
                          ),
                        ],
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                  const SizedBox(height: GainerSpacing.l),
                  GainerGroupedSection(
                    header: 'Dauer',
                    children: [
                      Padding(
                        key: const ValueKey('cardio-phase-duration'),
                        padding: const EdgeInsets.all(GainerSpacing.m),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            GainerDurationPicker(
                              value: Duration(seconds: _seconds.clamp(0, 3599)),
                              step: const Duration(seconds: 30),
                              minimum: Duration.zero,
                              maximum: const Duration(minutes: 59, seconds: 59),
                              onChanged: (value) =>
                                  setState(() => _seconds = value.inSeconds),
                            ),
                            const SizedBox(height: GainerSpacing.m),
                            // Gleiche Spalten statt Umbruch 4 + 2.
                            DurationPresetGrid(
                              presets: const [
                                Duration(minutes: 1),
                                Duration(minutes: 2),
                                Duration(minutes: 3),
                                Duration(minutes: 4),
                                Duration(minutes: 5),
                                Duration(minutes: 10),
                              ],
                              value: Duration(seconds: _seconds.clamp(0, 3599)),
                              onChanged: (value) =>
                                  setState(() => _seconds = value.inSeconds),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: GainerSpacing.l),
                  GainerGroupedSection(
                    header: 'Ziel',
                    footer: switch (_type) {
                      _TargetType.zone when zone != null =>
                        'Zone $_zoneNumber: ${zone.lowBpm}–${zone.highBpm} bpm',
                      _TargetType.zone =>
                        'Für Zonen braucht Gainer Maximalpuls oder '
                            'Geburtsdatum unter „Persönliche Daten“.',
                      _ => null,
                    },
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(GainerSpacing.s),
                        child: GainerSegmentedControl<_TargetType>(
                          options: const {
                            _TargetType.zone: 'Zone',
                            _TargetType.bpm: 'bpm',
                            // Kurz, damit es auch bei großer Schrift passt.
                            _TargetType.none: 'Ohne',
                          },
                          value: _type,
                          onChanged: (value) => setState(() => _type = value),
                        ),
                      ),
                      if (_type == _TargetType.zone)
                        Padding(
                          padding: const EdgeInsets.all(GainerSpacing.s),
                          child: GainerSegmentedControl<int>(
                            options: const {
                              1: 'Z1',
                              2: 'Z2',
                              3: 'Z3',
                              4: 'Z4',
                              5: 'Z5',
                            },
                            value: _zoneNumber,
                            onChanged: (value) =>
                                setState(() => _zoneNumber = value),
                          ),
                        ),
                      if (_type == _TargetType.bpm) ...[
                        GainerTextFieldRow(
                          label: 'Von',
                          unit: 'bpm',
                          controller: _low,
                          fieldKey: const ValueKey('cardio-phase-low'),
                          keyboardType: TextInputType.number,
                          inputFormatters: digits,
                          onChanged: (_) => setState(() {}),
                        ),
                        GainerTextFieldRow(
                          label: 'Bis',
                          unit: 'bpm',
                          controller: _high,
                          fieldKey: const ValueKey('cardio-phase-high'),
                          keyboardType: TextInputType.number,
                          inputFormatters: digits,
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ],
                  ),
                  if (error != null) ...[
                    const SizedBox(height: GainerSpacing.s),
                    Text(
                      error,
                      key: const ValueKey('cardio-phase-error'),
                      style: GainerTypography.label.copyWith(
                        color: colors.destructive,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Deckende Seite im Vorlagen-Sheet, damit beim Wechsel zur Phase nichts
/// durchscheint.
class _SheetPage extends StatelessWidget {
  const _SheetPage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: GainerDesign.colorsOf(context).background,
    child: child,
  );
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GainerTypography.label.copyWith(
        color: GainerDesign.colorsOf(context).secondaryText,
      ),
    );
  }
}
