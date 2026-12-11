import 'dart:io';

import 'package:test/test.dart';

import '../unused.dart';

void main() {
  late Directory mobile;

  setUp(() => mobile = Directory.systemTemp.createTempSync('unused_test'));
  tearDown(() => mobile.deleteSync(recursive: true));

  void write(String path, String source) => File('${mobile.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(source);

  test('sorts declarations into used, test-only and unused', () async {
    write('lib/main.dart', '''
import 'a.dart';
void main() {
  print(usedFunction() + usedGetter + 1.doubled + Kind.one.index);
  UsedClass.create();
}
''');
    write('lib/a.dart', '''
int usedFunction() => 1;
int get usedGetter => 2;
extension Doubling on int { int get doubled => this * 2; }
enum Kind { one }
class UsedClass { UsedClass.create(); }
int recursiveOnly(int n) => n == 0 ? 0 : recursiveOnly(n - 1);
const testedConstant = 3;
int _private() => 0;
@pragma('vm:entry-point')
void nativeCallback() {}
''');
    write('test/a_test.dart', '''
import '../lib/a.dart';
void main() => print(testedConstant);
''');

    final report = await findUnused(mobile.absolute.path);

    expect(report.unused, ['lib/a.dart:6 recursiveOnly']);
    expect(report.testOnly, ['lib/a.dart:7 testedConstant']);
  });

  test('a missing lib/main.dart is an error', () {
    write('lib/a.dart', '');
    expect(findUnused(mobile.absolute.path), throwsFormatException);
  });
}
