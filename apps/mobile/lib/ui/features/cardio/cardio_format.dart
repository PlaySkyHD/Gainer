import 'package:flutter/cupertino.dart';

import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/cardio/cardio_zones.dart';
import '../../../domain/models/german_number_format.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../training/rest_timer_format.dart';

export '../training/rest_timer_format.dart' show formatClockDuration;

/// Symbol der Sportart in Liste, Kalender, Detail und Start-Sheet.
IconData cardioActivityIcon(CardioActivityType type) => switch (type) {
  CardioActivityType.indoorCycling => CupertinoIcons.speedometer,
  CardioActivityType.running => CupertinoIcons.hare_fill,
  CardioActivityType.walking => CupertinoIcons.tortoise_fill,
  CardioActivityType.hiking => CupertinoIcons.tree,
  CardioActivityType.outdoorCycling => CupertinoIcons.location_north_fill,
  CardioActivityType.rowing => CupertinoIcons.arrow_left_right,
  CardioActivityType.elliptical => CupertinoIcons.arrow_2_circlepath,
  CardioActivityType.skiErgometer => CupertinoIcons.snow,
  CardioActivityType.stairStepper => CupertinoIcons.chart_bar_alt_fill,
  CardioActivityType.treadmill => CupertinoIcons.arrow_right_arrow_left_square,
};

/// Auswahl der Sportart als Aktions-Sheet; liefert null bei Abbruch.
Future<CardioActivityType?> pickCardioActivityType(
  BuildContext context, {
  required String title,
  required CardioActivityType selected,
  Iterable<CardioActivityType> options = CardioActivityType.values,
}) {
  return showGainerActionSheet<CardioActivityType>(
    context: context,
    title: title,
    groups: [
      [
        for (final type in options)
          GainerSheetAction(
            label: type.label,
            icon: type == selected
                ? CupertinoIcons.checkmark_circle_fill
                : cardioActivityIcon(type),
            value: type,
          ),
      ],
    ],
  );
}

/// Ø-Steigung des Laufbands mit genau einer Nachkommastelle: „2,0 %“ (#937).
String formatInclinePercent(double value) =>
    '${value.toStringAsFixed(1).replaceFirst('.', ',')} %';

/// „132 bpm“.
String formatBpm(num value) =>
    '${formatGermanNumber(value, maxDecimals: 0)} bpm';

/// Ø-Puls mit höchstens einer Nachkommastelle: „128,5 bpm“.
String formatAverageBpm(double value) => '${formatGermanNumber(value)} bpm';

/// Pulsänderung mit Vorzeichen und Minuszeichen: „−28 bpm“, „+3 bpm“.
String formatBpmChange(int change) {
  final sign = switch (change) {
    < 0 => '−',
    > 0 => '+',
    _ => '',
  };
  return '$sign${change.abs()} bpm';
}

/// „78 %“.
String formatPercent(double share) => '${(share * 100).round()} %';

/// Dauer im Fließtext, etwa in Listen: die Uhr-Dauer nach
/// [formatClockDuration] mit Einheit, „18:20 min“ bzw. ab einer Stunde
/// „1:02:40 h“. Für Anzeigen mit Beschriftung („Dauer“) ohne Einheit
/// [formatClockDuration] nutzen.
String formatCardioDuration(Duration duration) {
  final unit = duration.inHours > 0 ? 'h' : 'min';
  return '${formatClockDuration(duration)} $unit';
}

/// Countdown nach [formatClockDuration], etwa „0:42“ oder „2:30“.
String formatCountdown(Duration remaining) => formatClockDuration(remaining);

/// Statustext der Zonenlogik.
String cardioZoneLabel(HeartRateZoneState state, {required bool hasSensor}) =>
    switch (state) {
      HeartRateZoneState.inZone => 'Im Zielbereich',
      HeartRateZoneState.above => 'Zu hoch',
      HeartRateZoneState.below => 'Zu niedrig',
      HeartRateZoneState.noSignal => 'Kein Signal',
      HeartRateZoneState.none => hasSensor ? 'Kein Signal' : 'Kein Gurt',
    };

/// Symbol des Zonenstatus, damit er ohne Farbe erkennbar ist (Spec 3.4):
/// „Im Zielbereich“ mit Haken, „Zu hoch“ mit ↑, „Zu niedrig“ mit ↓. Ohne
/// Signal steht nur das Wort.
IconData? cardioZoneSymbol(HeartRateZoneState state) => switch (state) {
  HeartRateZoneState.inZone => CupertinoIcons.checkmark_alt,
  HeartRateZoneState.above => CupertinoIcons.arrow_up,
  HeartRateZoneState.below => CupertinoIcons.arrow_down,
  HeartRateZoneState.noSignal || HeartRateZoneState.none => null,
};

