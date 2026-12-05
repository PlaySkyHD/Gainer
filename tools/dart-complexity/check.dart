// Checks Sonar S3776 (cognitive complexity) for Dart sources passed as JSON on stdin.
//
// Input:  {"files": [{"path": "<repo-relative path>", "source": "<file content>"}]}
// Output: {"checkedFiles": n, "checkedDeclarations": n,
//          "violations": [{"path", "name", "line", "score"}],
//          "errors": [{"path", "message"}]}
// Exit 0 with valid output, 2 when the input itself is unusable.
// scripts/check_dart_cognitive_complexity.py selects the files and reports the result.
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:cognitive_complexity/cognitive_complexity.dart';

/// Highest score Sonar S3776 accepts for one declaration.
const maxScore = 15;

final _suppression = RegExp(r'^//(?!/)\s*cognitive_complexity:ignore');

class FileResult {
  FileResult(this.declarations, this.violations, this.errors);

  final int declarations;
  final List<Map<String, Object>> violations;
  final List<Map<String, Object>> errors;
}

/// Parses [source] strictly and returns the declarations above [maxScore].
///
/// A syntax error or a suppression comment of the complexity package is an
/// error: the package itself parses leniently and would report nothing.
FileResult checkSource(String path, String source) {
  try {
    final unit = parseString(
      content: source,
      path: path,
      featureSet: FeatureSet.latestLanguageVersion(),
    ).unit;
    if (_hasSuppression(unit.beginToken)) {
      return FileResult(0, const [], [
        {
          'path': path,
          'message':
              'cognitive_complexity:ignore comments are not allowed; '
              'split the declaration instead',
        },
      ]);
    }
  } on ArgumentError catch (error) {
    return FileResult(0, const [], [
      {'path': path, 'message': 'syntax error: ${error.message}'},
    ]);
  }
  final metrics = ComplexityAnalyzer().analyzeCode(source, filePath: path);
  final violations = [
    for (final metric in metrics)
      if (metric.score > maxScore)
        {
          'path': path,
          'name': metric.name,
          'line': metric.startLine,
          'score': metric.score,
        },
  ];
  return FileResult(metrics.length, violations, const []);
}

bool _hasSuppression(Token first) {
  Token? token = first;
  while (token != null) {
    Token? comment = token.precedingComments;
    while (comment != null) {
      if (_suppression.hasMatch(comment.lexeme)) return true;
      comment = comment.next;
    }
    if (token.isEof) return false;
    token = token.next;
  }
  return false;
}

/// Checks every file of the decoded stdin [input].
Map<String, Object> checkInput(Object? input) {
  if (input is! Map || input['files'] is! List) {
    throw const FormatException('expected {"files": [...]}');
  }
  var declarations = 0;
  final violations = <Map<String, Object>>[];
  final errors = <Map<String, Object>>[];
  final files = input['files'] as List;
  for (final file in files) {
    if (file is! Map || file['path'] is! String || file['source'] is! String) {
      throw const FormatException('each file needs a path and a source string');
    }
    final result = checkSource(
      file['path'] as String,
      file['source'] as String,
    );
    declarations += result.declarations;
    violations.addAll(result.violations);
    errors.addAll(result.errors);
  }
  return {
    'checkedFiles': files.length,
    'checkedDeclarations': declarations,
    'violations': violations,
    'errors': errors,
  };
}

Future<void> main() async {
  try {
    final input = jsonDecode(await utf8.decoder.bind(stdin).join());
    stdout.writeln(jsonEncode(checkInput(input)));
  } on FormatException catch (error) {
    stderr.writeln('invalid input: ${error.message}');
    exitCode = 2;
  }
}
