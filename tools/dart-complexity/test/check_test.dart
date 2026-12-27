import 'dart:io';

import 'package:test/test.dart';

import '../check.dart';

String flatIfs(int count) {
  final body = List.generate(
    count,
    (i) => '  if (a == $i) print(a);',
  ).join('\n');
  return 'void flat(int a) {\n$body\n}\n';
}

int scoreOf(String source, String name) {
  final result = checkSource('memory.dart', source);
  expect(result.errors, isEmpty);
  final match = result.violations.where((v) => v['name'] == name);
  return match.isEmpty ? -1 : match.single['score'] as int;
}

List<Map<String, Object>> violations(String source) {
  final result = checkSource('memory.dart', source);
  expect(result.errors, isEmpty);
  return result.violations;
}

/// Wraps [body] so that the declaration scores [body] + 14 flat ifs; the
/// result reads 15 + (score of body - 1) and makes small scores visible.
String padded(String body) =>
    'void padded(int a, bool b, bool c, bool d, bool e) {\n'
    '${List.generate(14, (i) => '  if (a == $i) print(a);').join('\n')}\n'
    '$body\n}\n';

void main() {
  group('limit', () {
    test('exactly 15 passes', () {
      final result = checkSource('memory.dart', flatIfs(15));
      expect(result.errors, isEmpty);
      expect(result.declarations, 1);
      expect(result.violations, isEmpty);
    });

    test('16 fails with name, line and score', () {
      expect(violations(flatIfs(16)), [
        {'path': 'memory.dart', 'name': 'flat', 'line': 1, 'score': 16},
      ]);
    });
  });

  group('metric calibration', () {
    // Each body scores n; with 14 flat ifs the declaration scores 14 + n.
    test('nested ifs score 3', () {
      expect(
        scoreOf(padded('  if (b) {\n    if (c) print(a);\n  }'), 'padded'),
        17,
      );
    });

    test('nested conditional expression scores 3', () {
      expect(scoreOf(padded('  print(b ? (c ? 1 : 2) : 3);'), 'padded'), 17);
    });

    test('mixed boolean sequence scores 3', () {
      expect(scoreOf(padded('  print(b && c || d && e);'), 'padded'), 17);
    });

    test('if inside a closure in a member scores 2', () {
      expect(
        scoreOf(
          padded('  [1].forEach((x) {\n    if (b) print(x);\n  });'),
          'padded',
        ),
        16,
      );
    });

    test('control words in strings and comments score 0', () {
      final source = flatIfs(15).replaceFirst(
        '{\n',
        "{\n  // if (a) while (b) for (;;) {}\n  print('if (a) && b || c ? d : e');\n",
      );
      expect(violations(source), isEmpty);
    });
  });

  group('Sonar corrections', () {
    // Each body scores n; with 14 flat ifs the declaration scores 14 + n.
    test('conditional expression in an if condition scores 2', () {
      expect(
        scoreOf(padded('  if (b == (c ? d : e)) print(a);'), 'padded'),
        17,
      );
    });

    test('conditional expression in an else if condition scores 2', () {
      expect(
        scoreOf(
          padded(
            '  if (b) {\n    print(a);\n  } else if (c ? d : e) print(a);',
          ),
          'padded',
        ),
        18,
      );
    });

    test('conditional expression in a collection if condition scores 2', () {
      expect(scoreOf(padded('  print([if (c ? d : e) a]);'), 'padded'), 17);
    });

    test('conditional expression in the condition of another scores 2', () {
      expect(scoreOf(padded('  print((b ? c : d) ? 1 : 2);'), 'padded'), 17);
    });

    test('each enclosing condition adds a level', () {
      expect(
        scoreOf(padded('  if ((b ? c : d) ? d : e) print(a);'), 'padded'),
        20,
      );
    });

    test('conditional expressions outside conditions keep their score', () {
      expect(scoreOf(padded('  if (b) print(c ? 1 : 2);\n'), 'padded'), 17);
      expect(
        scoreOf(padded('  print(b ? 1 : 2);\n  print(c ? 1 : 2);'), 'padded'),
        16,
      );
    });

    test('a when guard scores 0', () {
      expect(
        scoreOf(
          padded('  if (a case final x when x > 1) print(x);\n  if (b) {}'),
          'padded',
        ),
        16,
      );
    });

    test('corrections stay with their declaration', () {
      final source =
          'void other(bool b, bool c) {\n  if (b ? c : b) print(1);\n}\n'
          '${flatIfs(15)}';
      expect(violations(source), isEmpty);
    });

    test('a documented method in a class is corrected', () {
      final source =
          'class A {\n  /// Doc.\n  ${padded('  if (c ? d : e) print(a);')}}\n';
      expect(scoreOf(source, 'A.padded'), 17);
    });

    test('methods of every declaration kind are corrected', () {
      for (final (head, name) in [
        ('class A {', 'A'),
        ('mixin A {', 'A'),
        ('enum A { one;', 'A'),
        ('extension A on int {', 'A'),
        ('extension type A(int i) {', 'A'),
      ]) {
        final low = padded('  if (c ? d : e) print(a);');
        final guard = padded(
          '  if (a case final x when x > 1) print(x);\n  if (b) {}',
        );
        expect(scoreOf('$head\n$low}\n', '$name.padded'), 17, reason: head);
        expect(scoreOf('$head\n$guard}\n', '$name.padded'), 16, reason: head);
      }
    });

    test('constructor initializers are corrected', () {
      final source =
          'class A {\n  A(int a, bool b) : x = (b ? b : !b) ? 1 : 2 {\n'
          '${List.generate(13, (i) => '    if (a == $i) print(a);').join('\n')}\n'
          '  }\n  final int x;\n}\n';
      expect(scoreOf(source, 'A'), 16);
    });

    test('declarations on one line keep their own corrections', () {
      final source =
          'void other(int a) { if (a case final x when x > 1) print(x); } '
          '${flatIfs(16)}';
      expect(scoreOf(source, 'flat'), 16);
    });

    test('annotations are not scored', () {
      final source =
          "@Deprecated((true ? false : true) ? 'a' : 'b')\n${flatIfs(15)}";
      expect(violations(source), isEmpty);
    });

    test('mergeForeignChange at c949e1b3 scores 16', () {
      final source = File(
        'test/fixtures/merge_foreign_change_c949e1b3.dart.txt',
      ).readAsStringSync();
      expect(scoreOf(source, 'mergeForeignChange'), 16);
    });
  });

  group('regression of PR #681', () {
    test('_openAccount at 22f181c0 scores 19', () {
      final source = File('test/fixtures/open_account_22f181c0.dart.txt')
          .readAsStringSync();
      expect(scoreOf(source, 'MobileAuthController._openAccount'), 19);
    });

    test('_openAccount at f453af80 scores 13 and passes', () {
      final source = File('test/fixtures/open_account_f453af80.dart.txt')
          .readAsStringSync();
      final result = checkSource('memory.dart', source);
      expect(result.errors, isEmpty);
      expect(result.declarations, greaterThan(0));
      expect(result.violations, isEmpty);
    });
  });

  group('errors', () {
    test('a syntax error is an error, not a score of 0', () {
      final result = checkSource('broken.dart', 'void broken( { if (');
      expect(result.violations, isEmpty);
      expect(result.errors.single['path'], 'broken.dart');
      expect(result.errors.single['message'], startsWith('syntax error'));
    });

    test('suppression comments are rejected', () {
      for (final directive in [
        '// cognitive_complexity:ignore',
        '// cognitive_complexity:ignore_for_file',
      ]) {
        final result = checkSource(
          'ignored.dart',
          '$directive\n${flatIfs(16)}',
        );
        expect(result.violations, isEmpty, reason: directive);
        expect(
          result.errors.single['message'],
          contains('not allowed'),
          reason: directive,
        );
      }
    });

    test('a directive inside a string is not a suppression', () {
      final source =
          "const text = '// cognitive_complexity:ignore';\n${flatIfs(16)}";
      final result = checkSource('memory.dart', source);
      expect(result.errors, isEmpty);
      expect(result.violations.single['score'], 16);
    });

    test('malformed input is rejected', () {
      expect(() => checkInput({'files': 'x'}), throwsFormatException);
      expect(() => checkInput([]), throwsFormatException);
      expect(
        () => checkInput({
          'files': [
            {'path': 'a.dart'},
          ],
        }),
        throwsFormatException,
      );
    });

    test('input with several files sums declarations', () {
      final output = checkInput({
        'files': [
          {'path': 'a.dart', 'source': flatIfs(16)},
          {'path': 'b.dart', 'source': 'void ok() {}\nvoid broken( {'},
        ],
      });
      expect(output['checkedFiles'], 2);
      expect(output['checkedDeclarations'], 1);
      expect((output['violations'] as List).single['path'], 'a.dart');
      expect((output['errors'] as List).single['path'], 'b.dart');
    });
  });
}
