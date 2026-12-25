import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/cardio/cardio_preferences.dart';
import '../../../data/repositories/cardio/cardio_template_repository.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/cardio/cardio_draft.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/cardio/cardio_zones.dart';
import '../../../domain/models/training/cardio_block.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'cardio_block_preset.dart';
import 'cardio_feature.dart';
import 'cardio_format.dart';
import 'cardio_live_screen.dart';
import 'cardio_sensor_section.dart';
import 'cardio_session_controller.dart';
import 'cardio_settings_screen.dart';
import 'cardio_warmup_picker.dart';
import 'cardio_zone_fields.dart';

/// Startet Cardio: läuft schon eine Einheit, öffnet sich die Live-Ansicht,
/// sonst das Start-Sheet und nach „Starten“ die Live-Ansicht. [block] belegt
/// das Sheet aus einem Cardio-Block vor (#1186).
Future<void> startOrOpenCardio(
  BuildContext context,
  CardioFeature feature, {
  CardioBlockPreset? block,
}) async {
  if (feature.session.isRunning) {
    await openCardioLive(context, feature);
    return;
  }
  final started = await showCardioStartSheet(context, feature, block: block);
  if (started == true && context.mounted) {
    await openCardioLive(context, feature);
  }
}

/// Zeigt das Start-Sheet; liefert true, wenn die Einheit gestartet wurde.
/// [locationAuthorization] ist eine schon bekannte Standortfreigabe, etwa
/// nach einem abgelehnten Start mit Strecke.
Future<bool?> showCardioStartSheet(
  BuildContext context,
  CardioFeature feature, {
  LocationAuthorization? locationAuthorization,
  CardioBlockPreset? block,
}) {
  return showGainerSheet<bool>(
    context: context,
    builder: (_) => CardioStartSheet(
      feature: feature,
      locationAuthorization: locationAuthorization,
      block: block,
    ),
  );
}

class CardioStartSheet extends StatefulWidget {
  const CardioStartSheet({
    required this.feature,
    this.locationAuthorization,
    this.block,
    super.key,
  });

  final CardioFeature feature;

  /// Schon bekannte Standortfreigabe; sonst liest das Sheet sie selbst.
  final LocationAuthorization? locationAuthorization;

  /// Cardio-Block, aus dem gestartet wird; er belegt Gerät, Zieldauer und Ziel
  /// vor. Ohne ihn gelten die zuletzt genutzten Werte.
  final CardioBlockPreset? block;

  @override
  State<CardioStartSheet> createState() => _CardioStartSheetState();
}

class _CardioStartSheetState extends State<CardioStartSheet> {
  final _zoneKey = GlobalKey<CardioZoneFieldsState>();
  CardioTargetZone? _zone;
  CardioTargetZone _initialZone = const CardioTargetZone(
    lowBpm: 120,
    highBpm: 140,
  );
  int _warmupSeconds = 180;
  bool _touched = false;

  /// Gewählte Vorlage; null = freie Einheit mit festem Zielbereich.
  CardioTemplate? _template;

  /// Gewähltes Gerät, vorbelegt mit der zuletzt genutzten Sportart.
  CardioActivityType _activityType = CardioActivityType.indoorCycling;

  /// Zieldauer in Minuten; nur beim Start aus einem Block, nicht mit Vorlage.
  late int _targetMinutes = widget.block?.minutes ?? 0;

  /// Die Vorlage des Blocks gibt es nicht mehr.
  bool _templateMissing = false;
  bool _starting = false;
  HeartRateSensor? _selected;
  String? _error;

  /// „Strecke aufzeichnen“ je Sportart, solange das Sheet offen ist (#823);
  /// ohne Eintrag gilt die gemerkte Wahl. Gemerkt wird sie beim Start.
  final _trackChoice = <CardioActivityType, bool>{};

  /// Zuletzt gelesene Standortfreigabe; null ohne GPS oder ungelesen.
  LocationAuthorization? _authorization;
  AppLifecycleListener? _lifecycle;

  CardioSessionController get _session => widget.feature.session;

