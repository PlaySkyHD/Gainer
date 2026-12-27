import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:test/test.dart';

import '../lints.dart';

const package = 'gainer_mobile';
const none = Exceptions(dataToUi: {}, testOnly: {}, parameters: {});

/// Rule names of the per-file findings for [source] at [path].
List<String> rulesOf(
  String path,
  String source, {
  Exceptions exceptions = none,
}) => [
  for (final finding in checkFile(
    parseSource(path, source),
    package,
    exceptions: exceptions,
  ))
    finding.rule,
];

/// Findings of the whole check for in-memory files; lib/main.dart is added.
List<Finding> checkFiles(
  Map<String, String> sources, {
  Exceptions exceptions = none,
}) => checkAll(
  {
    for (final MapEntry(:key, :value) in {
      'lib/main.dart': 'void main() {}',
      ...sources,
    }.entries)
      key: parseSource(key, value),
  },
  package,
  exceptions,
);

String parameters(int count) =>
    [for (var i = 0; i < count; i++) 'int p$i'].join(', ');

void main() {
  group('layer_import', () {
    test('domain may not import data, ui or Flutter widgets', () {
      for (final uri in [
        '../../data/x.dart',
        'package:gainer_mobile/ui/x.dart',
        'package:flutter/widgets.dart',
        'package:drift/drift.dart',
        'dart:io',
      ]) {
        expect(rulesOf('lib/domain/models/a.dart', "import '$uri';"), [
          'layer_import',
        ], reason: uri);
      }
    });

    test('domain may import domain, Dart core libraries and foundation', () {
      expect(
        rulesOf(
          'lib/domain/models/a.dart',
          "import 'dart:math';\n"
              "import 'package:flutter/foundation.dart';\n"
              "import 'package:gainer_mobile/domain/b.dart';\n"
              "import '../c.dart';",
        ),
        isEmpty,
      );
    });

    test('data may not import ui unless listed with a reason', () {
      const source = "import '../../ui/x.dart';";
      expect(rulesOf('lib/data/services/a.dart', source), ['layer_import']);
      expect(
        rulesOf(
          'lib/data/services/a.dart',
          source,
          exceptions: const Exceptions(
            dataToUi: {'lib/data/services/a.dart': 'reason'},
            testOnly: {},
            parameters: {},
          ),
        ),
        isEmpty,
      );
    });

    test('conditional import targets count', () {
      expect(
        rulesOf(
          'lib/data/a.dart',
          "import 'b.dart' if (dart.library.io) '../ui/c.dart';",
        ),
        ['layer_import'],
      );
    });

    test('a listed file that no longer imports ui is stale', () {
      final findings = checkFiles(
        {'lib/data/a.dart': 'void a() {}'},
        exceptions: const Exceptions(
          dataToUi: {'lib/data/a.dart': 'reason'},
          testOnly: {},
          parameters: {},
        ),
      );
      expect(findings.map((f) => f.rule), contains('stale_exception'));
    });
  });

  test('cupertino_only reports material imports and exports', () {
    expect(
      rulesOf(
        'lib/ui/a.dart',
        "import 'package:flutter/material.dart';\n"
            "export 'package:flutter/material.dart';",
      ),
      ['cupertino_only', 'cupertino_only'],
    );
    expect(
      rulesOf('lib/ui/a.dart', "import 'package:flutter/cupertino.dart';"),
      isEmpty,
    );
  });

  group('clipboard_write', () {
    const write = "void f() { Clipboard.setData(ClipboardData(text: 'x')); }";

    test('reports writes outside the clipboard component', () {
      expect(rulesOf('lib/ui/a.dart', write), ['clipboard_write']);
      expect(
        rulesOf('lib/ui/a.dart', 'void f() { services.Clipboard.setData(d); }'),
        ['clipboard_write'],
      );
      expect(rulesOf('lib/ui/a.dart', 'final f = Clipboard.setData;'), [
        'clipboard_write',
      ]);
    });

    test('allows reads and the component itself', () {
      expect(
        rulesOf('lib/ui/a.dart', "void f() { Clipboard.getData('t'); }"),
        isEmpty,
      );
      expect(rulesOf(clipboardFile, write), isEmpty);
    });
  });

  group('haptic_feedback', () {
    const use = 'void f() { HapticFeedback.lightImpact(); }';

    test('reports uses outside GainerHaptics', () {
      expect(rulesOf('lib/ui/a.dart', use), ['haptic_feedback']);
      expect(rulesOf(hapticsFile, use), isEmpty);
    });

    test('ignores doc comments', () {
      expect(
        rulesOf('lib/ui/a.dart', '/// Uses [HapticFeedback].\nvoid f() {}'),
        isEmpty,
      );
    });
  });

  test('animated_size reports AnimatedSize outside GainerAnimatedSize', () {
    for (final use in [
      'final w = AnimatedSize(duration: d);',
      'final w = const AnimatedSize(duration: d);',
      'final w = new AnimatedSize(duration: d);',
      'final w = const ui.AnimatedSize(duration: d);',
      'class A extends AnimatedSize {}',
    ]) {
      expect(rulesOf('lib/ui/a.dart', use), ['animated_size'], reason: use);
      expect(rulesOf(animatedSizeFile, use), isEmpty, reason: use);
    }
    expect(
      rulesOf('lib/ui/a.dart', 'final w = GainerAnimatedSize(duration: d);'),
      isEmpty,
    );
  });

  group('synced_table_write', () {
    test('reports writes to synced tables outside the sync code', () {
      for (final statement in [
        'db.into(db.localResources).insert(row);',
        'db.update(db.localOutbox).write(row);',
        'db.delete(db.localTombstones).go();',
        'db.batch((b) => b.insert(db.localConflicts, row));',
        "db.customStatement('DELETE FROM local_outbox');",
        "db.customUpdate('''\nUPDATE local_resources SET x = 1''');",
        "db.customStatement('INSERT OR REPLACE INTO local_conflicts (a) VALUES (1)');",
      ]) {
        expect(
          rulesOf('lib/data/repositories/a.dart', 'void f() { $statement }'),
          ['synced_table_write'],
          reason: statement,
        );
      }
    });

    test('allows reads, other tables and the sync code', () {
      for (final statement in [
        'db.select(db.localResources).get();',
        'db.into(db.installationMetadata).insert(row);',
        "db.customSelect('SELECT * FROM local_resources');",
      ]) {
        expect(
          rulesOf('lib/data/repositories/a.dart', 'void f() { $statement }'),
          isEmpty,
          reason: statement,
        );
      }
      const write = 'void f() { db.into(db.localResources).insert(row); }';
      expect(rulesOf('lib/data/repositories/sync/a.dart', write), isEmpty);
      expect(
        rulesOf('lib/data/services/local/local_database.dart', write),
        isEmpty,
      );
    });
  });

  group('nested_conditional', () {
    test('reports a conditional inside a conditional', () {
      expect(
        rulesOf('lib/a.dart', 'int f(bool a, bool b) => a ? 1 : b ? 2 : 3;'),
        ['nested_conditional'],
      );
      expect(
        rulesOf('lib/a.dart', 'int f(bool a, bool b) => (a ? b : !b) ? 1 : 2;'),
        ['nested_conditional'],
      );
    });

    test('allows sequential conditionals and separate closures', () {
      expect(
        rulesOf(
          'lib/a.dart',
          'int f(bool a, bool b) => (a ? 1 : 2) + (b ? 3 : 4);\n'
              'Object g(bool a, bool b) => a ? () => b ? 1 : 2 : 0;',
        ),
        isEmpty,
      );
    });
  });

  group('max_parameters', () {
    test('allows 7 and reports 8, named and optional included', () {
      expect(rulesOf('lib/a.dart', 'void f(${parameters(7)}) {}'), isEmpty);
      expect(rulesOf('lib/a.dart', 'void f(${parameters(8)}) {}'), [
        'max_parameters',
      ]);
      expect(
        rulesOf('lib/a.dart', 'void f(${parameters(6)}, {int? a, int? b}) {}'),
        ['max_parameters'],
      );
      expect(
        rulesOf('lib/a.dart', 'void f(${parameters(6)}, [int? a, int? b]) {}'),
        ['max_parameters'],
      );
    });

    test('counts constructors, methods and closures, not function types', () {
      const fields = 'final int a, b, c, d, e, f, g, h;';
      expect(
        rulesOf(
          'lib/a.dart',
          'class A { A(this.a, this.b, this.c, this.d, this.e, this.f, '
              'this.g, this.h); $fields }',
        ),
        ['max_parameters'],
      );
      expect(rulesOf('lib/a.dart', 'class A { void m(${parameters(8)}); }'), [
        'max_parameters',
      ]);
      expect(rulesOf('lib/a.dart', 'final f = (${parameters(8)}) => 0;'), [
        'max_parameters',
      ]);
      expect(
        rulesOf('lib/a.dart', 'typedef F = void Function(${parameters(8)});'),
        isEmpty,
      );
    });

    test('the baseline allows its count, not more, and goes stale', () {
      final source = 'class A { A.named(${parameters(9)}); }';
      Exceptions baseline(int count) => Exceptions(
        dataToUi: const {},
        testOnly: const {},
        parameters: {'lib/a.dart A.named': count},
      );
      expect(rulesOf('lib/a.dart', source, exceptions: baseline(9)), isEmpty);
      expect(rulesOf('lib/a.dart', source, exceptions: baseline(8)), [
        'max_parameters',
      ]);
      final stale = checkFiles({
        'lib/a.dart': source,
        'lib/main.dart': "import 'a.dart';",
      }, exceptions: baseline(10)).map((f) => f.rule);
      expect(stale, ['stale_exception']);
    });

    test('names declarations by their enclosing declarations', () {
      String nameOf(String source) {
        final unit = parseSource('lib/a.dart', source).unit;
        late String name;
        unit.accept(_ParameterListName((found) => name = found));
        return name;
      }

      expect(nameOf('class A { A.b(int x); }'), 'A.b');
      expect(nameOf('class A { A(int x); }'), 'A');
      expect(nameOf('class A { void m(int x) {} }'), 'A.m');
      expect(nameOf('void f() { g((int x) {}); }'), 'f.<closure>');
      expect(nameOf('extension E on int { void m(int x) {} }'), 'E.m');
    });
  });

  group('duplicate_literal', () {
    List<Finding> literalFindings(String source) => [
      for (final finding in checkFile(
        parseSource('lib/a.dart', source),
        package,
        exceptions: none,
      ))
        if (finding.rule == 'duplicate_literal') finding,
    ];

    String retry(int count) => [
      for (var i = 0; i < count; i++)
        "const m$i = 'Fehler $i. Bitte gleich noch einmal ' 'versuchen.';",
    ].join('\n');

    test('counts every part of adjacent strings', () {
      final findings = literalFindings('// Kopf\n${retry(3)}');
      expect(findings, hasLength(1));
      expect(findings.single.line, 2);
      expect(findings.single.message, contains("'versuchen.'"));
      expect(findings.single.message, contains('3-mal'));
    });

    test('accepts two occurrences', () {
      expect(literalFindings(retry(2)), isEmpty);
    });

    test('ignores word literals and literals under five characters', () {
      expect(
        literalFindings(
          "const a = ['style', 'style', 'style', '1, 2', '1, 2', '1, 2'];",
        ),
        isEmpty,
      );
      expect(
        literalFindings("const a = ['1, 23', '1, 23', '1, 23'];"),
        hasLength(1),
      );
    });

    test('ignores interpolations and directive URIs', () {
      expect(
        literalFindings(
          "import 'a/b.dart';\n"
          "export 'a/b.dart';\n"
          "export 'a/b.dart' show x;\n"
          r"String f(int n) => 'n: $n.' + 'n: $n.' + 'n: $n.';",
        ),
        isEmpty,
      );
    });
  });

  group('unreachable_file', () {
    test('reports lib files no entry point reaches', () {
      final findings = checkFiles({
        'lib/a.dart': "import 'b.dart';\npart 'a.g.dart';",
        'lib/a.g.dart': "part of 'a.dart';",
        'lib/b.dart': '',
        'lib/c.dart': '',
        'lib/d.dart': '',
        'lib/main.dart': "import 'package:gainer_mobile/a.dart';",
        'tool/export.dart': "import '../lib/d.dart';",
        'test/c_test.dart': "import 'package:gainer_mobile/c.dart';",
        'lib/e.dart': '',
      });
      expect(
        [for (final f in findings) '${f.path} ${f.message}'],
        [
          'lib/c.dart nur von Tests erreichbar; löschen oder in testOnlyFiles '
              'mit Grund eintragen.',
          'lib/e.dart von keinem Einstiegspunkt und keinem Test erreichbar; '
              'löschen.',
        ],
      );
    });

    test('listed test-only files pass until production reaches them', () {
      const exceptions = Exceptions(
        dataToUi: {},
        testOnly: {'lib/c.dart': 'reason'},
        parameters: {},
      );
      expect(
        checkFiles({
          'lib/c.dart': '',
          'test/c_test.dart': "import 'package:gainer_mobile/c.dart';",
        }, exceptions: exceptions),
        isEmpty,
      );
      expect(
        checkFiles({
          'lib/c.dart': '',
          'lib/main.dart': "import 'c.dart';",
        }, exceptions: exceptions).map((f) => f.rule),
        ['stale_exception'],
      );
    });
  });

  test('generated files are skipped', () {
    expect(
      rulesOf('lib/a.g.dart', "import 'package:flutter/material.dart';"),
      isEmpty,
    );
    expect(
      rulesOf(
        'lib/generated/a.dart',
        'void f() { HapticFeedback.lightImpact(); }',
      ),
      isEmpty,
    );
  });

  test('a syntax error is a format error', () {
    expect(
      () => parseSource('lib/a.dart', 'void f( {'),
      throwsA(isA<FormatException>()),
    );
  });
}

class _ParameterListName extends RecursiveAstVisitor<void> {
  _ParameterListName(this.onFound);

  final void Function(String) onFound;

  @override
  void visitFormalParameterList(FormalParameterList node) {
    onFound(declarationName(node));
    super.visitFormalParameterList(node);
  }
}
