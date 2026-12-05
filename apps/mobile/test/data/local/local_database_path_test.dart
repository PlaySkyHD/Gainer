import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';

void main() {
  test('opening and deleting use the same per-account file', () {
    expect(
      LocalDatabase.accountDatabasePathIn(
        '/support',
        'AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA',
      ),
      '/support/accounts/account-aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.sqlite',
    );
  });
}
