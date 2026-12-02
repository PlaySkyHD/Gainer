import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

double _contrast(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + .05) / (darker + .05);
}

void main() {
  test(
    'accent keeps on-accent text readable and is visible on the background',
    () {
      expect(
        _contrast(GainerColors.light.onAccent, GainerColors.light.accent),
        greaterThanOrEqualTo(4.5),
      );
      for (final theme in [GainerTheme.light, GainerTheme.dark]) {
        expect(
          _contrast(theme.primaryColor, theme.scaffoldBackgroundColor),
          greaterThanOrEqualTo(3),
        );
      }
    },
  );

  testWidgets('secondary text is readable on light and dark neutral surfaces', (
    tester,
  ) async {
    for (final theme in [GainerTheme.light, GainerTheme.dark]) {
      late Color secondary;
      late Color card;
      late Color field;
      await tester.pumpWidget(
        CupertinoApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              secondary = GainerTheme.secondaryText(context);
              card = CupertinoColors.secondarySystemGroupedBackground
                  .resolveFrom(context);
              field = CupertinoColors.tertiarySystemGroupedBackground
                  .resolveFrom(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      for (final background in [theme.scaffoldBackgroundColor, card, field]) {
        expect(
          _contrast(secondary, background),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.brightness} secondary text on $background',
        );
      }
    }
  });

  group('Cupertino-Text in Geist (Spec 3.7)', () {
    for (final brightness in Brightness.values) {
      for (final highContrast in [false, true]) {
        test('$brightness, Kontrast erhöhen: $highContrast', () {
          final colors = GainerColors.forBrightness(
            brightness,
            highContrast: highContrast,
          );
          final theme = GainerTheme.forWorld(
            GainerColorWorlds.standard,
            brightness,
            highContrast: highContrast,
          );
          expect(theme.brightness, brightness);
          // Cupertino-Standardknöpfe und Rückwärts-Chevrons in Textfarbe.
          expect(theme.primaryColor, colors.accent);
          expect(theme.primaryColor, colors.primaryText);
          expect(theme.primaryContrastingColor, colors.onAccent);
          expect(theme.scaffoldBackgroundColor, colors.background);
          final text = theme.textTheme;
          for (final (name, style, role) in [
            ('textStyle', text.textStyle, GainerTypography.body),
            (
              'navTitleTextStyle',
              text.navTitleTextStyle,
              GainerTypography.title,
            ),
            (
              'navLargeTitleTextStyle',
              text.navLargeTitleTextStyle,
              GainerTypography.display,
            ),
            (
              'tabLabelTextStyle',
              text.tabLabelTextStyle,
              GainerTypography.tabLabel,
            ),
            ('pickerTextStyle', text.pickerTextStyle, GainerTypography.body),
            (
              'dateTimePickerTextStyle',
              text.dateTimePickerTextStyle,
              GainerTypography.body,
            ),
          ]) {
            expect(style.fontFamily, 'Geist', reason: name);
            expect(style.fontSize, role.fontSize, reason: name);
            expect(style.fontWeight, role.fontWeight, reason: name);
          }
          for (final (name, style) in [
            ('actionTextStyle', text.actionTextStyle),
            ('navActionTextStyle', text.navActionTextStyle),
            ('actionSmallTextStyle', text.actionSmallTextStyle),
          ]) {
            expect(style.fontFamily, 'Geist', reason: name);
            expect(style.fontWeight, FontWeight.w600, reason: name);
            expect(style.color, colors.accent, reason: name);
          }
          expect(text.textStyle.color, colors.primaryText);
          expect(text.navTitleTextStyle.color, colors.primaryText);
          expect(text.tabLabelTextStyle.color, colors.secondaryText);
        });
      }
    }

    test('forBrightness bleibt Fassade auf die Standardwelt', () {
      for (final brightness in Brightness.values) {
        final facade = GainerTheme.forBrightness(brightness);
        final world = GainerTheme.forWorld(
          GainerColorWorlds.standard,
          brightness,
        );
        expect(facade.primaryColor, world.primaryColor);
        expect(facade.scaffoldBackgroundColor, world.scaffoldBackgroundColor);
        expect(
          facade.textTheme.textStyle.fontFamily,
          world.textTheme.textStyle.fontFamily,
        );
      }
    });
  });
}
