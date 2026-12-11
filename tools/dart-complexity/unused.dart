// Reports public top-level declarations in apps/mobile/lib that nothing uses.
//
//   dart tools/dart-complexity/unused.dart [<apps/mobile directory>]
//
// Resolves lib, test, integration_test, test_driver and tool with the app's
// packages (`flutter pub get` first) and lists every public class, enum,
// mixin, extension, typedef, function and variable of a non-generated lib file
//  - that no other declaration uses at all ("ungenutzt"), and
//  - that only tests use ("nur Tests").
// A use of a member (static member, enum value, extension method, constructor)
// counts for its top-level declaration; uses inside the declaration itself do
// not. Declarations marked @pragma('vm:entry-point') and `main` are entry
// points. The report takes about a minute and is not part of CI; it always
// exits 0 unless the input is unusable (exit 2).
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';

import 'lints.dart' show sourceDirectories;

/// Where uses of a declaration come from.
class Uses {
  final production = <Element>{};
  final tests = <Element>{};
}

/// Top-level declaration that [element] belongs to, or null for elements
/// outside a library scope (locals, parameters, type parameters).
Element? topLevelOf(Element? element) {
  var current = element?.baseElement;
  while (current != null) {
    final parent = current.enclosingElement;
    if (parent is LibraryElement) {
      return current is PropertyAccessorElement ? current.variable : current;
    }
    current = parent;
  }
  return null;
}

class _UseCollector extends RecursiveAstVisitor<void> {
  _UseCollector(this.target);

  final Set<Element> target;
  Element? _current;

  void _use(Element? element) {
    final top = topLevelOf(element);
    if (top != null && top != _current) target.add(top);
  }

  @override
  void visitImportDirective(ImportDirective node) {}

  @override
  void visitExportDirective(ExportDirective node) {}

  @override
  void visitClassDeclaration(ClassDeclaration node) => _within(
    node.declaredFragment?.element,
    () => super.visitClassDeclaration(node),
  );

  @override
  void visitEnumDeclaration(EnumDeclaration node) => _within(
    node.declaredFragment?.element,
    () => super.visitEnumDeclaration(node),
  );

