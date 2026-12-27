// Checks Gainer conventions for apps/mobile that `flutter analyze` does not know.
//
//   dart tools/dart-complexity/lints.dart [<apps/mobile directory>]
//
// Rules (see `rules` below): layer imports, Cupertino only, clipboard,
// haptics and AnimatedSize only through their components, synced tables written
// only by the sync code, Sonar S3358 (nested conditional expressions), Sonar
// S107 (more than 7 parameters), Sonar S1192 (duplicated string literals) and
// lib files that no entry point reaches.
//
// Every rule works on the parsed syntax tree, without resolution, so the check
// needs no Flutter packages and runs in a few seconds. Generated code
// (`*.g.dart`, a `generated` directory) is skipped like in Sonar, except for the
// reachability graph.
//
// Exit 0 without findings, 1 with findings, 2 when the input is unusable.
import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

import 'parameter_baseline.dart';

/// Rule names with the convention each one enforces.
const rules = {
  'layer_import':
      'lib/domain importiert nur lib/domain, Dart-Kernbibliotheken und '
      'package:flutter/foundation.dart; lib/data importiert nichts aus lib/ui.',
  'cupertino_only': 'Kein package:flutter/material.dart in lib.',
  'clipboard_write': 'Kopieren nur über copyWithFeedback bzw. GainerCopyRow.',
  'haptic_feedback': 'Haptik nur über GainerHaptics.',
  'animated_size':
      'Größenwechsel nur über GainerAnimatedSize; AnimatedSize mit '
      'Duration.zero wirft bei reduzierter Bewegung einen Layoutfehler.',
  'synced_table_write':
      'Synchronisierte Tabellen schreibt nur der Sync-Code; fachliche '
      'Änderungen laufen über LocalSyncStore.commitMutation.',
  'nested_conditional':
      'Sonar S3358: keine verschachtelten Bedingungsausdrücke; switch oder if '
      'verwenden.',
  'max_parameters':
      'Sonar S107: höchstens $maxParameters Parameter je Funktion, Methode '
      'oder Konstruktor; zusammengehörige Werte als Record oder Parameterobjekt '
      'bündeln.',
  'duplicate_literal':
      'Sonar S1192: ein String-Literal, das in einer Datei '
      '$literalThreshold-mal oder öfter vorkommt, als Konstante anlegen.',
  'unreachable_file':
      'Jede Datei in lib ist von lib/main.dart, einem Werkzeug unter tool/ '
      'oder einem Einstiegspunkt der Integrationstests erreichbar.',
  'stale_exception':
      'Ausnahmen in lints.dart, die nicht mehr gebraucht werden.',
};

/// Highest parameter count Sonar S107 accepts.
const maxParameters = 7;

/// Occurrences in one file from which Sonar S1192 reports a literal
/// (`threshold` of the rule in both active Sonar profiles).
const literalThreshold = 3;

/// Shortest literal Sonar S1192 reports. Calibrated, not documented: on lib
/// Sonar reported `versuchen.` (PR #912) but none of the shorter repeated
/// literals; SonarPython uses the same limit.
const minLiteralLength = 5;

/// Literals Sonar S1192 does not report however often they occur: only
/// letters, digits, `_` and `-` (keys, names, identifiers). Calibrated on lib,
/// where Sonar reports none of 317 such repeated literals.
final _wordLiteral = RegExp(r'^[_\-a-zA-Z0-9]+$');

/// lib/data files that may import lib/ui, with the reason.
const dataToUiExceptions = {
  'lib/data/services/auth/mobile_auth_controller.dart':
      'Kompositionswurzel der angemeldeten Sitzung: erzeugt die ViewModels '
      'und Controller der Bereiche.',
  'lib/data/services/native/training_live_activity_coordinator.dart':
      'spiegelt laufendes Training und Pausentimer (UI-Controller) in die '
      'Live Activity.',
  'lib/data/services/native/watch_session_coordinator.dart':
      'spiegelt laufende Trainings- und Cardio-Controller auf die Apple Watch '
      'und führt deren Befehle aus.',
  'lib/data/services/native/workout_set_commands.dart':
      'führt „Satz erledigt“ von Apple Watch und Live-Aktivität über das '
      'ViewModel des laufenden Trainings aus.',
  'lib/data/services/native/native_feature_lifecycle_coordinator.dart':
      'meldet App-Lebenszyklus und Erweiterungsrouten an die ViewModels von '
      'Körper und Ernährung.',
};

