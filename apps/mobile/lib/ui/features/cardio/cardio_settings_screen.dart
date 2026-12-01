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
  ) async {
    try {
      await _preferences.update(change);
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
        ValueListenableBuilder<CardioPreferenceValues>(
          valueListenable: _preferences.values,
          builder: (context, values, _) => _content(values),
        ),
      ],
    );
  }

  Widget _content(CardioPreferenceValues values) {
    final digits = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ];
    final max = values.effectiveMaxHeartRate;
    final personalData = _preferences.personalData;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: 'Puls',
          footer:
              'Maximalpuls und Ruhepuls stehen unter „Persönliche Daten“. '
              'Ohne Maximalpuls schätzt Gainer ihn aus dem Alter, mit Ruhepuls '
              'rechnen die Zonen nach Karvonen. Der Maximalpuls zählt '
              'höchstens mit ${CardioZones.maxHeartRateLimit} bpm, weil '
              'Zielbereiche dort enden.',
          children: [
            GainerListRow(
              key: const ValueKey('cardio-settings-heart-data'),
              title: 'Herzdaten',
              leadingIcon: CupertinoIcons.person_crop_circle,
              value: max == null ? 'nicht eingetragen' : '$max bpm max.',
              showChevron: personalData != null,
              onTap: personalData == null
                  ? null
                  : () => openPersonalData(context, personalData),
            ),
          ],
        ),
        if (widget.feature case final feature? when feature.body != null) ...[
          const SizedBox(height: GainerSpacing.l),
          GainerGroupedSection(
            header: 'Ruhe',
            footer:
                'Eine geführte Messung mit Pulsgurt liefert Ruhepuls und HRV '
                'für den Check-in.',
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
          header: 'Einheit',
          footer:
              'Vorlagen teilen eine Einheit in Phasen mit wechselndem Ziel, '
              'z. B. 4×4. Nach dem Krafttraining bietet die Zusammenfassung '
              'an, direkt Cardio zu starten.',
          children: [
            GainerListRow(
              key: const ValueKey('cardio-settings-templates'),
              title: 'Vorlagen',
              value: '${values.allTemplates.length}',
              leadingIcon: CupertinoIcons.list_bullet,
              showChevron: true,
              onTap: () =>
                  openCardioTemplates(context, preferences: _preferences),
            ),
            GainerListRow(
              title: 'Cardio nach Krafttraining anbieten',
              trailing: CupertinoSwitch(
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
              'Minuten pro Woche im Zielbereich (30 bis 600). Die Statistik '
              'zeigt dein Ziel als Linie.',
          children: [
            GainerTextFieldRow(
              label: 'Pro Woche',
              unit: 'min',
              controller: _weekly,
              fieldKey: const ValueKey('cardio-settings-weekly'),
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              errorText: _errors['weekly'],
              onChanged: (text) {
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
                _update(
                  (current) => current.copyWith(weeklyTargetMinutes: value),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: 'Alarm',
          footer:
              'Gainer meldet sich, wenn dein Puls nach der Aufwärmzeit länger '
              'außerhalb des Zielbereichs liegt.',
          children: [
            GainerListRow(
              title: 'Alarm bei Verlassen des Zielbereichs',
              trailing: CupertinoSwitch(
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
                  CardioWarmupPicker(
                    seconds: values.warmupSeconds,
                    onChanged: (seconds) => _update(
                      (current) => current.copyWith(warmupSeconds: seconds),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: 'Sprache',
          footer: values.voiceEnabled
              ? 'Gainer sagt Alarme und Phasenwechsel an. Musik wird dabei '
                    'leiser. Die Ansage erscheint zusätzlich zur '
                    'Benachrichtigung, die dann ohne Ton bleibt.'
              : 'Mit Sprachansagen hörst du Alarme und Phasenwechsel über '
                    'Kopfhörer, auch bei gesperrtem Display. Dann lässt sich '
                    'auch eine regelmäßige Ansage von Puls und Dauer wählen.',
          children: [
            GainerListRow(
              title: 'Sprachansagen',
              trailing: CupertinoSwitch(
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
        ),
        const SizedBox(height: GainerSpacing.l),
        _zones(values),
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
              'Trage unter „Persönliche Daten“ Geburtsdatum oder maximale '
              'Herzfrequenz ein, dann zeigt Gainer hier die fünf Zonen.',
            ),
          ),
        ],
      );
    }
    return GainerGroupedSection(
      header: 'Zonen',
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
