import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'color_math.dart';
import 'palette_cases.dart';

/// Gleicht die Dart-Paletten 1:1 mit dem Prüfskript ab. Die JSON-Datei ist
/// die Ausgabe von `graphit_palettes.py --json` (Spec 12.3, P0a); wer einen
/// Wert ändert, ändert ihn zuerst im Skript, lässt es grün laufen und kopiert
/// die Ausgabe hierher.
void main() {
  final expected = jsonDecode(
    File('test/ui/core/theme/graphit_expected.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final neutral = expected['neutral'] as Map<String, dynamic>;
  final worlds = expected['worlds'] as Map<String, dynamic>;
  final status = expected['status'] as Map<String, dynamic>;

  /// Rolle aus dem Skript → Getter der Palette.
  final roles = <String, Color Function(GainerColors)>{
    'background': (c) => c.background,
    'surface': (c) => c.surface,
    'elevatedSurface': (c) => c.elevatedSurface,
    'separator': (c) => c.separator,
    'edge': (c) => c.edge,
    'fieldBorder': (c) => c.fieldBorder,
    'highlight': (c) => c.highlight,
    'track': (c) => c.track,
    'segmentTrack': (c) => c.segmentTrack,
    'segmentThumb': (c) => c.segmentThumb,
    'primaryText': (c) => c.primaryText,
    'secondaryText': (c) => c.secondaryText,
    'placeholderText': (c) => c.placeholderText,
    'disabledText': (c) => c.disabledText,
    'control': (c) => c.control,
    'accent': (c) => c.accent,
    'onAccent': (c) => c.onAccent,
    'onSignal': (c) => c.onAccentFill,
    'signalEdge': (c) => c.signalEdge,
    'warning': (c) => c.warning,
    'warningFill': (c) => c.warningFill,
    'onWarningFill': (c) => c.onWarningFill,
    'destructive': (c) => c.destructive,
    'destructiveFill': (c) => c.destructiveFill,
    'onDestructiveFill': (c) => c.onDestructiveFill,
    'macro': (c) => c.macro,
    'needle': (c) => c.needle,
    'pressShade': (c) => c.pressShade,
  };

  test('das Skript beschreibt jede Rolle, die der Test abgleicht', () {
    for (final MapEntry(key: palette, value: values) in neutral.entries) {
      expect(
        (values as Map<String, dynamic>).keys.toSet(),
        roles.keys.toSet(),
        reason: palette,
      );
    }
  });

  for (final world in GainerColorWorlds.all) {
    group('Farbwelt ${world.id}', () {
      final json = worlds[world.id] as Map<String, dynamic>?;

      test('steht mit Name und vier Signalwerten im Skript', () {
        expect(json, isNotNull, reason: 'Welt fehlt in graphit_expected.json');
        expect(world.name, json!['name']);
        expect(hex(world.signals.dark), json['dark']);
        expect(hex(world.signals.darkHighContrast), json['darkHC']);
        expect(hex(world.signals.light), json['light']);
        expect(hex(world.signals.lightHighContrast), json['lightHC']);
      });

      for (final palette in paletteCases(world)) {
        test('Palette ${palette.name} gleicht dem Skript', () {
          final values = neutral[palette.name] as Map<String, dynamic>;
          final signal = json![palette.slot] as String;
          for (final MapEntry(key: role, value: read) in roles.entries) {
            final raw = values[role] as String?;
            final color = read(palette.colors);
            switch ((role, raw)) {
              case ('fieldBorder', null):
                expect(
                  color.a,
                  0,
                  reason: '${palette.name}.fieldBorder ist transparent',
                );
              case ('signalEdge', null):
                expect(
                  hex(color),
                  signal,
                  reason: '${palette.name}.signalEdge ist das Signal',
                );
              case (_, final String value):
                expect(color.a, 1, reason: '${palette.name}.$role deckend');
                expect(hex(color), value, reason: '${palette.name}.$role');
              case (_, null):
                fail('${palette.name}.$role fehlt im Skript');
            }
          }
          expect(
            hex(palette.colors.accentFill),
            signal,
            reason: '${palette.name}.accentFill',
          );
          expect(palette.colors.signal, palette.colors.accentFill);
          expect(palette.colors.onSignal, palette.colors.onAccentFill);
          // Makros sind einfarbig (Spec 3.4): die Makrorolle ist der
          // Sekundärtext.
          expect(
            palette.colors.macro,
            palette.colors.secondaryText,
            reason: palette.name,
          );
        });
      }
    });
  }

  test('Statusfarben gleichen dem Skript', () {
    for (final (slot, brightness, highContrast) in [
      ('dark', Brightness.dark, false),
      ('darkHC', Brightness.dark, true),
      ('light', Brightness.light, false),
      ('lightHC', Brightness.light, true),
    ]) {
      expect(
        hex(GainerStatusColors.success(brightness, highContrast: highContrast)),
        (status['success'] as Map<String, dynamic>)[slot],
        reason: 'success $slot',
      );
      expect(
        hex(GainerStatusColors.info(brightness, highContrast: highContrast)),
        (status['info'] as Map<String, dynamic>)[slot],
        reason: 'info $slot',
      );
      // Cardio ist keine eigene Farbe mehr (Spec 3.2); Erfolg ist
      // Textfarbe.
      expect(
        GainerStatusColors.success(brightness, highContrast: highContrast),
        GainerColors.forBrightness(
          brightness,
          highContrast: highContrast,
        ).primaryText,
      );
    }
  });
}
