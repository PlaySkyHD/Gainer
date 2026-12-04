import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'changed_only_golden_comparator.dart';

/// Flutter setzt vor jeder Testdatei einen [LocalFileComparator]; ersetzt ihn,
/// damit `--update-goldens` nur neue oder geänderte PNGs schreibt.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final current = goldenFileComparator;
  if (current is LocalFileComparator) {
    goldenFileComparator = ChangedOnlyGoldenComparator(
      current.basedir.resolve('flutter_test_config.dart'),
    );
  }
  await testMain();
}
