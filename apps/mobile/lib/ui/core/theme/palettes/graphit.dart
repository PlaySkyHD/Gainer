/// Graphit: alle acht Paletten der Familie Graphit mit dem Signal der
/// Standardwelt (Limette, R5 C.3). Dunkel (Seite und Sheet) trägt Graphit
/// Limette als Akzenttext und tönt erledigte Satzzeilen zu 9 % (Council R4
/// N1, `GainerWorldStyle.accentDark`); mit „Kontrast erhöhen“ nur den
/// Akzenttext. Iris nutzt dieselben Neutralen; `GainerColors.withSignal`
/// tauscht das Signal und macht die Palette flach.
///
/// Quelle aller Werte ist das Prüfskript `r5_palettes.py`;
/// `color_worlds_expected_test.dart` gleicht jede Rolle 1:1 ab. Wer einen
/// Wert ändert, ändert ihn zuerst im Skript und lässt es grün laufen.
library;

import 'package:flutter/cupertino.dart';

import '../gainer_colors.dart';
import '../gainer_world_style.dart';

/// Paletten der Familie Graphit mit dem Signal der Standardwelt.
abstract final class GraphitPalettes {
  /// Signal der Standardwelt (Limette): dunkel, Sheet und Fenster.
  static const signalDark = Color(0xFFCCF82F);

  /// Signal mit „Kontrast erhöhen“ im Dunkeln (auch Sheet und Fenster).
  static const signalDarkHighContrast = Color(0xFFE6FF7A);

  /// Hell mit Tintenkontur (`signalEdge`).
  static const signalLight = Color(0xFFBAFF3F);
  static const signalLightHighContrast = Color(0xFFBAFF3F);

  /// Stahlblau „zu niedrig“ (`GainerColors.info`), fest in allen Welten;
  /// Sheets und Fenster nehmen den Dunkelwert ihrer Stufe. Makros sind
  /// Domänenfarben, ebenfalls fest; Mitternacht nutzt dieselben Konstanten.
  static const infoDark = Color(0xFFA6BED6);
  static const infoDarkHighContrast = Color(0xFFC4EAFC);
  static const infoLight = Color(0xFF2D4A66);
  static const infoLightHighContrast = Color(0xFF1F3550);
  static const proteinDark = Color(0xFF6EA0FF);
  static const carbohydrateDark = Color(0xFFFFC247);
  static const fatDark = Color(0xFFE879D9);
  static const macrosDark = GainerMacroColors(
    protein: proteinDark,
    carbohydrate: carbohydrateDark,
    fat: fatDark,
  );
  static const proteinDarkHighContrast = Color(0xFF8DB5FF);
  static const carbohydrateDarkHighContrast = Color(0xFFFFCF6B);
  static const fatDarkHighContrast = Color(0xFFF294E2);
  static const macrosDarkHighContrast = GainerMacroColors(
    protein: proteinDarkHighContrast,
    carbohydrate: carbohydrateDarkHighContrast,
    fat: fatDarkHighContrast,
  );
  static const proteinLight = Color(0xFF2F6BDB);
  static const carbohydrateLight = Color(0xFFA86A00);
  static const fatLight = Color(0xFFC8336B);
  static const macrosLight = GainerMacroColors(
    protein: proteinLight,
    carbohydrate: carbohydrateLight,
    fat: fatLight,
  );
  static const proteinLightHighContrast = Color(0xFF1F55B8);
  static const carbohydrateLightHighContrast = Color(0xFF806000);
  static const fatLightHighContrast = Color(0xFFA3214F);
  static const macrosLightHighContrast = GainerMacroColors(
    protein: proteinLightHighContrast,
    carbohydrate: carbohydrateLightHighContrast,
    fat: fatLightHighContrast,
  );