/// lib files that only tests reach, with the reason they stay.
const testOnlyFiles = <String, String>{};

/// The exceptions the rules accept; tests pass their own.
class Exceptions {
  const Exceptions({
    this.dataToUi = dataToUiExceptions,
    this.testOnly = testOnlyFiles,
    this.parameters = parameterBaseline,
  });

  /// lib/data files that may import lib/ui.
  final Map<String, String> dataToUi;

  /// lib files that only tests reach.
  final Map<String, String> testOnly;

  /// Parameter counts above [maxParameters] that may stay.
  final Map<String, int> parameters;
}

const clipboardFile = 'lib/ui/core/components/gainer_clipboard.dart';
const hapticsFile = 'lib/ui/core/components/gainer_haptics.dart';
const animatedSizeFile = 'lib/ui/core/components/gainer_animated_size.dart';
const _animatedSize = 'AnimatedSize';

/// Drift getters of the tables the sync owns.
const syncedTables = {
  'localResources',
  'localOutbox',
  'localTombstones',
  'localConflicts',
};

/// Drift calls that only read the table passed to them.
const readingCalls = {
  'select',
  'selectOnly',
  'alias',
  'innerJoin',
  'leftOuterJoin',
  'crossJoin',
};

final _syncedTableSqlWrite = RegExp(
  r'\b(?:insert\s+(?:or\s+\w+\s+)?into|replace\s+into|update|delete\s+from)'
  r'\s+["`]?local_(?:resources|outbox|tombstones|conflicts)\b',
  caseSensitive: false,
);

/// Dart libraries the domain layer must not use.
const _platformDartLibraries = {
  'dart:ffi',
  'dart:html',
  'dart:io',
  'dart:isolate',
  'dart:js',
  'dart:js_interop',
  'dart:ui',
};

/// Package libraries the domain layer may use.
const _domainPackageLibraries = {
  'package:collection/collection.dart',
  'package:flutter/foundation.dart',
  'package:meta/meta.dart',
};

class Finding implements Comparable<Finding> {
  Finding(this.path, this.line, this.column, this.rule, this.message);

  final String path;
  final int line;
  final int column;
  final String rule;
  final String message;

  @override
  int compareTo(Finding other) {
    final byPath = path.compareTo(other.path);
    if (byPath != 0) return byPath;
    final byLine = line.compareTo(other.line);
    return byLine != 0 ? byLine : column.compareTo(other.column);
  }

  @override
  String toString() => '$path:$line:$column: $rule: $message';
}

/// Parsed Dart file of apps/mobile, [path] relative to apps/mobile with `/`.
class SourceFile {
  SourceFile(this.path, this.unit, this.lineInfo);

  final String path;
  final CompilationUnit unit;
  final LineInfo lineInfo;

  bool get isGenerated =>
      path.endsWith('.g.dart') || path.split('/').contains('generated');

  Finding finding(int offset, String rule, String message) {
    final location = lineInfo.getLocation(offset);
    return Finding(
      path,
      location.lineNumber,
      location.columnNumber,
      rule,
      message,
    );
  }
}

/// Parses [source] strictly; throws [FormatException] on a syntax error.
SourceFile parseSource(String path, String source) {
  try {
    final result = parseString(
      content: source,
      path: path,
      featureSet: FeatureSet.latestLanguageVersion(),
    );
    return SourceFile(path, result.unit, result.lineInfo);
  } on ArgumentError catch (error) {
    throw FormatException('$path: Syntaxfehler: ${error.message}');
  }
}

/// Resolves the target of a directive in [from] to a path relative to
/// apps/mobile, or returns `dart:`/`package:` URIs of other packages as is.
String resolveUri(String from, String uri, String packageName) {
  final own = 'package:$packageName/';
  if (uri.startsWith(own)) return 'lib/${uri.substring(own.length)}';
  if (uri.startsWith('dart:') || uri.startsWith('package:')) return uri;
  final segments = from.split('/')..removeLast();
  for (final part in uri.split('/')) {
    if (part == '..') {
      if (segments.isNotEmpty) segments.removeLast();
    } else if (part != '.' && part.isNotEmpty) {
      segments.add(part);
    }
  }
  return segments.join('/');
}

