import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'color_math.dart';
import 'palette_cases.dart';

/// Prüft jede Farbwelt in allen acht Paletten gegen WCAG 2.2 AA (Text 4,5:1,
/// Bedienelemente und Grafiken 3:1), die Regeln aus Spec 3.5 Punkt 1 bis 3
/// und die neuen Regeln aus R5 C.6. Mit „Kontrast erhöhen“ gilt für
/// Fließ- und Sekundärtext AAA (7:1). Gerechnet wie das Prüfskript
/// `r5_palettes.py` (8-bit-Mischungen über `blend8`).
void main() {
  // Ein Test je Palette; die Regeln laufen darin nacheinander und nennen
  // im Fehler ihren Namen.
  for (final (world, palette) in allPaletteCases()) {
    test('${world.id}/${palette.name}', () {
      _baseRules(palette);
      _statusAndAccentRules(palette);
      _macroRules(palette);
      _depthRules(palette);
      _selectionRules(palette);
    });
  }

  for (final world in GainerColorWorlds.all) {
    test('${world.id}: Anzeigefenster zu 96 % über der Seite', () {
      for (final (window, page) in windowOverPages(world)) {
        _check('${window.name} über ${page.name}', () {
          _windowOver(window, page);
        });
      }
    });
  }

  testWidgets('GainerDesign folgt „Kontrast erhöhen“', (tester) async {
    late GainerColors seen;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          platformBrightness: Brightness.light,
          highContrast: true,
        ),
        child: GainerDesign(
          child: Builder(
            builder: (context) {
              seen = GainerDesign.colorsOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(seen, same(GainerColors.lightHighContrast));
  });
}

/// Führt eine benannte Regel aus und stellt ihren Namen der Meldung voran.
void _check(String name, void Function() body) {
  try {
    body();
  } on TestFailure catch (failure) {
    throw TestFailure('$name: ${failure.message}');
  }
}

void _atLeast(double value, double limit, String reason) =>
    expect(value, greaterThanOrEqualTo(limit), reason: reason);

void _cvd(Color a, Color b, String reason) {
  final cvd = deltaEMin(a, b);
  _atLeast(cvd.distance, 0.045, '$reason (${cvd.vision.name})');
}

/// Grenze für Fließ- und Sekundärtext, Akzenttext, Kicker und Status.
double _body(PaletteCase palette) => palette.highContrast ? 7.0 : 4.5;

/// Grenze für Platzhalter.
double _placeholder(PaletteCase palette) => palette.highContrast ? 5.5 : 4.5;

/// Seite, Panel und Feld.
Map<String, Color> _surfaces(GainerColors c) => {
  'background': c.background,
  'surface': c.surface,
  'elevatedSurface': c.elevatedSurface,
};

/// Spec 3.5 Punkt 1 bis 3, unverändert bis auf die Flächenstufe je Stil
/// (R5 C.6 Regel 1).
void _baseRules(PaletteCase palette) {
  final c = palette.colors;
  final hc = palette.highContrast;
  final body = _body(palette);
  Color pressed(Color fill) => blend8(c.pressShade, fill, .08);

  for (final MapEntry(key: surfaceName, value: surface) in _surfaces(
    c,
  ).entries) {
    _check('Text und Grafik auf $surfaceName', () {
      _atLeast(contrast(c.primaryText, surface), 7, 'primaryText');
      _atLeast(contrast(c.secondaryText, surface), body, 'secondaryText');
      for (final (role, color) in [
        ('accent', c.accent),
        ('warning', c.warning),
        ('destructive', c.destructive),
      ]) {
        _atLeast(contrast(color, surface), 4.5, role);
      }
      // Platzhalter tragen Vorwerte wie „zuletzt 82,5“ und gelten als Text
      // (WCAG 1.4.3).
      _atLeast(
        contrast(c.placeholderText, surface),
        _placeholder(palette),
        'placeholderText',
      );
      _atLeast(contrast(c.macro, surface), 3, 'macro');
      _atLeast(contrast(c.control, surface), 3, 'control');
      _atLeast(contrast(c.needle, surface), 3, 'needle');
    });
  }

  _check('Schrift auf gefüllten Flächen', () {
    final filled = hc ? 7.0 : 4.5;
    _atLeast(contrast(c.onAccent, c.accent), filled, 'Umkehrung');
    _atLeast(contrast(c.onSignal, c.signal), filled, 'onSignal/signal');
    _atLeast(
      contrast(c.onDestructiveFill, c.destructiveFill),
      4.5,
      'onDestructiveFill',
    );
    _atLeast(contrast(c.onWarningFill, c.warningFill), 4.5, 'onWarningFill');
  });

  _check('Warnung und Rot sind getrennt, auch bei Farbfehlsichtigkeit', () {
    _atLeast(hueDistance(c.warning, c.destructive), 20, 'Farbton');
    _cvd(c.warning, c.destructive, 'ΔE Warnung–Rot');
  });

  _check('Deaktiviertes ist blasser als Hinweise', () {
    expect(
      contrast(c.disabledText, c.surface),
      lessThan(contrast(c.placeholderText, c.surface)),
    );
  });

  _check('Balken heben sich vom Feld ab', () {
    for (final (role, color) in [
      ('macro', c.macro),
      ('accent', c.accent),
      ('warning', c.warning),
    ]) {
      _atLeast(contrast(color, c.elevatedSurface), 3, role);
    }
  });

  _check('Platzhalter bleibt von Sekundärtext unterscheidbar', () {
    _atLeast(contrast(c.placeholderText, c.primaryText), 1.8, 'Abstand');
    expect(c.placeholderText, isNot(c.secondaryText));
  });

  if (hc) {
    _check('Kanten und Segmente mit „Kontrast erhöhen“', () {
      _atLeast(contrast(c.separator, c.surface), 3, 'separator');
      _atLeast(contrast(c.edge, c.surface), 3, 'edge/surface');
      _atLeast(contrast(c.edge, c.background), 3, 'edge/background');
      _atLeast(contrast(c.fieldBorder, c.surface), 3, 'fieldBorder');
      _atLeast(contrast(c.segmentThumb, c.segmentTrack), 3, 'segmentThumb');
      _atLeast(contrast(c.primaryText, c.segmentThumb), 4.5, 'Thumb');
      _atLeast(contrast(c.primaryText, c.segmentTrack), 4.5, 'Track');
    });
  } else {
    _check('Kante gruppiert Panels (dekorativ)', () {
      _atLeast(contrast(c.edge, c.background), 1.3, 'edge/background');
      _atLeast(contrast(c.edge, c.surface), 1.25, 'edge/surface');
      expect(c.fieldBorder.a, 0, reason: 'Feldkontur nur in HC');
    });
  }

  // Punkt 2: Rolle auf eigener 10-%-Tönung über dem Panel.
  _check('Akzent, Warnung und Rot auf eigener Tönung', () {
    for (final (role, color) in [
      ('accent', c.accent),
      ('warning', c.warning),
      ('destructive', c.destructive),
    ]) {
      _atLeast(contrast(color, blend8(color, c.surface, .10)), 4.5, role);
    }
  });

  _check('Skala: Zeiger, Makro und Warnung auf der Spur', () {
    _atLeast(contrast(c.needle, c.track), 3, 'needle/track');
    _atLeast(contrast(c.macro, c.track), 3, 'macro/track');
    _atLeast(contrast(c.warning, c.track), 3, 'warning/track');
    expect(c.needle, c.primaryText);
  });

  _signalRules(palette);

  _check('Umkehrung hebt sich von Seite und Panel ab', () {
    _atLeast(contrast(c.accent, c.background), 3, 'background');
    _atLeast(contrast(c.accent, c.surface), 3, 'surface');
  });

  if (palette.isPage) {
    _check('Tableiste (Panel zu 94 % über der Seite)', () {
      final bar = blend8(c.surface, c.background, .94);
      _atLeast(contrast(c.secondaryText, bar), body, 'secondaryText');
      _atLeast(contrast(c.accent, bar), 3, 'Umkehrung');
      _atLeast(contrast(c.selectionFrame, bar), 3, 'Auswahlrahmen');
    });
  }

  _check('Segment-Labels sind lesbar', () {
    final free = hc ? c.primaryText : c.secondaryText;
    _atLeast(contrast(free, c.segmentTrack), 4.5, 'frei');
    _atLeast(contrast(c.primaryText, c.segmentThumb), 4.5, 'gewählt');
  });

  _check('Inhalt gedrückter Tasten bleibt lesbar', () {
    _atLeast(contrast(c.primaryText, pressed(c.elevatedSurface)), 4.5, 'tonal');
    _atLeast(
      contrast(c.destructive, pressed(c.elevatedSurface)),
      4.5,
      'destructive',
    );
    _atLeast(contrast(c.onSignal, pressed(c.signal)), hc ? 7 : 4.5, 'Signal');
    if (hc) {
      _atLeast(
        contrast(c.fieldBorder, pressed(c.elevatedSurface)),
        3,
        'HC-Kontur',
      );
    }
  });

  _check('Gedrückte Zeile hebt sich ab und bleibt lesbar', () {
    _atLeast(contrast(c.highlight, c.surface), 1.2, 'highlight/surface');
    _atLeast(contrast(c.primaryText, c.highlight), 7, 'primaryText');
    _atLeast(contrast(c.secondaryText, c.highlight), body, 'secondary');
    _atLeast(
      contrast(c.placeholderText, c.highlight),
      _placeholder(palette),
      'placeholder',
    );
    _atLeast(contrast(c.control, c.highlight), 3, 'control');
    // Das Anzeigefenster hat keine Listenzeilen.
    if (!palette.isWindow) {
      _atLeast(contrast(c.destructive, c.highlight), 4.5, 'destructive');
      _atLeast(contrast(c.warning, c.highlight), 4.5, 'warning');
    }
  });

  // Spec 3.6: Bedienbares (Feld) hebt sich stärker ab als Gruppen (Panel).
  _check('Bedienbares hebt sich stärker ab als Gruppen', () {
    expect(
      contrast(c.elevatedSurface, c.surface),
      greaterThan(contrast(c.surface, c.background)),
    );
  });

  _check('Flächenstufe Panel/Seite höchstens style.maxSurfaceStep', () {
    expect(
      contrast(c.surface, c.background),
      lessThanOrEqualTo(palette.style.maxSurfaceStep),
    );
    if (palette.style == GainerWorldStyle.flat) {
      expect(contrast(c.surface, c.background), lessThanOrEqualTo(1.06));
    }
  });
}

/// Signal als Fläche: im Dunkeln gegen Spur und Untergrund, sonst mit
/// Kontur.
void _signalRules(PaletteCase palette) {
  final c = palette.colors;
  if (palette.darkish) {
    _check('Signal hebt sich im Dunkeln ab', () {
      _atLeast(contrast(c.signal, c.track), 3, 'signal/track');
      _atLeast(contrast(c.signal, c.background), 3, 'signal/background');
      _atLeast(contrast(c.signal, c.surface), 3, 'signal/surface');
    });
  }
  if (!palette.darkish || palette.highContrast) {
    _check('Signalflächen tragen eine Kontur', () {
      _atLeast(contrast(c.signalEdge, c.surface), 3, 'surface');
      _atLeast(contrast(c.signalEdge, c.background), 3, 'background');
      _atLeast(contrast(c.signalEdge, c.track), 3, 'track');
    });
  } else {
    _check('Signalkontur ist im Dunkeln unsichtbar', () {
      expect(c.signalEdge, c.signal);
    });
  }
}

/// R5 C.6 Regeln 2 und 3: Status, Akzenttext und Kicker als Text.
void _statusAndAccentRules(PaletteCase palette) {
  final c = palette.colors;
  final body = _body(palette);
  _check('Status aus der Palette auf Seite, Panel und Feld', () {
    for (final MapEntry(key: name, value: surface) in _surfaces(c).entries) {
      _atLeast(contrast(c.primaryText, surface), body, 'Erfolg/$name');
      _atLeast(contrast(c.info, surface), body, 'info/$name');
    }
  });

  _check('Akzenttext und Kicker auf Seite, Panel, Feld und gedrückt', () {
    final under = {..._surfaces(c), 'highlight': c.highlight};
    for (final MapEntry(key: name, value: surface) in under.entries) {
      _atLeast(contrast(c.accentText, surface), body, 'accentText/$name');
      _atLeast(contrast(c.kicker, surface), body, 'kicker/$name');
    }
  });

  if (palette.style.accentText) {
    _check('Akzenttext hält Abstand zu Warnung, Rot und Info', () {
      _cvd(c.accentText, c.warning, 'accentText–warning');
      _cvd(c.accentText, c.destructive, 'accentText–destructive');
      _cvd(c.accentText, c.info, 'accentText–info');
    });
  }
}

/// R5 C.6 Regeln 4 und 10: Makros als Grafik und ihre Kontextpaare.
void _macroRules(PaletteCase palette) {
  final c = palette.colors;
  final macros = [
    ('protein', c.protein),
    ('carbohydrate', c.carbohydrate),
    ('fat', c.fat),
  ];
  _check('Makros als Grafik auf Seite, Panel, Feld und Spur', () {
    final under = {..._surfaces(c), 'track': c.track};
    for (final (name, color) in macros) {
      for (final MapEntry(key: surface, value: value) in under.entries) {
        _atLeast(contrast(color, value), 3, '$name/$surface');
      }
    }
  });

  _check('Makros untereinander und gegen ihren Kontext (ΔE ≥ 0,045)', () {
    for (var i = 0; i < macros.length; i++) {
      for (var j = i + 1; j < macros.length; j++) {
        _cvd(macros[i].$2, macros[j].$2, '${macros[i].$1}–${macros[j].$1}');
      }
    }
    final context = [
      ('signal', c.signal),
      ('warning', c.warning),
      ('destructive', c.destructive),
      ('info', c.info),
      ('success', c.primaryText),
      // Rückfall auf Signal bzw. Text ist oben schon geprüft.
      if (c.gradientStart != c.signal) ('gradientStart', c.gradientStart),
      if (c.accentText != c.signal && c.accentText != c.primaryText)
        ('accentText', c.accentText),
    ];
    for (final (name, color) in macros) {
      for (final (other, value) in context) {
        _cvd(color, value, '$name–$other');
      }
    }
  });
}

/// R5 C.6 Regeln 5, 6, 8 und 9: Glow, erledigte Tönung und Verlauf.
void _depthRules(PaletteCase palette) {
  final c = palette.colors;
  final style = palette.style;
  final body = _body(palette);

  if (style.gradient) {
    _check('Verlauf: beide Stopps gegen Spur und Panel', () {
      for (final (stop, color) in [
        ('gradientStart', c.gradientStart),
        ('signal', c.signal),
      ]) {
        _atLeast(contrast(color, c.track), 3, '$stop/track');
        _atLeast(contrast(color, c.surface), 3, '$stop/surface');
      }
      _cvd(c.gradientStart, c.warning, 'gradientStart–warning');
      _cvd(c.gradientStart, c.info, 'gradientStart–info');
    });
  }

  if (style.glow) {
    _check('Glow-Hellpunkt bleibt lesbar', () {
      for (final (name, glow) in _glowPoints(palette)) {
        _atLeast(contrast(c.primaryText, glow), 7, 'primary@$name');
        _atLeast(contrast(c.secondaryText, glow), body, 'secondary@$name');
        _atLeast(contrast(c.placeholderText, glow), 4.5, 'placeholder@$name');
        _atLeast(contrast(c.control, glow), 3, 'control@$name');
        _atLeast(contrast(c.accentText, glow), body, 'accentText@$name');
        _atLeast(contrast(c.signal, glow), 3, 'Signaltaste@$name');
      }
    });
  }

  if (style.doneTint) {
    _check('Erledigte Tönung hebt sich ab und bleibt lesbar', () {
      final t = c.doneTint;
      _atLeast(contrast(t, c.surface), 1.2, 'Tönung/surface');
      _atLeast(contrast(c.primaryText, t), 7, 'primaryText');
      _atLeast(contrast(c.secondaryText, t), body, 'secondaryText');
      _atLeast(
        contrast(c.placeholderText, t),
        _placeholder(palette),
        'placeholder',
      );
      _atLeast(contrast(c.control, t), 3, 'control');
      _atLeast(contrast(c.signal, t), 3, 'Haken-Quadrat');
    });
  } else {
    _check('Ohne Tönung ist die erledigte Zeile das Panel', () {
      expect(c.doneTint, c.surface);
    });
  }

  _check('Warn- und Fehlertext auf Tönung, Auswahl und Glow (Regel 8)', () {
    for (final (name, under) in _tinted(palette)) {
      _atLeast(contrast(c.warning, under), 4.5, 'warning@$name');
      // Fehlertext steht nur in der erledigten Satzzeile des Trainingsscreens
      // (Seitenpalette dunkel bzw. dunkel HC).
      if (palette.name == 'dark' || palette.name == 'darkHC') {
        _atLeast(contrast(c.destructive, under), 4.5, 'destructive@$name');
      }
    }
  });
}

/// R5 C.6 Regel 7: Auswahlfläche mit Rahmen.
void _selectionRules(PaletteCase palette) {
  final c = palette.colors;
  final body = _body(palette);
  _check('Auswahl: Inhalt lesbar, Rahmen ≥ 3:1', () {
    final fill = c.selectionFill;
    _atLeast(contrast(c.primaryText, fill), 7, 'primaryText');
    _atLeast(contrast(c.secondaryText, fill), body, 'secondaryText');
    _atLeast(contrast(c.accentText, fill), body, 'accentText');
    for (final (name, under) in [
      ('background', c.background),
      ('surface', c.surface),
      ('elevatedSurface', c.elevatedSurface),
      ('segmentTrack', c.segmentTrack),
      ('selectionFill', fill),
    ]) {
      _atLeast(contrast(c.selectionFrame, under), 3, 'Rahmen/$name');
    }
    if (!palette.style.selectionTint) {
      expect(fill, c.elevatedSurface, reason: 'ohne Tönung das Feld');
    }
  });
}

/// Glow-Hellpunkte: über dem Panel, im Fenster auch über der Fensterseite.
List<(String, Color)> _glowPoints(PaletteCase palette) {
  final c = palette.colors;
  final opacity = palette.style.glowOpacity;
  return [
    ('surface', blend8(c.signal, c.surface, opacity)),
    if (palette.isWindow)
      ('background', blend8(c.signal, c.background, opacity)),
  ];
}

/// Flächen, auf denen Text auf einer Tönung oder einem Glow steht.
List<(String, Color)> _tinted(PaletteCase palette) {
  final c = palette.colors;
  final style = palette.style;
  return [
    if (style.doneTint) ('doneTint', c.doneTint),
    if (style.selectionTint) ('selectionFill', c.selectionFill),
    if (style.glow) ..._glowPoints(palette),
  ];
}

void _windowOver(PaletteCase window, PaletteCase page) {
  final w = window.colors;
  final under = page.colors.background;
  final hc = window.highContrast;
  final surface = blend8(w.background, under, .96);
  _atLeast(contrast(w.primaryText, surface), 7, 'primaryText');
  _atLeast(contrast(w.secondaryText, surface), hc ? 7 : 4.5, 'secondaryText');
  _atLeast(contrast(w.accentText, surface), hc ? 7 : 4.5, 'accentText');
  _atLeast(contrast(w.signal, surface), 3, 'signal');
  _atLeast(contrast(w.needle, w.track), 3, 'needle/track');
  _atLeast(contrast(w.signal, w.track), 3, 'signal/track');
  if (page.darkish) {
    _atLeast(contrast(w.edge, under), hc ? 3 : 1.3, 'Fensterkante');
  } else {
    _atLeast(contrast(surface, under), 3, 'gegen helle Seite');
  }
}
