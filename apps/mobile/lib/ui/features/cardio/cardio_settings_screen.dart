import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../data/repositories/cardio/cardio_preferences.dart';
import '../../../domain/models/cardio/cardio_zones.dart';
import '../../core/components/components.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import '../profile/personal_data_screen.dart';
import 'cardio_feature.dart';
import 'cardio_hrv_measurement_screen.dart';
import 'cardio_template_screens.dart';
import 'cardio_warmup_picker.dart';

Future<void> openCardioSettings(
  BuildContext context, {
  required CardioPreferences preferences,
  CardioFeature? feature,
}) {
  return pushSingleInstance<void>(
    context,
    key: 'cardio-settings',
    rootNavigator: false,
    fullscreenDialog: false,
    builder: (_) =>
        CardioSettingsScreen(preferences: preferences, feature: feature),
  );
}

/// Öffnet die Herzdaten für die Zonen: „Persönliche Daten“, ohne sie (Tests)
/// die Cardio-Einstellungen.
Future<void> openHeartData(
  BuildContext context, {
  required CardioPreferences preferences,
  CardioFeature? feature,
}) {
  if (preferences.personalData case final personalData?) {
    return openPersonalData(context, personalData, rootNavigator: true);
  }
  return openCardioSettings(
    context,
    preferences: preferences,
    feature: feature,
  );
}

/// Einstellungen für Cardio: Alarm, Aufwärmzeit, Wochenziel und die Zonen aus
/// den Herzdaten in „Persönliche Daten“. Änderungen gelten sofort.
class CardioSettingsScreen extends StatefulWidget {
  const CardioSettingsScreen({
    required this.preferences,
    this.feature,
    super.key,
  });

  final CardioPreferences preferences;

  /// Mit Check-in und Gurt erscheint die Zeile „HRV-Messung“.
  final CardioFeature? feature;

  @override
  State<CardioSettingsScreen> createState() => _CardioSettingsScreenState();
}

class _CardioSettingsScreenState extends State<CardioSettingsScreen> {
  final _weekly = TextEditingController();
  final _errors = <String, String>{};

  CardioPreferences get _preferences => widget.preferences;

  @override
  void initState() {
    super.initState();
    _fill(_preferences.values.value);
    _preferences.read().then((values) {
      if (mounted) setState(() => _fill(values));
    });
    _preferences.readStrengthHeartRate().ignore();
    _preferences.readOutdoor().ignore();
    _preferences.templates.load().ignore();
  }

  void _fill(CardioPreferenceValues values) {
    _weekly.text = values.weeklyTargetMinutes.toString();
  }

  @override
  void dispose() {
    _weekly.dispose();
    super.dispose();
  }

  /// Speichert eine Einstellung sofort. Scheitert das, meldet eine kurze
  /// Fehlerbestätigung es, statt den Schalter still zurückspringen zu lassen.
  Future<void> _update(
    CardioPreferenceValues Function(CardioPreferenceValues current) change,
  ) => _save(() => _preferences.update(change));