/// Every URI a directive of [file] names, conditional imports included.
Iterable<({UriBasedDirective directive, String uri})> directiveUris(
  SourceFile file,
) sync* {
  for (final directive in file.unit.directives) {
    if (directive is UriBasedDirective) {
      final uri = directive.uri.stringValue;
      if (uri != null) yield (directive: directive, uri: uri);
      if (directive is NamespaceDirective) {
        for (final configuration in directive.configurations) {
          final value = configuration.uri.stringValue;
          if (value != null) yield (directive: directive, uri: value);
        }
      }
    }
  }
}

/// Findings of the per-file rules for one file under lib.
///
/// Records every declaration above [maxParameters] in [longParameterLists]
/// (`<path> <declaration>` to its count), for the baseline check.
List<Finding> checkFile(
  SourceFile file,
  String packageName, {
  Exceptions exceptions = const Exceptions(),
  Map<String, int>? longParameterLists,
}) {
  if (file.isGenerated) return const [];
  final findings = <Finding>[..._layerFindings(file, packageName, exceptions)];
  file.unit.accept(
    _RuleVisitor(
      file,
      findings,
      exceptions.parameters,
      longParameterLists ?? {},
    ),
  );
  return findings;
}

/// Baseline entries whose declaration is gone or has fewer parameters now.
List<Finding> checkStaleParameterBaseline(
  Map<String, int> longParameterLists, [
  Map<String, int> baseline = parameterBaseline,
]) => [
  for (final MapEntry(:key, :value) in baseline.entries)
    if ((longParameterLists[key] ?? 0) < value)
      Finding(
        'tools/dart-complexity/parameter_baseline.dart',
        1,
        1,
        'stale_exception',
        longParameterLists[key] == null
            ? '$key hat nicht mehr als $maxParameters Parameter oder fehlt; '
                  'Eintrag löschen.'
            : '$key hat nur noch ${longParameterLists[key]} Parameter; '
                  'Eintrag senken.',
      ),
];

Iterable<Finding> _layerFindings(
  SourceFile file,
  String packageName,
  Exceptions exceptions,
) sync* {
  final inDomain = file.path.startsWith('lib/domain/');
  final inData = file.path.startsWith('lib/data/');
  for (final (:directive, :uri) in directiveUris(file)) {
    final target = resolveUri(file.path, uri, packageName);
    if (target == 'package:flutter/material.dart') {
      yield file.finding(
        directive.offset,
        'cupertino_only',
        'Material-Import; Cupertino-Widgets verwenden.',
      );
    }
    if (inDomain && !_allowedInDomain(target)) {
      yield file.finding(
        directive.offset,
        'layer_import',
        'lib/domain darf $uri nicht importieren.',
      );
    }
    if (inData &&
        target.startsWith('lib/ui/') &&
        !exceptions.dataToUi.containsKey(file.path)) {
      yield file.finding(
        directive.offset,
        'layer_import',
        'lib/data darf lib/ui nicht importieren ($uri).',
      );
    }
  }
}

bool _allowedInDomain(String target) {
  if (target.startsWith('lib/')) return target.startsWith('lib/domain/');
  if (target.startsWith('dart:')) {
    return !_platformDartLibraries.contains(target);
  }
  return _domainPackageLibraries.contains(target);
}

class _RuleVisitor extends RecursiveAstVisitor<void> {
  _RuleVisitor(
    this.file,
    this.findings,
    this.baseline,
    this.longParameterLists,
  );

  final SourceFile file;
  final List<Finding> findings;
  final Map<String, int> baseline;
  final Map<String, int> longParameterLists;

  /// Each string literal value of the file with its occurrences.
  final _literals = <String, List<SimpleStringLiteral>>{};

  bool get _syncCode =>
      file.path.startsWith('lib/data/repositories/sync/') ||
      file.path == 'lib/data/services/local/local_database.dart';

  void _report(AstNode node, String rule, String message) =>
      findings.add(file.finding(node.offset, rule, message));