  @override
  void initState() {
    super.initState();
    _authorization = widget.locationAuthorization;
    _initTrack();
    final preferences = widget.feature.repository.preferences;
    final values = preferences.values.value;
    _applyDefaults(values);
    _initialZone = _zone!;
    _session.watch();
    Future.wait([preferences.read(), _templates.load()]).then((_) {
      if (!mounted || _touched) return;
      final loaded = preferences.values.value;
      setState(() {
        _applyDefaults(loaded);
        // Erst mit geladenen Vorlagen steht fest, dass eine fehlt.
        _templateMissing =
            widget.block?.target is CardioBlockTemplate && _template == null;
      });
      _zoneKey.currentState?.setZone(_zone!);
    });
  }

  /// Vorbelegung: aus dem Block (#1186), sonst die zuletzt genutzten Werte.
  /// Ein Block ohne Ziel, eine Zone ohne bekannte Pulszonen und eine fehlende
  /// Vorlage nehmen den letzten Zielbereich.
  void _applyDefaults(CardioPreferenceValues values) {
    final block = widget.block;
    _warmupSeconds = values.warmupSeconds;
    _activityType = block?.activityType ?? values.lastActivityType;
    _template = _templates.templateById(
      block == null
          ? values.lastTemplateId
          : switch (block.target) {
              CardioBlockTemplate(:final templateId) => templateId,
              _ => null,
            },
    );
    _zone = _blockZone(block?.target, values.zones) ?? values.lastZone;
  }

  static CardioTargetZone? _blockZone(
    CardioBlockTarget? target,
    List<CardioZone> zones,
  ) {
    if (target is! CardioBlockRange) return null;
    return switch (target.target) {
      CardioBpmTarget(:final low, :final high) => CardioTargetZone(
        lowBpm: low,
        highBpm: high,
      ),
      CardioZoneTarget(:final number) =>
        zones
            .where((zone) => zone.number == number)
            .map(
              (zone) =>
                  CardioTargetZone(lowBpm: zone.lowBpm, highBpm: zone.highBpm),
            )
            .firstOrNull,
      CardioNoTarget() => null,
    };
  }

  /// Liest gemerkte Wahl und Standortfreigabe; nach der Rückkehr aus den
  /// iOS-Einstellungen liest es die Freigabe neu.
  void _initTrack() {
    if (_session.gpsPlatform == null) return;
    unawaited(_readOutdoor());
    unawaited(_readAuthorization());
    _lifecycle = AppLifecycleListener(onResume: _readAuthorization);
  }

  Future<void> _readOutdoor() async {
    try {
      await widget.feature.repository.preferences.readOutdoor();
    } on Object {
      // Ohne gelesene Wahl gilt der Standard (an).
    }
  }

  Future<void> _readAuthorization() async {
    try {
      final authorization = await _session.readLocationAuthorization();
      if (mounted) setState(() => _authorization = authorization);
    } on Object {
      // Unbekannt: Der Start fragt die Freigabe selbst an.
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _session.stopWatching();
    super.dispose();
  }

  /// Bietet die gewählte Sportart „Strecke aufzeichnen“ an?
  bool get _offersTrack => _session.canRecordTrack(_activityType);

  /// Standortfreigabe abgelehnt, eingeschränkt oder ohne „Genauer
  /// Standort“: Der Schalter ist aus, das Sheet erklärt warum.
  bool get _locationBlocked {
    final authorization = _authorization;
    return _offersTrack &&
        authorization != null &&
        authorization != LocationAuthorization.notDetermined &&
        !authorization.allowsTrack;
  }

  /// Stellung des Schalters „Strecke aufzeichnen“.
  bool get _recordTrack {
    if (!_offersTrack || _locationBlocked) return false;
    return _trackChoice[_activityType] ??
        widget.feature.repository.preferences.outdoor.value.recordsTrack(
          _activityType,
        );
  }

  CardioPreferenceValues get _values =>
      widget.feature.repository.preferences.values.value;

  CardioTemplateRepository get _templates =>
      widget.feature.repository.preferences.templates;

  /// Die Vorlage braucht Zonen, aber es ist kein Maximalpuls bekannt.
  bool get _missingZones =>
      _template != null && _template!.needsZones && _values.zones.isEmpty;

  bool get _canStart => _template != null ? !_missingZones : _zone != null;

  Future<void> _pickActivityType() async {
    final picked = await pickCardioActivityType(
      context,
      title: 'Gerät',
      selected: _activityType,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _touched = true;
      _activityType = picked;
    });
  }