/// Farbe des Zonenstatus. Normal ist neutral (Textfarbe), nur Abweichungen
/// haben Farbe: „Zu hoch“ Rot, „Zu niedrig“ Stahlblau. Die Farbe trägt nie
/// allein, dazu gehören [cardioZoneSymbol] und [cardioZoneLabel].
///
/// Alle Farben kommen aus [colors], der Palette im Kontext (R5 B.5): So
/// gilt im Anzeigefenster die Fensterpalette und in jeder Farbwelt deren
/// Textfarbe. [context] bleibt für Aufrufer anderer Bereiche in der
/// Signatur.
Color cardioZoneColor(
  BuildContext context,
  GainerColors colors,
  HeartRateZoneState state,
) => switch (state) {
  HeartRateZoneState.inZone => colors.primaryText,
  HeartRateZoneState.above => colors.destructive,
  HeartRateZoneState.below => colors.info,
  _ => colors.secondaryText,
};

/// Zonenstatus als Symbol und Wort in der Statusfarbe, etwa „↑ Zu hoch“.
/// VoiceOver liest nur das Wort; das Symbol wiederholt es für den Blick.
class CardioZoneStatus extends StatelessWidget {
  const CardioZoneStatus({
    required this.state,
    required this.hasSensor,
    this.style,
    this.textKey,
    super.key,
  });

  final HeartRateZoneState state;
  final bool hasSensor;

  /// Schriftrolle ohne Farbe; Standard `headline`.
  final TextStyle? style;

  /// Key des Worts, etwa für Tests, die Text und Farbe lesen.
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final color = cardioZoneColor(context, colors, state);
    final text = (style ?? GainerTypography.headline).copyWith(color: color);
    final symbol = cardioZoneSymbol(state);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (symbol != null) ...[
          ExcludeSemantics(
            child: Icon(
              symbol,
              key: const ValueKey('cardio-zone-symbol'),
              size: GainerDesign.glyph(context, text.fontSize ?? 17),
              color: color,
            ),
          ),
          const SizedBox(width: GainerSpacing.xxs),
        ],
        Flexible(
          child: Text(
            cardioZoneLabel(state, hasSensor: hasSensor),
            key: textKey,
            textAlign: TextAlign.center,
            style: text,
          ),
        ),
      ],
    );
  }
}

/// Text für ein Bluetooth-Problem.
String bluetoothProblemText(BluetoothProblem problem) => switch (problem) {
  BluetoothProblem.poweredOff =>
    'Bluetooth ist aus. Schalte es ein, um einen Gurt zu verbinden.',
  BluetoothProblem.unauthorized =>
    'Gainer darf Bluetooth nicht nutzen. Erlaube es in den Einstellungen.',
  BluetoothProblem.unsupported =>
    'Dieses Gerät unterstützt kein Bluetooth für Pulsgurte.',
};

/// Gurtzustand für Zeilen: „Verbunden · Akku 80 %“.
String cardioSensorStatus(
  HeartRateConnectionState state, {
  int? batteryPercent,
}) {
  final connection = switch (state) {
    HeartRateConnectionState.connected => 'Verbunden',
    HeartRateConnectionState.connecting ||
    HeartRateConnectionState.reconnecting => 'Verbinde …',
    HeartRateConnectionState.idle => 'Nicht verbunden',
  };
  return batteryPercent == null
      ? connection
      : '$connection · Akku $batteryPercent\u00A0%';
}

/// Status der Apple Watch als Pulsquelle. Sie liefert erst, wenn eine
/// Einheit die Watch-App gestartet hat.
String cardioWatchStatus(HeartRateConnectionState state) => switch (state) {
  HeartRateConnectionState.connected => 'Verbunden',
  HeartRateConnectionState.connecting ||
  HeartRateConnectionState.reconnecting => 'Verbinde …',
  HeartRateConnectionState.idle => 'Startet mit der Einheit',
};

/// Dauer einer Phase nach [formatClockDuration]: „10:00“, ab einer Stunde
/// „1:05:00“.
String formatPhaseDuration(int seconds) =>
    formatClockDuration(Duration(seconds: seconds));

/// Ziel einer aufgelösten Phase: „152–171 bpm“ oder „Kein Ziel“.
String formatPhaseZone(CardioPhase phase) =>
    phase.zone == null ? 'Kein Ziel' : '${phase.zone} bpm';