  @override
  void visitComment(Comment node) {
    // References in doc comments are no uses.
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final name = node.name;
    if (name == 'HapticFeedback' && file.path != hapticsFile) {
      _report(
        node,
        'haptic_feedback',
        'HapticFeedback; GainerHaptics verwenden.',
      );
    } else if (name == _animatedSize) {
      _reportAnimatedSize(node);
    } else if (name == 'setData' &&
        file.path != clipboardFile &&
        _qualifier(node.parent, node) == 'Clipboard') {
      _report(
        node,
        'clipboard_write',
        'Clipboard.setData; copyWithFeedback oder GainerCopyRow verwenden.',
      );
    } else if (syncedTables.contains(name) &&
        !_syncCode &&
        _qualifier(node.parent, node) != null &&
        !_isReadArgument(node.parent!)) {
      _report(
        node,
        'synced_table_write',
        '$name außerhalb des Sync-Codes nur lesen (select); Änderungen über '
            'LocalSyncStore.commitMutation.',
      );
    }
    super.visitSimpleIdentifier(node);
  }

  /// With `const` or `new`, in `extends` and as a type the name is no
  /// [SimpleIdentifier].
  @override
  void visitNamedType(NamedType node) {
    if (node.name.lexeme == _animatedSize) _reportAnimatedSize(node);
    super.visitNamedType(node);
  }

  void _reportAnimatedSize(AstNode node) {
    if (file.path == animatedSizeFile) return;
    _report(
      node,
      'animated_size',
      'AnimatedSize; GainerAnimatedSize verwenden.',
    );
  }

