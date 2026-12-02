import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';

/// `loadGainerFonts` lädt die echten Schriften, damit Überlauftests mit
/// Geist-Mono-Anzeigen richtig messen (Spec 4.5).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadGainerFonts);

  double width(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final result = painter.width;
    painter.dispose();
    return result;
  }

  test('Geist Mono setzt jedes Zeichen 0,6 em breit', () {
    final style = GainerTypography.readoutM.copyWith(fontSize: 20);
    for (final text in ['1', 'W', ',', ':', ' ']) {
      expect(width(text, style), closeTo(12, 0.01), reason: '„$text“');
    }
    expect(width('82,4', style), closeTo(48, 0.01));
  });

  test('Geist ist proportional', () {
    final style = GainerTypography.body.copyWith(fontSize: 20);
    expect(width('i', style), lessThan(width('W', style) / 2));
  });
}
