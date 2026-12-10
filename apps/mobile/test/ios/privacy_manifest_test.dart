import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Prüft Anzeigename und Privacy Manifeste der iOS-App, die Apple bei der
/// TestFlight-Beta-Prüfung liest.
void main() {
  const appFunctionality = 'NSPrivacyCollectedDataTypePurposeAppFunctionality';

  test('Anzeigename ist Gainer, übrige Kennungen bleiben', () {
    final info = _readPlist('ios/Runner/Info.plist');

    expect(info['CFBundleDisplayName'], 'Gainer');
    expect(info['CFBundleIdentifier'], r'$(PRODUCT_BUNDLE_IDENTIFIER)');
    expect(info['CFBundleName'], 'gainer_mobile');
    expect(info['CFBundleShortVersionString'], r'$(FLUTTER_BUILD_NAME)');
    expect(info['CFBundleVersion'], r'$(FLUTTER_BUILD_NUMBER)');
  });

  test('Runner-Manifest deklariert Datenerhebung ohne Tracking', () {
    final manifest = _readPlist('ios/Runner/PrivacyInfo.xcprivacy');

    expect(manifest['NSPrivacyTracking'], isFalse);
    expect(manifest['NSPrivacyTrackingDomains'], isEmpty);

    final collected = (manifest['NSPrivacyCollectedDataTypes'] as List)
        .cast<Map<String, Object>>();
    expect(
      collected.map((entry) => entry['NSPrivacyCollectedDataType']),
      unorderedEquals([
        'NSPrivacyCollectedDataTypeEmailAddress',
        'NSPrivacyCollectedDataTypeUserID',
        'NSPrivacyCollectedDataTypeHealth',
        'NSPrivacyCollectedDataTypeFitness',
        'NSPrivacyCollectedDataTypePreciseLocation',
        'NSPrivacyCollectedDataTypePhotosorVideos',
        'NSPrivacyCollectedDataTypeOtherUserContent',
        'NSPrivacyCollectedDataTypeCustomerSupport',
        'NSPrivacyCollectedDataTypeOtherDataTypes',
      ]),
    );
    for (final entry in collected) {
      expect(
        entry['NSPrivacyCollectedDataTypeLinked'],
        isTrue,
        reason: '$entry',
      );
      expect(
        entry['NSPrivacyCollectedDataTypeTracking'],
        isFalse,
        reason: '$entry',
      );
      expect(entry['NSPrivacyCollectedDataTypePurposes'], [appFunctionality]);
    }

    expect(_accessedApiReasons(manifest), {
      'NSPrivacyAccessedAPICategoryUserDefaults': ['CA92.1', '1C8F.1'],
      'NSPrivacyAccessedAPICategoryFileTimestamp': ['C617.1'],
    });
  });

  test('Info.plist fragt nur Standort beim Verwenden an (#823)', () {
    final info = _readPlist('ios/Runner/Info.plist');

    expect(
      info['NSLocationWhenInUseUsageDescription'],
      'Gainer zeichnet während einer Outdoor-Einheit deine Strecke auf, '
      'für Karte, Distanz, Tempo und Splits.',
    );
    expect(info['UIBackgroundModes'], [
      'bluetooth-central',
      'audio',
      'location',
    ]);
    expect(
      info.containsKey('NSLocationAlwaysAndWhenInUseUsageDescription'),
      isFalse,
    );
    expect(info.containsKey('NSLocationAlwaysUsageDescription'), isFalse);
    expect(info['NSHealthUpdateUsageDescription'], contains('Strecke'));
  });

  test('Widget-Manifest ohne Tracking und ohne Required-Reason-APIs', () {
    final manifest = _readPlist('ios/WidgetExtension/PrivacyInfo.xcprivacy');

    expect(manifest['NSPrivacyTracking'], isFalse);
    expect(manifest['NSPrivacyAccessedAPITypes'], isEmpty);
    expect(manifest.containsKey('NSPrivacyCollectedDataTypes'), isFalse);
  });
}

Map<String, List<Object>> _accessedApiReasons(Map<String, Object> manifest) => {
  for (final entry
      in (manifest['NSPrivacyAccessedAPITypes'] as List)
          .cast<Map<String, Object>>())
    entry['NSPrivacyAccessedAPIType']! as String:
        entry['NSPrivacyAccessedAPITypeReasons']! as List<Object>,
};

/// Liest das Plist-XML-Subset (dict, array, key, string, true, false), das die
/// iOS-Dateien des Projekts nutzen. Andere Elemente lassen den Test scheitern.
Map<String, Object> _readPlist(String path) {
  final source = File(path).readAsStringSync();
  final tokens = RegExp(
    r'<(/?)(dict|array|key|string|true|false|plist)(?:\s[^>]*)?(/?)>([^<]*)',
  ).allMatches(source.substring(source.indexOf('<plist'))).toList();
  var index = 0;

  Object parseValue() {
    final token = tokens[index++];
    final name = token.group(2)!;
    final selfClosing = token.group(3) == '/';
    switch (name) {
      case 'true':
        return true;
      case 'false':
        return false;
      case 'string':
        index++; // </string>
        return token.group(4)!;
      case 'array':
        final values = <Object>[];
        if (selfClosing) return values;
        while (tokens[index].group(1) != '/') {
          values.add(parseValue());
        }
        index++; // </array>
        return values;
      case 'dict':
        final values = <String, Object>{};
        if (selfClosing) return values;
        while (tokens[index].group(1) != '/') {
          final key = tokens[index];
          expect(key.group(2), 'key', reason: '$path: Schlüssel erwartet');
          index += 2; // <key> und </key>
          values[key.group(4)!] = parseValue();
        }
        index++; // </dict>
        return values;
      default:
        fail('$path: unerwartetes Element <$name>');
    }
  }

  expect(tokens[index++].group(2), 'plist');
  final root = parseValue();
  return root as Map<String, Object>;
}