  Future<void> _pickTemplate() async {
    final templates = _templates.allTemplates;
    final picked = await showGainerActionSheet<String>(
      context: context,
      title: 'Vorlage',
      groups: [
        [
          GainerSheetAction(
            label: 'Freie Einheit',
            hint: 'Fester Zielbereich',
            icon: _template == null
                ? CupertinoIcons.checkmark_circle_fill
                : CupertinoIcons.circle,
            value: '',
          ),
          for (final template in templates)
            GainerSheetAction(
              label: template.name,
              hint:
                  '${template.phases.length} '
                  '${template.phases.length == 1 ? 'Phase' : 'Phasen'} · '
                  '${formatTemplateTotal(template.totalSeconds)}',
              icon: _template?.id == template.id
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.circle,
              value: template.id,
            ),
        ],
      ],
    );
    if (picked == null || !mounted) return;
    setState(() {
      _touched = true;
      _error = null;
      _templateMissing = false;
      _template = _templates.templateById(picked);
      // Das Zielfeld wird neu aufgebaut; es behält den zuletzt gültigen Wert.
      if (_zone != null) _initialZone = _zone!;
    });
  }

  /// Bezug zum Block mit der gewählten Zieldauer; null ohne Block.
  CardioBlockLink? _blockLink(CardioTemplate? template) {
    final block = widget.block;
    if (block == null) return null;
    return CardioBlockLink(
      cardioBlockId: block.cardioBlockId,
      minutes: template == null
          ? _targetMinutes
          : CardioBlockTemplate.minutesOf(template),
    );
  }

