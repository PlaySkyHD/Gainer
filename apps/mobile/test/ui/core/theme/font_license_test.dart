import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

/// Geist und Geist Mono stehen unter der SIL Open Font License 1.1. Die App
/// bündelt die Dateien unverändert und trägt den Lizenztext ein (Spec 4.1).
/// Die sichtbare Anzeige in „Lizenzen“ testet Paket F.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(LicenseRegistry.reset);

  test('OFL.txt liegt im Bundle', () async {
    final text = await rootBundle.loadString(geistLicenseAsset);
    expect(text, startsWith('Copyright 2026 The Geist Project Authors'));
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
  });

  test('der Lizenzeintrag „Geist“ steht in der LicenseRegistry', () async {
    registerFontLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    final geist = entries.where((e) => e.packages.contains('Geist')).toList();
    expect(geist, hasLength(1));
    expect(geist.single.packages, ['Geist', 'Geist Mono']);
    final text = geist.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('The Geist Project Authors'));
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
  });

  test('beide Familien sind mit vier Gewichten gebündelt', () async {
    final manifest = jsonDecode(
      await rootBundle.loadString('FontManifest.json'),
    ) as List<dynamic>;
    final families = {
      for (final family in manifest.cast<Map<String, dynamic>>())
        family['family'] as String: [
          for (final font
              in (family['fonts'] as List<dynamic>)
                  .cast<Map<String, dynamic>>())
            font['asset'] as String,
        ],
    };
    expect(families['Geist'], [
      'assets/fonts/geist/Geist-Regular.ttf',
      'assets/fonts/geist/Geist-Medium.ttf',
      'assets/fonts/geist/Geist-SemiBold.ttf',
      'assets/fonts/geist/Geist-Bold.ttf',
    ]);
    expect(families['GeistMono'], [
      'assets/fonts/geist/GeistMono-Regular.ttf',
      'assets/fonts/geist/GeistMono-Medium.ttf',
      'assets/fonts/geist/GeistMono-SemiBold.ttf',
      'assets/fonts/geist/GeistMono-Bold.ttf',
    ]);
    for (final asset in [...families['Geist']!, ...families['GeistMono']!]) {
      expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(100000));
    }
  });
}