  Future<void> _save(Future<void> Function() write) async {
    try {
      await write();
    } on Object {
      if (!mounted) return;
      await showGainerConfirmation(
        context,
        'Die Einstellung konnte nicht gespeichert werden.',
        kind: GainerConfirmationKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: 'Cardio',
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([
            _preferences.values,
            _preferences.templates.own,
          ]),
          builder: (context, _) => _content(_preferences.values.value),
        ),
      ],
    );
  }

  Widget _content(CardioPreferenceValues values) {
    final digits = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heartSection(values),
        const SizedBox(height: GainerSpacing.l),
        _strengthHeartRateSection(),
        if (widget.feature case final feature? when feature.body != null) ...[
          const SizedBox(height: GainerSpacing.l),
          GainerGroupedSection(
            header: 'Ruhe',
            footer: 'Mit Pulsgurt gemessen, für Ruhepuls und HRV im Check-in.',
            children: [
              GainerListRow(
                key: const ValueKey('cardio-settings-hrv'),
                title: 'HRV-Messung',
                leadingIcon: CupertinoIcons.waveform_path_ecg,
                showChevron: true,
                onTap: () async {
                  await openHrvMeasurement(context, feature);
                  if (mounted) setState(() => _fill(_preferences.values.value));
                },
              ),
            ],
          ),
        ],
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: 'Einheiten',
          footer:
              'Vorlagen teilen eine Einheit in Phasen mit eigenem Ziel, '
              'z. B. 4×4.',
          children: [
            GainerListRow(
              key: const ValueKey('cardio-settings-templates'),
              title: 'Vorlagen',
              value: '${_preferences.templates.allTemplates.length}',
              leadingIcon: CupertinoIcons.list_bullet,
              showChevron: true,
              onTap: () =>
                  openCardioTemplates(context, preferences: _preferences),
            ),
            GainerListRow(
              title: 'Cardio nach Krafttraining anbieten',
              trailing: GainerSwitch(
                key: const ValueKey('cardio-settings-offer'),
                value: values.offerAfterStrength,
                onChanged: (value) => _update(
                  (current) => current.copyWith(offerAfterStrength: value),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: 'Wochenziel',
          footer:
              'Minuten im Zielbereich (30 bis 600), als Linie in der '
              'Statistik.',
          children: [
            GainerTextFieldRow(
              label: 'Pro Woche',
              unit: 'min',
              controller: _weekly,
              fieldKey: const ValueKey('cardio-settings-weekly'),
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              errorText: _errors['weekly'],
              onChanged: _weeklyChanged,
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: 'Alarm',
          footer:
              'Meldet sich, wenn der Puls nach dem Aufwärmen länger außerhalb '
              'des Zielbereichs liegt.',
          children: [
            GainerListRow(
              title: 'Alarm bei Verlassen des Zielbereichs',
              trailing: GainerSwitch(
                key: const ValueKey('cardio-settings-alerts'),
                value: values.alertsEnabled,
                onChanged: (value) => _update(
                  (current) => current.copyWith(alertsEnabled: value),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Caption('Standard-Aufwärmzeit in Minuten'),
                  const SizedBox(height: GainerSpacing.xs),
                  Center(
                    child: CardioWarmupPicker(
                      seconds: values.warmupSeconds,
                      onChanged: (seconds) => _update(
                        (current) => current.copyWith(warmupSeconds: seconds),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        _outdoorSection(),
        const SizedBox(height: GainerSpacing.l),
        _voiceSection(values),
        const SizedBox(height: GainerSpacing.l),
        _zones(values),
      ],
    );
  }

  /// Herzdaten aus „Persönliche Daten“ mit der zählenden Maximalfrequenz.
  Widget _heartSection(CardioPreferenceValues values) {
    final max = values.effectiveMaxHeartRate;
    final heartValue = max == null ? 'nicht eingetragen' : '$max bpm max.';
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
        MediaQuery.sizeOf(context).width < 360;
    final personalData = _preferences.personalData;
    return GainerGroupedSection(
      header: 'Puls',
      footer:
          'Aus „Persönliche Daten“, sonst aus dem Alter geschätzt; '
          'zählt höchstens mit ${CardioZones.maxHeartRateLimit} bpm.',
      children: [
        GainerListRow(
          key: const ValueKey('cardio-settings-heart-data'),
          title: 'Herzdaten',
          leadingIcon: CupertinoIcons.person_crop_circle,
          // Bei großer Schrift unter dem Titel, sonst bricht „Herzdaten“
          // mitten im Wort um.
          value: stacked ? null : heartValue,
          subtitle: stacked ? heartValue : null,
          showChevron: personalData != null,
          onTap: personalData == null
              ? null
              : () => openPersonalData(context, personalData),
        ),
      ],
    );
  }

  /// „Puls im Krafttraining aufzeichnen“ (#804), je Konto auf dem Gerät.
  Widget _strengthHeartRateSection() {
    return GainerGroupedSection(
      footer:
          'Aus: Der Puls erscheint weiter live im Trainingskopf, gespeichert '
          'wird nichts, und Satzzeiten bleiben erhalten.',
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: _preferences.recordsStrengthHeartRate,
          builder: (context, enabled, _) => GainerListRow(
            title: 'Puls im Krafttraining aufzeichnen',
            trailing: GainerSwitch(
              key: const ValueKey('cardio-settings-strength-heart-rate'),
              value: enabled,
              onChanged: (value) =>
                  _save(() => _preferences.writeStrengthHeartRate(value)),
            ),
          ),
        ),
      ],
    );
  }

  /// Prüft das Wochenziel beim Tippen und speichert es nur im erlaubten
  /// Bereich.
  void _weeklyChanged(String text) {
    final value = int.tryParse(text.trim());
    if (value == null ||
        value < CardioPreferenceValues.minWeeklyTargetMinutes ||
        value > CardioPreferenceValues.maxWeeklyTargetMinutes) {
      setState(
        () => _errors['weekly'] =
            'Erlaubt sind '
            '${CardioPreferenceValues.minWeeklyTargetMinutes} bis '
            '${CardioPreferenceValues.maxWeeklyTargetMinutes}.',
      );
      return;
    }
    setState(() => _errors.remove('weekly'));
    _update((current) => current.copyWith(weeklyTargetMinutes: value));
  }

  /// „Draußen“ (#823): Auto-Pause für Einheiten mit Strecke, je Konto auf
  /// dem Gerät.
  Widget _outdoorSection() {
    return GainerGroupedSection(
      header: 'Draußen',
      footer:
          'Pausiert, wenn du draußen stehen bleibst, und setzt fort, sobald '
          'du weiterläufst oder -fährst.',
      children: [
        ValueListenableBuilder<CardioOutdoorPreferences>(
          valueListenable: _preferences.outdoor,
          builder: (context, outdoor, _) => GainerListRow(
            title: 'Auto-Pause',
            trailing: GainerSwitch(
              key: const ValueKey('cardio-settings-auto-pause'),
              value: outdoor.autoPauseEnabled,
              onChanged: (value) => _save(
                () => _preferences.updateOutdoor(
                  (current) => current.copyWith(autoPauseEnabled: value),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Sprachansagen und ihr Intervall; das Intervall ist ohne Ansagen
  /// gedimmt und nicht bedienbar. Die Fußnote nennt die Kilometeransage
  /// bei Einheiten mit Strecke (#823).
  Widget _voiceSection(CardioPreferenceValues values) {
    return GainerGroupedSection(
      header: 'Sprache',
      footer: values.voiceEnabled
          ? 'Alarme und Phasenwechsel werden angesagt, Musik wird dabei '
                'leiser; die Mitteilung bleibt dann stumm. Mit Strecke '
                'kommt jeder volle Kilometer mit Tempo dazu.'
          : 'Ansagen über Kopfhörer, auch bei gesperrtem Display; dann '
                'auch regelmäßig mit Puls und Dauer und mit Strecke zu '
                'jedem vollen Kilometer.',
      children: [
        GainerListRow(
          title: 'Sprachansagen',
          trailing: GainerSwitch(
            key: const ValueKey('cardio-settings-voice'),
            value: values.voiceEnabled,
            onChanged: (value) =>
                _update((current) => current.copyWith(voiceEnabled: value)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(GainerSpacing.m),
          child: Opacity(
            opacity: values.voiceEnabled ? 1 : 0.4,
            child: IgnorePointer(
              key: const ValueKey('cardio-settings-voice-interval'),
              ignoring: !values.voiceEnabled,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Caption('Regelmäßige Ansage in Minuten'),
                  const SizedBox(height: GainerSpacing.xs),
                  GainerSegmentedControl<int>(
                    options: {
                      for (final minutes
                          in CardioPreferenceValues.voiceIntervalOptions)
                        minutes: minutes == 0 ? 'Aus' : '$minutes',
                    },
                    value: values.voiceIntervalMinutes,
                    onChanged: (minutes) => _update(
                      (current) =>
                          current.copyWith(voiceIntervalMinutes: minutes),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _zones(CardioPreferenceValues values) {
    final zones = values.zones;
    if (zones.isEmpty) {
      return const GainerGroupedSection(
        header: 'Zonen',
        children: [
          Padding(
            padding: EdgeInsets.all(GainerSpacing.m),
            child: _Caption(
              'Trage unter „Persönliche Daten“ Geburtsdatum oder Maximalpuls '
              'ein, dann erscheinen hier fünf Zonen.',
            ),
          ),
        ],
      );
    }
    return GainerGroupedSection(
      header: 'Zonen',
      footer: 'Anteile vom Maximalpuls; mit Ruhepuls nach Karvonen.',
      children: [
        for (final zone in zones)
          GainerListRow(
            title: 'Zone ${zone.number}',
            value: '${zone.lowBpm}–${zone.highBpm} bpm',
          ),
      ],
    );
  }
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