  Future<void> _start() async {
    final zone = _zone;
    final template = _template;
    if (!_canStart || _starting) return;
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      await _session.start(
        activityType: _activityType,
        template: template,
        zone: template == null ? zone : null,
        warmupSeconds: _warmupSeconds,
        sensor: _selected,
        // Ohne Freigabe ist „aus“ keine Wahl; der Schalter bleibt gemerkt.
        recordTrack: _locationBlocked ? null : _recordTrack,
        block: _blockLink(template),
      );
      if (!mounted) return;
      // Die Aufzeichnung läuft: spürbar bestätigen.
      unawaited(GainerHaptics.confirm());
      Navigator.of(context).pop(true);
    } on CardioLocationPermissionException catch (error) {
      // Freigabe abgelehnt: Der Schalter geht aus, der Hinweis erklärt es,
      // „Ohne Strecke starten“ startet ohne Strecke.
      if (mounted) {
        setState(() {
          _starting = false;
          _authorization = error.authorization;
        });
      }
    } on CardioTemplateResolutionException catch (error) {
      if (mounted) {
        setState(() {
          _starting = false;
          _error = error.message;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _starting = false;
          _error = 'Die Einheit konnte nicht gestartet werden.';
        });
      }
    }
  }

  Future<void> _openSettings() => openHeartData(
    context,
    preferences: widget.feature.repository.preferences,
    feature: widget.feature,
  );

  String _phasesFooter(CardioTemplate template) {
    final count = template.phases.length;
    return '$count ${count == 1 ? 'Phase' : 'Phasen'} · '
        '${formatTemplateTotal(template.totalSeconds)}. Das Ziel '
        'wechselt automatisch.';
  }

  Widget _phaseList(CardioTemplate template) {
    final zones = _values.zones;
    return GainerGroupedSection(
      header: 'Phasen',
      footer: _missingZones ? null : _phasesFooter(template),
      children: [
        for (final phase in template.phases)
          GainerListRow(title: formatTemplatePhase(phase, zones)),
        if (_missingZones)
          GainerListRow(
            key: const ValueKey('cardio-start-missing-zones'),
            title: 'Zonen fehlen',
            subtitle:
                'Diese Vorlage nutzt Pulszonen. Trage unter „Persönliche '
                'Daten“ Geburtsdatum oder maximale Herzfrequenz ein, dann '
                'lässt sie sich starten.',
            leadingIcon: CupertinoIcons.exclamationmark_circle,
            showChevron: true,
            onTap: _openSettings,
          ),
      ],
    );
  }

  /// „Strecke aufzeichnen“ nur für Sportarten mit GPS (#823); ohne
  /// Standortfreigabe mit Hinweis und Weg in die Einstellungen. Bei Laufen
  /// und Gehen verweist die Fußnote auf die Sportart Laufband (#937).
  List<Widget> _trackSection() {
    if (!_offersTrack) return const [];
    final blocked = _locationBlocked;
    final onFoot =
        _activityType == CardioActivityType.running ||
        _activityType == CardioActivityType.walking;
    return [
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        footer: onFoot
            ? 'Auf dem Laufband die Sportart „Laufband“ wählen.'
            : null,
        children: [
          GainerListRow(
            key: const ValueKey('cardio-start-track'),
            title: 'Strecke aufzeichnen',
            subtitle: 'GPS · nur während der Einheit',
            trailing: GainerSwitch(
              key: const ValueKey('cardio-start-track-switch'),
              value: _recordTrack,
              onChanged: blocked
                  ? null
                  : (value) => setState(() {
                      _touched = true;
                      _trackChoice[_activityType] = value;
                    }),
            ),
          ),
        ],
      ),
      if (blocked) ...[
        const SizedBox(height: GainerSpacing.m),
        CardioLocationBlockedHint(onOpenSettings: _session.openSettings),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    final template = _template;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GainerSheetHeader(title: 'Cardio starten'),
          if (widget.block case final block?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
              child: Text(
                block.origin,
                key: const ValueKey('cardio-start-origin'),
                textAlign: TextAlign.center,
                style: GainerTypography.footnote.copyWith(
                  color: GainerDesign.colorsOf(context).secondaryText,
                ),
              ),
            ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                GainerSpacing.xs,
                GainerSpacing.m,
                GainerSpacing.m,
              ),
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  _session,
                  widget.feature.repository.preferences.values,
                  widget.feature.repository.preferences.outdoor,
                ]),
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CardioSensorSection(
                      session: _session,
                      onConnected: (sensor) => _selected = sensor,
                    ),
                    const SizedBox(height: GainerSpacing.l),
                    GainerGroupedSection(
                      footer: _templateMissing
                          ? 'Die Vorlage aus dem Plan gibt es nicht mehr.'
                          : null,
                      children: [
                        GainerListRow(
                          key: const ValueKey('cardio-start-activity'),
                          title: 'Gerät',
                          subtitle: _activityType.label,
                          showChevron: true,
                          onTap: _pickActivityType,
                        ),
                        GainerListRow(
                          key: const ValueKey('cardio-start-template'),
                          title: 'Vorlage',
                          // Name im Untertitel: bei großer Schrift bricht ein
                          // langer Wert sonst Zeichen für Zeichen um.
                          subtitle: template?.name ?? 'Freie Einheit',
                          showChevron: true,
                          onTap: _pickTemplate,
                        ),
                        if (widget.block != null && template == null)
                          _TargetRow(
                            minutes: _targetMinutes,
                            onChanged: (minutes) => setState(() {
                              _touched = true;
                              _targetMinutes = minutes;
                            }),
                          ),
                        _WarmupRow(
                          seconds: _warmupSeconds,
                          onChanged: (seconds) => setState(() {
                            _touched = true;
                            _warmupSeconds = seconds;
                          }),
                        ),
                      ],
                    ),
                    ..._trackSection(),
                    const SizedBox(height: GainerSpacing.l),
                    if (template != null)
                      _phaseList(template)
                    else
                      CardioZoneFields(
                        key: _zoneKey,
                        initial: _initialZone,
                        zones: widget
                            .feature
                            .repository
                            .preferences
                            .values
                            .value
                            .zones,
                        onOpenSettings: _openSettings,
                        onChanged: (zone) {
                          _touched = true;
                          setState(() => _zone = zone);
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Die Hauptaktion bleibt unten sichtbar, auch über der Tastatur.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              GainerSpacing.m,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error case final error?) ...[
                  GainerErrorText(error),
                  const SizedBox(height: GainerSpacing.s),
                ],
                GainerPillButton(
                  key: const ValueKey('cardio-start'),
                  label: _locationBlocked ? 'Ohne Strecke starten' : 'Starten',
                  icon: CupertinoIcons.play_fill,
                  expand: true,
                  isLoading: _starting,
                  onPressed: _canStart ? _start : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// „Zieldauer“ beim Start aus einem Block: Ist sie erreicht, kommt ein Hinweis
/// mit Ton.
class _TargetRow extends StatelessWidget {
  const _TargetRow({required this.minutes, required this.onChanged});

  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => _PickerRow(
    key: const ValueKey('cardio-start-target'),
    title: 'Zieldauer',
    hint: 'Hinweis mit Ton',
    picker: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerStepperButton(
          key: const ValueKey('cardio-target-less'),
          icon: CupertinoIcons.minus,
          semanticLabel: 'Zieldauer verringern',
          onStep: minutes > CardioBlockLimits.minTargetMinutes
              ? () => onChanged(minutes - 1)
              : null,
        ),
        Flexible(
          child: Semantics(
            label: 'Zieldauer $minutes min',
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: GainerReadout(
                  key: const ValueKey('cardio-target-value'),
                  value: '$minutes',
                  unit: 'min',
                  size: GainerReadoutSize.s,
                  semanticsLabel: '$minutes min',
                  align: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
        GainerStepperButton(
          key: const ValueKey('cardio-target-more'),
          icon: CupertinoIcons.plus,
          semanticLabel: 'Zieldauer erhöhen',
          onStep: minutes < CardioBlockLimits.maxTargetMinutes
              ? () => onChanged(minutes + 1)
              : null,
        ),
      ],
    ),
  );
}

/// „Aufwärmen“ als Zeile der Einstellungsgruppe: Minuten ohne Alarm.
class _WarmupRow extends StatelessWidget {
  const _WarmupRow({required this.seconds, required this.onChanged});

  final int seconds;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => _PickerRow(
    key: const ValueKey('cardio-start-warmup'),
    title: 'Aufwärmen',
    hint: 'Minuten ohne Alarm',
    picker: CardioWarmupPicker(seconds: seconds, onChanged: onChanged),
  );
}

/// Zeile mit −/+ direkt daneben; bei großer Schrift oder schmalem Gerät steht
/// die Auswahl darunter.
class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.title,
    required this.hint,
    required this.picker,
    super.key,
  });

  final String title;
  final String hint;
  final Widget picker;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
        MediaQuery.sizeOf(context).width < 360;
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GainerTypography.body.copyWith(color: colors.primaryText),
        ),
        Text(
          hint,
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: GainerSpacing.s,
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label,
                const SizedBox(height: GainerSpacing.xs),
                Center(child: picker),
              ],
            )
          : Row(
              children: [
                Expanded(child: label),
                const SizedBox(width: GainerSpacing.s),
                picker,
              ],
            ),
    );
  }
}