  @override
  void visitMixinDeclaration(MixinDeclaration node) => _within(
    node.declaredFragment?.element,
    () => super.visitMixinDeclaration(node),
  );

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) => _within(
    node.declaredFragment?.element,
    () => super.visitExtensionDeclaration(node),
  );

  @override
  void visitExtensionTypeDeclaration(ExtensionTypeDeclaration node) => _within(
    node.declaredFragment?.element,
    () => super.visitExtensionTypeDeclaration(node),
  );

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.parent is CompilationUnit) {
      _within(
        node.declaredFragment?.element,
        () => super.visitFunctionDeclaration(node),
      );
    } else {
      super.visitFunctionDeclaration(node);
    }
  }

  @override
  void visitGenericTypeAlias(GenericTypeAlias node) => _within(
    node.declaredFragment?.element,
    () => super.visitGenericTypeAlias(node),
  );

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (node.parent?.parent is TopLevelVariableDeclaration) {
      _within(
        node.declaredFragment?.element,
        () => super.visitVariableDeclaration(node),
      );
    } else {
      super.visitVariableDeclaration(node);
    }
  }

  void _within(Element? element, void Function() visit) {
    final outer = _current;
    _current = element?.baseElement ?? outer;
    visit();
    _current = outer;
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    _use(node.element);
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitNamedType(NamedType node) {
    _use(node.element);
    super.visitNamedType(node);
  }

  @override
  void visitConstructorName(ConstructorName node) {
    _use(node.element);
    super.visitConstructorName(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    _use(node.element);
    super.visitBinaryExpression(node);
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    _use(node.element);
    super.visitIndexExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    _use(node.element);
    super.visitPrefixExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    _use(node.element);
    super.visitPostfixExpression(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _use(node.element);
    _use(node.readElement);
    _use(node.writeElement);
    super.visitAssignmentExpression(node);
  }

  @override
  void visitAnnotation(Annotation node) {
    _use(node.element);
    super.visitAnnotation(node);
  }

  @override
  void visitExtensionOverride(ExtensionOverride node) {
    _use(node.element);
    super.visitExtensionOverride(node);
  }

  @override
  void visitSuperConstructorInvocation(SuperConstructorInvocation node) {
    _use(node.element);
    super.visitSuperConstructorInvocation(node);
  }

  @override
  void visitRedirectingConstructorInvocation(
    RedirectingConstructorInvocation node,
  ) {
    _use(node.element);
    super.visitRedirectingConstructorInvocation(node);
  }
}

/// Public top-level declarations of [unit] that are no entry points.
Iterable<(Element, int)> declarationsOf(CompilationUnit unit) sync* {
  for (final member in unit.declarations) {
    if (_isEntryPoint(member)) continue;
    final fragments = switch (member) {
      TopLevelVariableDeclaration(:final variables) => [
        for (final variable in variables.variables) variable.declaredFragment,
      ],
      FunctionDeclaration(:final name) when name.lexeme == 'main' => const [],
      ExtensionDeclaration(name: null) => const [],
      _ => [member.declaredFragment],
    };
    for (final fragment in fragments) {
      final element = fragment?.element;
      final name = element?.name;
      if (element != null && name != null && !name.startsWith('_')) {
        yield (topLevelOf(element) ?? element.baseElement, member.offset);
      }
    }
  }
}

bool _isEntryPoint(AnnotatedNode node) => node.metadata.any(
  (annotation) =>
      annotation.name.name == 'pragma' &&
      '${annotation.arguments?.arguments.firstOrNull}'.contains('entry-point'),
);

bool _isGenerated(String path) =>
    path.endsWith('.g.dart') || path.split('/').contains('generated');

/// Result of [findUnused]: labels `<path>:<line> <name>`, sorted.
typedef UnusedReport = ({
  List<String> unused,
  List<String> testOnly,
  int checked,
});

/// Resolves the Dart files of the absolute [mobile] directory and returns the
/// public top-level declarations of lib that only tests or nothing use.
///
/// Throws [FormatException] when lib/main.dart is missing or a file does not
/// resolve.
Future<UnusedReport> findUnused(String mobile) async {
  final paths = [
    for (final name in sourceDirectories)
      if (Directory('$mobile/$name').existsSync())
        for (final entity in Directory(
          '$mobile/$name',
        ).listSync(recursive: true))
          if (entity is File && entity.path.endsWith('.dart')) entity.path,
  ]..sort();
  if (!paths.contains('$mobile/lib/main.dart')) {
    throw FormatException('$mobile/lib/main.dart fehlt');
  }
  final collection = AnalysisContextCollection(includedPaths: [mobile]);
  final uses = Uses();
  final declared = <Element, String>{};
  for (final path in paths) {
    final relative = path.substring(mobile.length + 1);
    final result = await collection
        .contextFor(path)
        .currentSession
        .getResolvedUnit(path);
    if (result is! ResolvedUnitResult) {
      throw FormatException('$relative nicht auflösbar');
    }
    final unit = result.unit;
    unit.accept(
      _UseCollector(
        relative.startsWith('test/') ? uses.tests : uses.production,
      ),
    );
    if (relative.startsWith('lib/') && !_isGenerated(relative)) {
      for (final (element, offset) in declarationsOf(unit)) {
        final line = result.lineInfo.getLocation(offset).lineNumber;
        declared[element] = '$relative:$line ${element.name}';
      }
    }
  }
  final unused = <String>[];
  final testOnly = <String>[];
  for (final MapEntry(key: element, value: label) in declared.entries) {
    if (uses.production.contains(element)) continue;
    (uses.tests.contains(element) ? testOnly : unused).add(label);
  }
  await collection.dispose();
  return (
    unused: unused..sort(),
    testOnly: testOnly..sort(),
    checked: declared.length,
  );
}

Future<void> main(List<String> arguments) async {
  final mobile = Directory(
    arguments.isEmpty
        ? Platform.script.resolve('../../apps/mobile').toFilePath()
        : arguments.single,
  ).absolute.uri.normalizePath().toFilePath().replaceAll(RegExp(r'/$'), '');
  try {
    final report = await findUnused(mobile);
    stdout.writeln('Ungenutzt (${report.unused.length}):');
    report.unused.forEach((label) => stdout.writeln('  $label'));
    stdout.writeln('Nur Tests (${report.testOnly.length}):');
    report.testOnly.forEach((label) => stdout.writeln('  $label'));
    stdout.writeln('${report.checked} öffentliche Deklarationen geprüft.');
  } on FormatException catch (error) {
    stderr.writeln('Fehler: ${error.message}');
    exitCode = 2;
  }
}