  @override
  void visitCompilationUnit(CompilationUnit node) {
    super.visitCompilationUnit(node);
    for (final MapEntry(key: value, value: nodes) in _literals.entries) {
      if (nodes.length >= literalThreshold &&
          value.length >= minLiteralLength &&
          !_wordLiteral.hasMatch(value)) {
        _report(
          nodes.first,
          'duplicate_literal',
          "Literal '$value' ${nodes.length}-mal in der Datei (S1192); als "
              'Konstante anlegen.',
        );
      }
    }
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    _checkSql(node, node.value);
    // Every part of adjacent strings is a literal of its own, as in Sonar.
    final parent = node.parent;
    if (parent is! Directive && parent is! Configuration) {
      (_literals[node.value] ??= []).add(node);
    }
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitInterpolationString(InterpolationString node) {
    _checkSql(node, node.value);
    super.visitInterpolationString(node);
  }

  void _checkSql(AstNode node, String text) {
    if (!_syncCode && _syncedTableSqlWrite.hasMatch(text)) {
      _report(
        node,
        'synced_table_write',
        'SQL schreibt eine synchronisierte Tabelle außerhalb des Sync-Codes.',
      );
    }
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    if (_enclosingConditional(node) != null) {
      _report(
        node,
        'nested_conditional',
        'Verschachtelter Bedingungsausdruck (S3358); switch oder if verwenden.',
      );
    }
    super.visitConditionalExpression(node);
  }

  @override
  void visitFormalParameterList(FormalParameterList node) {
    final owner = node.parent;
    final isDefinition =
        owner is MethodDeclaration ||
        owner is ConstructorDeclaration ||
        owner is PrimaryConstructorDeclaration ||
        (owner is FunctionExpression && owner.body is! EmptyFunctionBody);
    final count = node.parameters.length;
    if (isDefinition && count > maxParameters) {
      final key = '${file.path} ${declarationName(node)}';
      final allowed = baseline[key];
      if (allowed == null || count > allowed) {
        _report(
          node,
          'max_parameters',
          '$count Parameter (S107, höchstens $maxParameters'
              '${allowed == null ? '' : ', Bestand $allowed'}); als Record '
              'oder Parameterobjekt bündeln.',
        );
      }
      longParameterLists[key] = count;
    }
    super.visitFormalParameterList(node);
  }
}

/// Name of the declaration that owns [node], qualified by its enclosing
/// declarations, e.g. `SetRow`, `SetRow.compact`, `build.<closure>`.
String declarationName(AstNode node) {
  final names = <String>[];
  for (AstNode? current = node.parent; current != null;) {
    final name = switch (current) {
      ClassDeclaration(:final namePart) => namePart.typeName.lexeme,
      EnumDeclaration(:final namePart) => namePart.typeName.lexeme,
      ExtensionTypeDeclaration(:final namePart) => namePart.typeName.lexeme,
      MixinDeclaration(:final name) => name.lexeme,
      ExtensionDeclaration(:final name) => name?.lexeme ?? '<extension>',
      ConstructorDeclaration(:final name) => name?.lexeme,
      MethodDeclaration(:final name) => name.lexeme,
      FunctionDeclaration(:final name) => name.lexeme,
      FunctionExpression(:final parent) when parent is! FunctionDeclaration =>
        '<closure>',
      _ => null,
    };
    if (name != null) names.add(name);
    current = current.parent;
  }
  return names.reversed.join('.');
}

/// The prefix or target `X` of `X.name`, if [parent] qualifies [name] so.
String? _qualifier(AstNode? parent, SimpleIdentifier name) {
  Expression? target;
  if (parent is PrefixedIdentifier && parent.identifier == name) {
    target = parent.prefix;
  } else if (parent is PropertyAccess && parent.propertyName == name) {
    target = parent.target;
  } else if (parent is MethodInvocation && parent.methodName == name) {
    target = parent.target;
  }
  return switch (target) {
    SimpleIdentifier(:final name) => name,
    PrefixedIdentifier(:final identifier) => identifier.name,
    PropertyAccess(:final propertyName) => propertyName.name,
    _ => target == null ? null : '',
  };
}

/// Whether [access] is the argument of a Drift call that only reads.
bool _isReadArgument(AstNode access) {
  final list = access.parent;
  final call = list?.parent;
  return list is ArgumentList &&
      call is MethodInvocation &&
      readingCalls.contains(call.methodName.name);
}

/// The nearest conditional expression around [node] inside the same function.
ConditionalExpression? _enclosingConditional(AstNode node) {
  for (var parent = node.parent; parent != null; parent = parent.parent) {
    if (parent is ConditionalExpression) return parent;
    if (parent is FunctionBody || parent is Statement) return null;
  }
  return null;
}

/// Follows import, export and part directives from [roots] through [graph].
Set<String> reach(Iterable<String> roots, Map<String, Set<String>> graph) {
  final seen = <String>{};
  final pending = [...roots];
  while (pending.isNotEmpty) {
    final next = pending.removeLast();
    if (!seen.add(next)) continue;
    pending.addAll(graph[next] ?? const <String>{});
  }
  return seen;
}

/// Directive graph of [files]: path to the apps/mobile paths it names.
Map<String, Set<String>> directiveGraph(
  Iterable<SourceFile> files,
  String packageName,
) => {
  for (final file in files)
    file.path: {
      for (final (directive: _, :uri) in directiveUris(file))
        if (resolveUri(file.path, uri, packageName) case final target
            when !target.contains(':'))
          target,
    },
};

/// Unreachable lib files and stale [Exceptions.testOnly] entries.
List<Finding> checkReachability(
  Map<String, SourceFile> files,
  String packageName, [
  Exceptions exceptions = const Exceptions(),
]) {
  final graph = directiveGraph(files.values, packageName);
  final production = reach([
    'lib/main.dart',
    for (final path in files.keys)
      if (path.startsWith('integration_test/') ||
          path.startsWith('test_driver/') ||
          path.startsWith('tool/'))
        path,
  ], graph);
  final tests = reach([
    for (final path in files.keys)
      if (path.startsWith('test/')) path,
  ], graph);
  return [
    for (final file in files.values)
      if (file.path.startsWith('lib/') &&
          !production.contains(file.path) &&
          !exceptions.testOnly.containsKey(file.path))
        file.finding(
          0,
          'unreachable_file',
          tests.contains(file.path)
              ? 'nur von Tests erreichbar; löschen oder in testOnlyFiles mit '
                    'Grund eintragen.'
              : 'von keinem Einstiegspunkt und keinem Test erreichbar; '
                    'löschen.',
        ),
    for (final path in exceptions.testOnly.keys)
      if (!files.containsKey(path) || production.contains(path))
        _staleException(
          'testOnlyFiles: $path fehlt oder ist produktiv erreichbar.',
        ),
  ];
}

/// [Exceptions.dataToUi] entries whose file no longer imports lib/ui.
List<Finding> checkStaleLayerExceptions(
  Map<String, SourceFile> files,
  String packageName, [
  Exceptions exceptions = const Exceptions(),
]) {
  bool importsUi(SourceFile file) => directiveUris(file).any(
    (entry) =>
        resolveUri(file.path, entry.uri, packageName).startsWith('lib/ui/'),
  );
  return [
    for (final path in exceptions.dataToUi.keys)
      if (files[path] == null || !importsUi(files[path]!))
        _staleException(
          'dataToUiExceptions: $path fehlt oder importiert lib/ui nicht mehr.',
        ),
  ];
}

Finding _staleException(String message) => Finding(
  'tools/dart-complexity/lints.dart',
  1,
  1,
  'stale_exception',
  message,
);

/// All findings for the parsed files of one apps/mobile directory.
List<Finding> checkAll(
  Map<String, SourceFile> files,
  String packageName, [
  Exceptions exceptions = const Exceptions(),
]) {
  final longParameterLists = <String, int>{};
  final findings = <Finding>[
    for (final file in files.values)
      if (file.path.startsWith('lib/'))
        ...checkFile(
          file,
          packageName,
          exceptions: exceptions,
          longParameterLists: longParameterLists,
        ),
    ...checkStaleParameterBaseline(longParameterLists, exceptions.parameters),
    ...checkReachability(files, packageName, exceptions),
    ...checkStaleLayerExceptions(files, packageName, exceptions),
  ];
  return findings..sort();
}

/// Directories of apps/mobile whose Dart files the check reads.
const sourceDirectories = [
  'lib',
  'test',
  'integration_test',
  'test_driver',
  'tool',
];

/// Reads and parses every Dart file under [sourceDirectories] of [mobile].
Map<String, SourceFile> readMobile(Directory mobile) {
  final files = <String, SourceFile>{};
  for (final name in sourceDirectories) {
    final directory = Directory('${mobile.path}/$name');
    if (!directory.existsSync()) continue;
    for (final entity in directory.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path
          .substring(mobile.path.length + 1)
          .replaceAll('\\', '/');
      files[path] = parseSource(path, entity.readAsStringSync());
    }
  }
  if (!files.containsKey('lib/main.dart')) {
    throw FormatException('${mobile.path}/lib/main.dart fehlt');
  }
  return files;
}

/// The `name:` of the pubspec in [mobile].
String packageNameOf(Directory mobile) {
  final pubspec = File('${mobile.path}/pubspec.yaml');
  if (!pubspec.existsSync()) {
    throw FormatException('${pubspec.path} fehlt');
  }
  final match = RegExp(
    r'^name:\s*(\w+)\s*$',
    multiLine: true,
  ).firstMatch(pubspec.readAsStringSync());
  if (match == null) throw FormatException('${pubspec.path} ohne name');
  return match.group(1)!;
}

Directory _defaultMobile() =>
    Directory.fromUri(Platform.script.resolve('../../apps/mobile'));

void main(List<String> arguments) {
  if (arguments.length > 1 || arguments.any((a) => a.startsWith('-'))) {
    stderr.writeln('Aufruf: dart lints.dart [<apps/mobile-Verzeichnis>]');
    exitCode = 2;
    return;
  }
  final mobile = arguments.isEmpty
      ? _defaultMobile()
      : Directory(arguments.single);
  final watch = Stopwatch()..start();
  try {
    final root = Directory(mobile.absolute.path.replaceAll(RegExp(r'/$'), ''));
    final files = readMobile(root);
    final findings = checkAll(files, packageNameOf(root));
    findings.forEach(stdout.writeln);
    final checked = files.keys.where((p) => p.startsWith('lib/')).length;
    stdout.writeln(
      '$checked Dateien in lib geprüft, ${findings.length} Verstöße '
      '(${watch.elapsedMilliseconds} ms).',
    );
    if (findings.isNotEmpty) {
      stdout.writeln('Regeln:');
      for (final rule in {for (final f in findings) f.rule}) {
        stdout.writeln('  $rule: ${rules[rule]}');
      }
      exitCode = 1;
    }
  } on FormatException catch (error) {
    stderr.writeln('Fehler: ${error.message}');
    exitCode = 2;
  } on FileSystemException catch (error) {
    stderr.writeln('Fehler: ${error.message} (${error.path})');
    exitCode = 2;
  }
}