  static const dark = GainerColors(
    background: Color(0xFF0E0C09),
    surface: Color(0xFF14110E),
    elevatedSurface: Color(0xFF24211D),
    separator: Color(0xFF2C2925),
    edge: Color(0xFF34302B),
    fieldBorder: Color(0x00000000),
    highlight: Color(0xFF27241F),
    track: Color(0xFF2C2925),
    segmentTrack: Color(0xFF24211D),
    segmentThumb: Color(0xFF3E3A34),
    primaryText: Color(0xFFF2F0EA),
    secondaryText: Color(0xFFADA99F),
    placeholderText: Color(0xFF8F8B81),
    disabledText: Color(0xFF5E5A52),
    control: Color(0xFF8A867C),
    accent: Color(0xFFF2F0EA),
    onAccent: Color(0xFF0E0C09),
    accentFill: signalDark,
    onAccentFill: Color(0xFF14130F),
    signalEdge: signalDark,
    macro: Color(0xFFADA99F),
    pressShade: Color(0xFF000000),
    warning: Color(0xFFFF7A3D),
    warningFill: Color(0xFFFF7A3D),
    onWarningFill: Color(0xFF1A0B00),
    destructive: Color(0xFFFF576D),
    destructiveFill: Color(0xFFC8313A),
    onDestructiveFill: Color(0xFFFFFFFF),
    info: infoDark,
    macros: macrosDark,
    depth: GainerDepthColors(
      accentText: signalDark,
      kicker: signalDark,
      doneTint: Color(0xFF252611),
      selectionFill: Color(0xFF24211D),
      selectionFrame: signalDark,
      gradientStart: signalDark,
    ),
    style: GainerWorldStyle.accentDark,
  );

  /// Dunkle Sheets liegen eine Stufe heller als die Seite.
  static const darkSheet = GainerColors(
    background: Color(0xFF191713),
    surface: Color(0xFF1F1C19),
    elevatedSurface: Color(0xFF2E2B27),
    separator: Color(0xFF36322D),
    edge: Color(0xFF3E3A34),
    fieldBorder: Color(0x00000000),
    highlight: Color(0xFF2F2B26),
    track: Color(0xFF36322D),
    segmentTrack: Color(0xFF2E2B27),
    segmentThumb: Color(0xFF48443D),
    primaryText: Color(0xFFF2F0EA),
    secondaryText: Color(0xFFB2AEA4),
    placeholderText: Color(0xFF9A968C),
    disabledText: Color(0xFF67635B),
    control: Color(0xFF939086),
    accent: Color(0xFFF2F0EA),
    onAccent: Color(0xFF191713),
    accentFill: signalDark,
    onAccentFill: Color(0xFF14130F),
    signalEdge: signalDark,
    macro: Color(0xFFB2AEA4),
    pressShade: Color(0xFF000000),
    warning: Color(0xFFFF7A3D),
    warningFill: Color(0xFFFF7A3D),
    onWarningFill: Color(0xFF1A0B00),
    destructive: Color(0xFFFF576D),
    destructiveFill: Color(0xFFC8313A),
    onDestructiveFill: Color(0xFFFFFFFF),
    info: infoDark,
    macros: macrosDark,
    depth: GainerDepthColors(
      accentText: signalDark,
      kicker: signalDark,
      doneTint: Color(0xFF2F301B),
      selectionFill: Color(0xFF2E2B27),
      selectionFrame: signalDark,
      gradientStart: signalDark,
    ),
    style: GainerWorldStyle.accentDark,
  );

