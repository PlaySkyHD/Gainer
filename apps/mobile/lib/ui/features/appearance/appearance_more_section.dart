import 'package:flutter/cupertino.dart';

import '../../../data/services/appearance/appearance_controller.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'appearance_scope.dart';
import 'appearance_screen.dart';
import 'appearance_texts.dart';

/// Gruppe „App“ in Mehr (Spec 8.3, 9.6): Zeile „Darstellung“ mit der
/// aktuellen Wahl als Wert; bei großer Schrift steht der Wert unter dem
/// Titel. Öffnet die Seite „Darstellung“ per `Navigator.push`, denn sie hat
/// keinen Einstieg von außen.
///
/// Ohne `GainerMobileApp` darüber (einzelne Screens in Tests und
/// Screenshots) gilt eine Wahl nur im Speicher dieser Gruppe.
class AppearanceMoreSection extends StatefulWidget {
  const AppearanceMoreSection({super.key});

  @override
  State<AppearanceMoreSection> createState() => _AppearanceMoreSectionState();
}

class _AppearanceMoreSectionState extends State<AppearanceMoreSection> {
  AppearanceController? _fallback;

  @override
  void dispose() {
    _fallback?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller =
        AppearanceScope.maybeOf(context) ??
        (_fallback ??= AppearanceController.inMemory());
    return LayoutBuilder(
      builder: (context, constraints) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final summary = appearanceSummary(controller.value);
          final beside = _fitsBesideTitle(
            context,
            constraints.maxWidth,
            summary,
          );
          return GainerGroupedSection(
            header: 'App',
            children: [
              GainerListRow(
                key: const ValueKey('more-appearance'),
                title: _title,
                leadingIcon: CupertinoIcons.circle_lefthalf_fill,
                value: beside ? summary : null,
                subtitle: beside ? null : summary,
                showChevron: true,
                onTap: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => AppearanceScreen(controller: controller),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

const _title = 'Darstellung';

/// Ob „Darstellung“ und der Wert („Graphit · Automatisch“) nebeneinander
/// in eine Zeile der Breite [width] passen. „Mitternacht · Automatisch“
/// passt auf 393 pt schon bei Textgröße 1,0 nicht und steht dann darunter. Sonst steht der Wert als
/// Untertitel, statt den Titel mitten im Wort umzubrechen: `GainerListRow`
/// stapelt selbst erst ab Textgröße 1,5, auf 320 pt oder ab etwa 1,2 bräche
/// der Titel schon vorher.
///
/// Rechnet mit den Maßen von `GainerListRow`: Rand 16 pt je Seite, Symbol
/// 22 pt mit 12 pt Abstand, Wert und Chevron je 8 pt Abstand, der Wert
/// höchstens 60 % der Zeile.
bool _fitsBesideTitle(BuildContext context, double width, String value) {
  if (!width.isFinite) return true;
  final scaler = MediaQuery.textScalerOf(context);
  double measure(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final result = painter.width;
    painter.dispose();
    return result;
  }

  final row = width - 2 * GainerSpacing.m;
  final icon = GainerDesign.glyph(context, 22) + GainerSpacing.s;
  final chevron = GainerSpacing.xs + GainerDesign.glyph(context, 16);
  final valueWidth =
      GainerSpacing.xs + measure(value, GainerTypography.value) + 1;
  final title = measure(_title, GainerTypography.body) + 1;
  return valueWidth <= row * 0.6 && icon + title + valueWidth + chevron <= row;
}
