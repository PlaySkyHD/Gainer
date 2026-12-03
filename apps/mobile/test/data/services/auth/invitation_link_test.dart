import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/auth/invitation_link.dart';

final _api = Uri.parse('https://gainer.example.test');

void main() {
  group('trusted invitation links', () {
    test('accept https on the API host and the bare path', () {
      for (final link in [
        'https://gainer.example.test/accept-invitation#token=abc',
        'https://GAINER.example.test:443/accept-invitation#token=abc',
        '/accept-invitation#token=abc',
      ]) {
        expect(
          isTrustedInvitationLink(Uri.parse(link), apiOrigin: _api),
          isTrue,
          reason: link,
        );
      }
    });

    test('reject other hosts, schemes, ports and paths', () {
      for (final link in [
        'https://attacker.example/accept-invitation#token=abc',
        'http://gainer.example.test/accept-invitation#token=abc',
        'https://gainer.example.test:8443/accept-invitation#token=abc',
        'gainer://accept-invitation#token=abc',
        'gainer:///accept-invitation#token=abc',
        'https://gainer.example.test/accept-invitation/x#token=abc',
        'https://gainer.example.test/#token=abc',
      ]) {
        expect(
          isTrustedInvitationLink(Uri.parse(link), apiOrigin: _api),
          isFalse,
          reason: link,
        );
      }
    });
  });

  group('token', () {
    test('comes from the fragment, as the server issues it', () {
      expect(
        invitationTokenOf(Uri.parse('/accept-invitation#token=abc%2B123')),
        'abc+123',
      );
    });

    test('still comes from the older query form', () {
      expect(
        invitationTokenOf(
          Uri.parse('https://gainer.example.test/accept-invitation?token=old'),
        ),
        'old',
      );
    });

    test('is empty without a token', () {
      expect(invitationTokenOf(Uri.parse('/accept-invitation')), isEmpty);
      expect(invitationTokenOf(Uri.parse('/accept-invitation#other=1')), '');
    });
  });

  group('pasted input', () {
    test('accepts links in both forms, the path and a bare code', () {
      expect(
        extractInvitationToken(
          ' https://app.example.test/accept-invitation#token=abc%2B123 ',
        ),
        'abc+123',
      );
      expect(
        extractInvitationToken(
          'https://app.example.test/accept-invitation?token=abc%2B123',
        ),
        'abc+123',
      );
      expect(extractInvitationToken('/accept-invitation#token=path'), 'path');
      expect(extractInvitationToken('  raw-code  '), 'raw-code');
    });

    test('a link without a token yields an empty token', () {
      expect(
        extractInvitationToken('https://app.example.test/accept-invitation'),
        isEmpty,
      );
    });
  });
}