  /// Hell: Papier, auch für Sheets. Signalflächen tragen eine Tintenkontur.
  static const light = GainerColors(
    background: Color(0xFFF2EEE6),
    surface: Color(0xFFF7F3EB),
    elevatedSurface: Color(0xFFE7E3DA),
    separator: Color(0xFFDAD6CD),
    edge: Color(0xFFCFCBC1),
    fieldBorder: Color(0x00000000),
    highlight: Color(0xFFE3DED6),
    track: Color(0xFFE3DFD7),
    segmentTrack: Color(0xFFE7E3DA),
    segmentThumb: Color(0xFFFFFFFF),
    primaryText: Color(0xFF16150F),
    secondaryText: Color(0xFF57544B),
    placeholderText: Color(0xFF66625A),
    disabledText: Color(0xFFA9A59B),
    control: Color(0xFF7A766C),
    accent: Color(0xFF16150F),
    onAccent: Color(0xFFF7F3EB),
    accentFill: signalLight,
    onAccentFill: Color(0xFF16150F),
    signalEdge: Color(0xFF16150F),
    macro: Color(0xFF57544B),
    pressShade: Color(0xFF16150F),
    warning: Color(0xFFA33A08),
    warningFill: Color(0xFFA33A08),
    onWarningFill: Color(0xFFFFFFFF),
    destructive: Color(0xFF912634),
    destructiveFill: Color(0xFF912634),
    onDestructiveFill: Color(0xFFFFFFFF),
    info: infoLight,
    macros: macrosLight,
    depth: GainerDepthColors(
      accentText: Color(0xFF16150F),
      kicker: Color(0xFF57544B),
      doneTint: Color(0xFFF7F3EB),
      selectionFill: Color(0xFFE7E3DA),
      selectionFrame: Color(0xFF16150F),
      gradientStart: signalLight,
    ),
    style: GainerWorldStyle.flat,
  );

  /// „Kontrast erhöhen“ hell: Kanten, Trenner und Feldkonturen 3:1.
  static const lightHighContrast = GainerColors(
    background: Color(0xFFF2EEE6),
    surface: Color(0xFFF7F3EB),
    elevatedSurface: Color(0xFFE7E3DA),
    separator: Color(0xFF77736A),
    edge: Color(0xFF77736A),
    fieldBorder: Color(0xFF77736A),
    highlight: Color(0xFFDEDAD2),
    track: Color(0xFFD8D4CB),
    segmentTrack: Color(0xFF8F8B81),
    segmentThumb: Color(0xFFFFFFFF),
    primaryText: Color(0xFF0B0A07),
    secondaryText: Color(0xFF3B3832),
    placeholderText: Color(0xFF48443D),
    disabledText: Color(0xFF8C887E),
    control: Color(0xFF57544B),
    accent: Color(0xFF0B0A07),
    onAccent: Color(0xFFF7F3EB),
    accentFill: signalLightHighContrast,
    onAccentFill: Color(0xFF0B0A07),
    signalEdge: Color(0xFF0B0A07),
    macro: Color(0xFF3B3832),
    pressShade: Color(0xFF0B0A07),
    warning: Color(0xFF8A2E00),
    warningFill: Color(0xFF8A2E00),
    onWarningFill: Color(0xFFFFFFFF),
    destructive: Color(0xFF781A32),
    destructiveFill: Color(0xFF781A32),
    onDestructiveFill: Color(0xFFFFFFFF),
    info: infoLightHighContrast,
    macros: macrosLightHighContrast,
    depth: GainerDepthColors(
      accentText: Color(0xFF0B0A07),
      kicker: Color(0xFF3B3832),
      doneTint: Color(0xFFF7F3EB),
      selectionFill: Color(0xFFE7E3DA),
      selectionFrame: Color(0xFF0B0A07),
      gradientStart: signalLightHighContrast,
    ),
    style: GainerWorldStyle.flat,
  );