/// Hinweis ohne Standortfreigabe (#823): Warnung mit Dreieck, Grund, der
/// Hinweis auf „Genauer Standort“ und der Weg in die Einstellungen.
class CardioLocationBlockedHint extends StatelessWidget {
  const CardioLocationBlockedHint({required this.onOpenSettings, super.key});

  final Future<void> Function()? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final open = onOpenSettings;
    final note = GainerTypography.footnote.copyWith(
      color: colors.secondaryText,
    );
    return GainerCard(
      key: const ValueKey('cardio-start-location-blocked'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Warnung mit Dreieck (Spec 3.4): Form und Wort, nicht nur
              // Orange.
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: GainerGlyphIcon(
                  GainerGlyph.warning,
                  size: GainerDesign.glyph(context, 20),
                  color: colors.warning,
                ),
              ),
              const SizedBox(width: GainerSpacing.xs),
              Flexible(
                child: Text(
                  'Standort nicht freigegeben',
                  style: GainerTypography.headline.copyWith(
                    color: colors.primaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            'Ohne Standortfreigabe zeichnet Gainer keine Strecke auf.',
            style: note,
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Text('Für Strecken braucht Gainer „Genauer Standort“.', style: note),
          if (open != null) ...[
            const SizedBox(height: GainerSpacing.s),
            GainerPillButton(
              key: const ValueKey('cardio-start-location-settings'),
              label: 'Einstellungen öffnen',
              variant: GainerPillVariant.tonal,
              expand: true,
              onPressed: open,
            ),
          ],
        ],
      ),
    );
  }
}