/// Ziel einer Vorlagenphase: „Zone 2 · 114–133“, „140–150 bpm“ oder „Kein
/// Ziel“. Ohne bekannte [zones] fehlt bei Zonenzielen die bpm-Angabe.
String formatTemplateTarget(
  CardioPhaseTarget target, [
  List<CardioZone> zones = const [],
]) {
  switch (target) {
    case CardioZoneTarget(:final number):
      final zone = zones.where((z) => z.number == number).firstOrNull;
      return zone == null
          ? 'Zone $number'
          : 'Zone $number · ${zone.lowBpm}–${zone.highBpm}';
    case CardioBpmTarget(:final low, :final high):
      return '$low–$high bpm';
    case CardioNoTarget():
      return 'Kein Ziel';
  }
}

/// Eine Zeile je Phase: „Aufwärmen 10:00 · Zone 2 · 114–133“.
String formatTemplatePhase(
  CardioTemplatePhase phase, [
  List<CardioZone> zones = const [],
]) =>
    '${phase.name} ${formatPhaseDuration(phase.durationSeconds)} · '
    '${formatTemplateTarget(phase.target, zones)}';

/// Gesamtdauer einer Vorlage als Zeitspanne nach [formatGermanSpan]:
/// „30 min“, „1 h 5 min“.
String formatTemplateTotal(int seconds) =>
    formatGermanSpan(Duration(seconds: seconds));

// Strecke (#823): Distanz, Tempo und Geschwindigkeit.

/// Distanz einer laufenden Strecke in km, auf 10 m abgeschnitten, damit ein
/// Wert wie „5“ erst steht, wenn die 5 km voll sind: „4,21“.
String formatTrackKm(double meters) =>
    formatGermanNumber((meters / 10).floor() / 100, maxDecimals: 2);

/// „4,21 Kilometer“ für VoiceOver.
String spokenTrackKm(double meters) => '${formatTrackKm(meters)} Kilometer';

/// Gespeicherte Distanz in km mit höchstens zwei Nachkommastellen: „5,03“.
String formatDistanceKm(double km) => formatGermanNumber(km, maxDecimals: 2);

/// Tempo in s/km als Uhr-Dauer ohne Einheit: „5:12“.
String formatPace(double secondsPerKm) =>
    formatClockDuration(Duration(seconds: secondsPerKm.round()));

/// Tempo für VoiceOver: „5 Minuten 12 pro Kilometer“, volle Minuten ohne
/// Sekunden („6 Minuten pro Kilometer“).
String spokenPace(double secondsPerKm) {
  final total = secondsPerKm.round();
  final minutes = total ~/ 60;
  final seconds = total % 60;
  final unit = minutes == 1 ? 'Minute' : 'Minuten';
  return seconds == 0
      ? '$minutes $unit pro Kilometer'
      : '$minutes $unit $seconds pro Kilometer';
}

/// Geschwindigkeit in km/h ohne Einheit, höchstens eine Nachkommastelle:
/// „28,4“.
String formatSpeed(double kmh) => formatGermanNumber(kmh);

/// „28,4 Kilometer pro Stunde“ für VoiceOver.
String spokenSpeed(double kmh) =>
    '${formatGermanNumber(kmh)} Kilometer pro Stunde';

/// Aktive Sekunden einer Distanz als Tempo (s/km) bzw. auf dem Rad als
/// km/h; null ohne Distanz oder Zeit.
double? trackTempoOf({
  required double meters,
  required double seconds,
  required bool cycling,
}) {
  if (meters <= 0 || seconds <= 0) return null;
  return cycling ? meters / seconds * 3.6 : seconds / (meters / 1000);
}

/// Tempo bzw. Geschwindigkeit ohne Einheit: zu Fuß „5:12“, Rad „28,4“.
String formatTrackTempo(double value, {required bool cycling}) =>
    cycling ? formatSpeed(value) : formatPace(value);

/// Gesprochenes Tempo bzw. gesprochene Geschwindigkeit.
String spokenTrackTempo(double value, {required bool cycling}) =>
    cycling ? spokenSpeed(value) : spokenPace(value);

/// Name einer Bestzeit-Distanz: „5 km“, „Halbmarathon“, „Marathon“.
String formatBestEffortDistance(int meters) => switch (meters) {
  21097 => 'Halbmarathon',
  42195 => 'Marathon',
  _ => '${formatGermanNumber(meters / 1000, maxDecimals: 3)} km',
};