  /// „Kontrast erhöhen“ dunkel: Signalflächen mit weißer Kontur.
  static const darkHighContrast = GainerColors(
    background: Color(0xFF0E0C09),
    surface: Color(0xFF14110E),
    elevatedSurface: Color(0xFF24211D),
    separator: Color(0xFF7E7A70),
    edge: Color(0xFF7E7A70),
    fieldBorder: Color(0xFF7E7A70),
    highlight: Color(0xFF2C2925),
    track: Color(0xFF34302B),
    segmentTrack: Color(0xFF14110E),
    segmentThumb: Color(0xFF6E6A62),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFD2CEC5),
    placeholderText: Color(0xFFB8B4AA),
    disabledText: Color(0xFF6E6A62),
    control: Color(0xFFA29E94),
    accent: Color(0xFFFFFFFF),
    onAccent: Color(0xFF0E0C09),
    accentFill: signalDarkHighContrast,
    onAccentFill: Color(0xFF0B0A07),
    signalEdge: Color(0xFFFFFFFF),
    macro: Color(0xFFD2CEC5),
    pressShade: Color(0xFF000000),
    warning: Color(0xFFFF9466),
    warningFill: Color(0xFFFF9466),
    onWarningFill: Color(0xFF1A0B00),
    destructive: Color(0xFFFF758A),
    destructiveFill: Color(0xFFB3261E),
    onDestructiveFill: Color(0xFFFFFFFF),
    info: infoDarkHighContrast,
    macros: macrosDarkHighContrast,
    depth: GainerDepthColors(
      accentText: signalDarkHighContrast,
      kicker: signalDarkHighContrast,
      doneTint: Color(0xFF14110E),
      selectionFill: Color(0xFF24211D),
      selectionFrame: signalDarkHighContrast,
      gradientStart: signalDarkHighContrast,
    ),
    style: GainerWorldStyle.accentDarkHighContrast,
  );

  static const darkSheetHighContrast = GainerColors(
    background: Color(0xFF191713),
    surface: Color(0xFF1F1C19),
    elevatedSurface: Color(0xFF2E2B27),
    separator: Color(0xFF858177),
    edge: Color(0xFF858177),
    fieldBorder: Color(0xFF858177),
    highlight: Color(0xFF36322D),
    track: Color(0xFF3E3A34),
    segmentTrack: Color(0xFF1F1C19),
    segmentThumb: Color(0xFF75716A),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFD6D2C9),
    placeholderText: Color(0xFFBEBAB0),
    disabledText: Color(0xFF75716A),
    control: Color(0xFFA8A49A),
    accent: Color(0xFFFFFFFF),
    onAccent: Color(0xFF191713),
    accentFill: signalDarkHighContrast,
    onAccentFill: Color(0xFF0B0A07),
    signalEdge: Color(0xFFFFFFFF),
    macro: Color(0xFFD6D2C9),
    pressShade: Color(0xFF000000),
    warning: Color(0xFFFF9466),
    warningFill: Color(0xFFFF9466),
    onWarningFill: Color(0xFF1A0B00),
    destructive: Color(0xFFFF758A),
    destructiveFill: Color(0xFFB3261E),
    onDestructiveFill: Color(0xFFFFFFFF),
    info: infoDarkHighContrast,
    macros: macrosDarkHighContrast,
    depth: GainerDepthColors(
      accentText: signalDarkHighContrast,
      kicker: signalDarkHighContrast,
      doneTint: Color(0xFF1F1C19),
      selectionFill: Color(0xFF2E2B27),
      selectionFrame: signalDarkHighContrast,
      gradientStart: signalDarkHighContrast,
    ),
    style: GainerWorldStyle.accentDarkHighContrast,
  );

  /// Anzeigefenster (Pausenleiste, Pausentimer, minimiertes Training,
  /// Bestätigung): in Hell und Dunkel dieselbe dunkle Palette.
  static const window = GainerColors(
    background: Color(0xFF1C1A16),
    surface: Color(0xFF221F1B),
    elevatedSurface: Color(0xFF2F2C27),
    separator: Color(0xFF3B3731),
    edge: Color(0xFF423E37),
    fieldBorder: Color(0x00000000),
    highlight: Color(0xFF322E28),
    track: Color(0xFF3B3731),
    segmentTrack: Color(0xFF2F2C27),
    segmentThumb: Color(0xFF4A463F),
    primaryText: Color(0xFFF2F0EA),
    secondaryText: Color(0xFFB0ACA2),
    placeholderText: Color(0xFF9B978D),
    disabledText: Color(0xFF625E56),
    control: Color(0xFF928E84),
    accent: Color(0xFFF2F0EA),
    onAccent: Color(0xFF1C1A16),
    accentFill: signalDark,
    onAccentFill: Color(0xFF14130F),
    signalEdge: signalDark,
    macro: Color(0xFFB0ACA2),
    pressShade: Color(0xFF000000),
    warning: Color(0xFFFF7A3D),
    warningFill: Color(0xFFFF7A3D),
    onWarningFill: Color(0xFF1A0B00),
    destructive: Color(0xFFFF576D),
    destructiveFill: Color(0xFFC8313A),
    onDestructiveFill: Color(0xFFFFFFFF),
    info: infoDark,
    macros: macrosDark,
    depth: GainerDepthColors(
      accentText: Color(0xFFF2F0EA),
      kicker: Color(0xFFB0ACA2),
      doneTint: Color(0xFF221F1B),
      selectionFill: Color(0xFF2F2C27),
      selectionFrame: Color(0xFFF2F0EA),
      gradientStart: signalDark,
    ),
    style: GainerWorldStyle.flat,
  );

  static const windowHighContrast = GainerColors(
    background: Color(0xFF1C1A16),
    surface: Color(0xFF221F1B),
    elevatedSurface: Color(0xFF2F2C27),
    separator: Color(0xFF858177),
    edge: Color(0xFF858177),
    fieldBorder: Color(0xFF858177),
    highlight: Color(0xFF3B3731),
    track: Color(0xFF423E37),
    segmentTrack: Color(0xFF221F1B),
    segmentThumb: Color(0xFF75716A),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFD6D2C9),
    placeholderText: Color(0xFFBEBAB0),
    disabledText: Color(0xFF75716A),
    control: Color(0xFFA8A49A),
    accent: Color(0xFFFFFFFF),
    onAccent: Color(0xFF1C1A16),
    accentFill: signalDarkHighContrast,
    onAccentFill: Color(0xFF0B0A07),
    signalEdge: Color(0xFFFFFFFF),
    macro: Color(0xFFD6D2C9),
    pressShade: Color(0xFF000000),
    warning: Color(0xFFFF9466),
    warningFill: Color(0xFFFF9466),
    onWarningFill: Color(0xFF1A0B00),
    destructive: Color(0xFFFF758A),
    destructiveFill: Color(0xFFB3261E),
    onDestructiveFill: Color(0xFFFFFFFF),
    info: infoDarkHighContrast,
    macros: macrosDarkHighContrast,
    depth: GainerDepthColors(
      accentText: Color(0xFFFFFFFF),
      kicker: Color(0xFFD6D2C9),
      doneTint: Color(0xFF221F1B),
      selectionFill: Color(0xFF2F2C27),
      selectionFrame: Color(0xFFFFFFFF),
      gradientStart: signalDarkHighContrast,
    ),
    style: GainerWorldStyle.flat,
  );
}

