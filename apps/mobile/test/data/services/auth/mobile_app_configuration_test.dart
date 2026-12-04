import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';

void main() {
  test('derives the privacy policy from the canonical API origin', () {
    expect(
      MobileAppConfiguration(api: Uri.parse('https://API.Gainer.Example/'))
          .privacyPolicyUri,
      Uri.parse('https://api.gainer.example/datenschutz'),
    );
  });

  test('keeps an explicit port of the API origin', () {
    expect(
      MobileAppConfiguration(api: Uri.parse('https://api.gainer.example:8443'))
          .privacyPolicyUri,
      Uri.parse('https://api.gainer.example:8443/datenschutz'),
    );
  });
}
