import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'color_math.dart';
import 'palette_cases.dart';

/// Gleicht die Dart-Paletten 1:1 mit dem Prüfskript ab. Die JSON-Datei ist
/// die Ausgabe von `r5_palettes.py --json` (R5 B.9); wer einen Wert ändert,
/// ändert ihn zuerst im Skript, lässt es grün laufen und kopiert die Ausgabe
/// hierher.
void main() {
  final expected = jsonDecode(
    File('test/ui/core/theme/color_worlds_expected.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final worlds = expected['worlds'] as Map<String, dynamic>;
  final palettes = expected['palettes'] as Map<String, dynamic>;
  final styles = expected['styles'] as Map<String, dynamic>;
  final macros = expected['macros'] as Map<String, dynamic>;
  final status = expected['status'] as Map<String, dynamic>;

  /// Anteil des Signals in den Tönungen je Welt (Graphit 9 %, sonst 12 %).
  double tintOf(GainerColorWorld world) =>
      ((worlds[world.id] as Map<String, dynamic>)['tint'] as num).toDouble();

  /// Rolle aus dem Skript → Getter der Palette (39 Rollen).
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
    'signal': (c) => c.accentFill,
    'onSignal': (c) => c.onAccentFill,
    'signalEdge': (c) => c.signalEdge,
    'macro': (c) => c.macro,
    'needle': (c) => c.needle,
    'pressShade': (c) => c.pressShade,
    'warning': (c) => c.warning,
    'warningFill': (c) => c.warningFill,
    'onWarningFill': (c) => c.onWarningFill,
    'destructive': (c) => c.destructive,
    'destructiveFill': (c) => c.destructiveFill,
    'onDestructiveFill': (c) => c.onDestructiveFill,
    'info': (c) => c.info,
    'protein': (c) => c.protein,
    'carbohydrate': (c) => c.carbohydrate,
    'fat': (c) => c.fat,
    'accentText': (c) => c.accentText,
    'kicker': (c) => c.kicker,
    'doneTint': (c) => c.doneTint,
    'selectionFill': (c) => c.selectionFill,
    'selectionFrame': (c) => c.selectionFrame,
    'gradientStart': (c) => c.gradientStart,
  };

  /// Stilmerkmal aus dem Skript → Getter des Stils.
  final styleFields = <String, Object Function(GainerWorldStyle)>{
    'maxSurfaceStep': (s) => s.maxSurfaceStep,
    'accentText': (s) => s.accentText,
    'glow': (s) => s.glow,
    'glowOpacity': (s) => s.glowOpacity,
    'gradient': (s) => s.gradient,
    'doneTint': (s) => s.doneTint,
    'selectionTint': (s) => s.selectionTint,
  };

  test('das Skript beschreibt jede Rolle und jedes Stilmerkmal', () {
    expect(expected['version'], 'r5');
    for (final world in palettes.values.cast<Map<String, dynamic>>()) {
      for (final MapEntry(key: palette, value: values) in world.entries) {
        expect(
          (values as Map<String, dynamic>).keys.toSet(),
          roles.keys.toSet(),
          reason: palette,
        );
      }
    }
    for (final world in styles.values.cast<Map<String, dynamic>>()) {
      for (final MapEntry(key: palette, value: values) in world.entries) {
        expect(
          (values as Map<String, dynamic>).keys.toSet(),
          styleFields.keys.toSet(),
          reason: palette,
        );
      }
    }
  });

  test('Registry: Standard, Reihenfolge und alte Ids wie im Skript', () {
    expect(GainerColorWorlds.standard.id, expected['standard']);
    expect(GainerColorWorlds.all.map((w) => w.id), worlds.keys);
    expect(GainerColorWorlds.legacyIds, expected['legacyIds']);
  });

  for (final world in GainerColorWorlds.all) {
    group('Farbwelt ${world.id}', () {
      final json = worlds[world.id] as Map<String, dynamic>?;
      final cases = paletteCases(world);

      test('Name, Kurzbeschreibung, Familie, Stil und Signale', () {
        expect(json, isNotNull, reason: 'Welt fehlt im Skript');
        expect(world.name, json!['name']);
        expect(world.summary, json['summary']);
        expect(world.family.id, json['family']);
        expect(_styleName(cases), json['style']);
        final signals = json['signals'] as Map<String, dynamic>;
        expect(hex(world.signals.dark), signals['dark']);
        expect(hex(world.signals.darkHighContrast), signals['darkHC']);
        expect(hex(world.signals.light), signals['light']);
        expect(hex(world.signals.lightHighContrast), signals['lightHC']);
      });

      for (final palette in cases) {
        test('Palette ${palette.name} gleicht dem Skript', () {
          final values =
              (palettes[world.id] as Map<String, dynamic>)[palette.name]
                  as Map<String, dynamic>;
          final c = palette.colors;
          for (final MapEntry(key: role, value: read) in roles.entries) {
            final raw = values[role] as String?;
            final color = read(c);
            switch ((role, raw)) {
              case ('fieldBorder', null):
                expect(
                  color.a,
                  0,
                  reason: '${palette.name}.fieldBorder ist transparent',
                );
              case (_, final String value):
                expect(color.a, 1, reason: '${palette.name}.$role deckend');
                expect(hex(color), value, reason: '${palette.name}.$role');
              case (_, null):
                fail('${palette.name}.$role fehlt im Skript');
            }
          }
          expect(hex(c.accentFill), hex(palette.signalOf(world)));
          expect(c.signal, c.accentFill);
          expect(c.onSignal, c.onAccentFill);
          // Wasser und neutrale Nebenskalen bleiben Sekundärtext.
          expect(c.macro, c.secondaryText, reason: palette.name);
        });

        test('Stil ${palette.name} gleicht dem Skript', () {
          final values =
              (styles[world.id] as Map<String, dynamic>)[palette.name]
                  as Map<String, dynamic>;
          for (final MapEntry(key: field, value: read) in styleFields.entries) {
            final want = values[field];
            final got = read(palette.style);
            if (want is num) {
              expect((got as num).toDouble(), want.toDouble(), reason: field);
            } else {
              expect(got, want, reason: field);
            }
          }
        });

        test('Makros, Info und Erfolg ${palette.name} je Stufe', () {
          final c = palette.colors;
          final stage = macros[palette.slot] as Map<String, dynamic>;
          expect(hex(c.protein), stage['protein']);
          expect(hex(c.carbohydrate), stage['carbohydrate']);
          expect(hex(c.fat), stage['fat']);
          expect(
            hex(c.info),
            (status['info'] as Map<String, dynamic>)[palette.slot],
          );
          expect(status['success'], 'primaryText');
        });

        test('Tönungen ${palette.name} sind 8-bit-Mischungen des Signals', () {
          final c = palette.colors;
          final mixed = blend8(c.signal, c.surface, tintOf(world));
          expect(
            hex(c.doneTint),
            palette.style.doneTint ? hex(mixed) : hex(c.surface),
          );
          expect(
            hex(c.selectionFill),
            palette.style.selectionTint ? hex(mixed) : hex(c.elevatedSurface),
          );
        });
      }
    });
  }

  test('Statusfassade der Standardwelt gleicht dem Skript', () {
    for (final (slot, brightness, highContrast) in [
      ('dark', Brightness.dark, false),
      ('darkHC', Brightness.dark, true),
      ('light', Brightness.light, false),
      ('lightHC', Brightness.light, true),
    ]) {
      expect(
        hex(GainerStatusColors.info(brightness, highContrast: highContrast)),
        (status['info'] as Map<String, dynamic>)[slot],
        reason: 'info $slot',
      );
      expect(
        GainerStatusColors.success(brightness, highContrast: highContrast),
        GainerColors.forBrightness(
          brightness,
          highContrast: highContrast,
        ).primaryText,
        reason: 'success $slot',
      );
    }
  });
}

/// Name des Stils einer Welt wie im Skript: „tiefe“ mit Glow, „akzent“ mit
/// Akzenttext ohne Glow (Graphit dunkel), sonst „flach“.
String _styleName(List<PaletteCase> cases) {
  if (cases.any((c) => c.style.glow)) return 'tiefe';
  if (cases.any((c) => c.style.accentText)) return 'akzent';
  return 'flach';
}