/// Schatten schwebender Elemente (Tableiste, Anzeigefenster). Panels haben
/// keinen Schatten (Spec 5.1).
abstract final class GainerShadows {
  static const _dark = [
    BoxShadow(color: Color(0x73000000), offset: Offset(0, -10), blurRadius: 40),
  ];
  static const _light = [
    BoxShadow(color: Color(0x2E000000), offset: Offset(0, -10), blurRadius: 40),
  ];

  static const _darkTop = [
    BoxShadow(color: Color(0x73000000), offset: Offset(0, 10), blurRadius: 40),
  ];
  static const _lightTop = [
    BoxShadow(color: Color(0x2E000000), offset: Offset(0, 10), blurRadius: 40),
  ];

  /// Versatz 0/−10, Unschärfe 40, Schwarz zu 45 % (dunkel) bzw. 18 % (hell).
  static List<BoxShadow> floating(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;

  /// Wie [floating], aber für Elemente, die oben schweben (Bestätigung
  /// oben bzw. unter dem Sheet-Kopf): Der Schatten fällt nach unten
  /// (Versatz 0/10), sonst läge er unsichtbar über dem Bildschirmrand.
  static List<BoxShadow> floatingTop(Brightness brightness) =>
      brightness == Brightness.dark ? _darkTop : _lightTop;
}
