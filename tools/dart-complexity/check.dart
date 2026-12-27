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
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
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
  final CompilationUnit unit;
  try {
    unit = parseString(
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
  final corrections = _SonarCorrections();
  unit.accept(corrections);
  final metrics = ComplexityAnalyzer().analyzeCode(source, filePath: path);
  if (metrics.length != corrections.points.length) {
    throw StateError('$path: declarations differ from the complexity package');
  }
  final violations = <Map<String, Object>>[];
  for (final (index, metric) in metrics.indexed) {
    final score = metric.score + corrections.points[index];
    if (score > maxScore) {
      violations.add({
        'path': path,
        'name': metric.name,
        'line': metric.startLine,
        'score': score,
      });
    }
  }
  return FileResult(metrics.length, violations, const []);
}

/// Collects the points by which Sonar and the complexity package differ, one
/// entry per declaration. Visits the same declarations in the same order and
/// scores the same parts of them as the package.
class _SonarCorrections extends RecursiveAstVisitor<void> {
  final points = <int>[];

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.parent is! CompilationUnit) return;
    final function = node.functionExpression;
    _record([function.parameters, function.body]);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) =>
      _record([node.parameters, node.body]);

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) =>
      _record([node.parameters, ...node.initializers, node.body]);

  void _record(List<AstNode?> parts) {
    final counter = _CorrectionCounter();
    for (final part in parts) {
      part?.accept(counter);
    }
    points.add(counter.points);
  }
}

/// Derived from all 57 S3776 findings Sonar reported on pull requests of this
/// app up to #1296, which list the points of every token; with these two rules
/// the scores match in all of them:
/// - Sonar nests a `?:` inside the condition of an `if` or of another `?:`
///   one level deeper, the package does not.
/// - Sonar does not count a `when` guard, the package adds 1.
///
/// Not observed there and therefore not corrected: `?:` in the head of a loop
/// or `switch`, and other constructs inside a condition.
class _CorrectionCounter extends RecursiveAstVisitor<void> {
  int points = 0;

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    points += _enclosingConditions(node);
    super.visitConditionalExpression(node);
  }

  @override
  void visitWhenClause(WhenClause node) {
    points -= 1;
    super.visitWhenClause(node);
  }

  static int _enclosingConditions(AstNode node) {
    var levels = 0;
    for (AstNode? child = node; child != null; child = child.parent) {
      final condition = switch (child.parent) {
        IfStatement(:final expression) => expression,
        IfElement(:final expression) => expression,
        ConditionalExpression(:final condition) => condition,
        _ => null,
      };
      if (identical(child, condition)) levels++;
    }
    return levels;
  }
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
