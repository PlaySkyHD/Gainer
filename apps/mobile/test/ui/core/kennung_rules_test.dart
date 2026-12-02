// Lint-Test der Kennungen (Spec 4.3, Punkt 7). Liest `lib/` als Text:
//
// - Literale in `GainerKennung('…')` und `kennung: '…'` erfüllen die Regel
//   (höchstens zwei Wörter aus Buchstaben, höchstens 20 Zeichen) und stehen
//   in normaler Schreibung; die Versalien setzt `GainerKennung`.
// - Abschnittsköpfe (`header: '…'`, `GainerSectionHeader(title: '…')`), die
//   die Regel nicht erfüllen, stehen in `kennung_exceptions.dart`. Die Liste
//   darf nur schrumpfen.
//
// Regel und Rückfall nutzen dieselbe Definition: `kennungFits`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'kennung_exceptions.dart';

/// Ein String-Literal aus dem Quelltext.
///
/// - [source]: Inhalt zwischen den Anführungszeichen, wie im Quelltext.
/// - [worst]: ungünstigste Fassung für die Regel. Eine Interpolation steht
///   als längstes Literal in ihr (`${a ? '' : ' · x g'}` → „ · x g“) oder
///   als ein Wort („X“), etwa ein Anbietername.
/// - [fixed]: nur die festen Teile; eine Interpolation zählt als Ziffer,
///   etwa die Satznummer in „Satz $n von $m“.
typedef _Literal = ({
  String file,
  int line,
  String source,
  String worst,
  String fixed,
});

typedef _Read = ({int end, String source, String worst, String fixed});

bool _isIdentifier(String char) => RegExp(r'[A-Za-z0-9_]').hasMatch(char);

bool _opensLiteral(String src, int i) {
  final char = src[i];
  if (char == "'" || char == '"') return true;
  // Rohes Literal r'…', nicht das Ende eines Bezeichners wie „bar'“.
  return char == 'r' &&
      i + 1 < src.length &&
      (src[i + 1] == "'" || src[i + 1] == '"') &&
      (i == 0 || !_isIdentifier(src[i - 1]));
}

/// Liest ein einzeiliges String-Literal ab [start]. Null, wenn dort keines
/// beginnt oder es mehrzeilig ist.
_Read? _readOne(String src, int start) {
  var i = start;
  var raw = false;
  if (src[i] == 'r') {
    raw = true;
    i++;
  }
  final quote = src[i];
  if (quote != "'" && quote != '"') return null;
  if (src.startsWith(quote * 3, i)) return null;
  final begin = i + 1;
  final worst = StringBuffer();
  final fixed = StringBuffer();
  var j = begin;
  while (j < src.length) {
    final char = src[j];
    if (char == '\n') return null;
    if (char == quote) {
      return (
        end: j + 1,
        source: src.substring(begin, j),
        worst: worst.toString(),
        fixed: fixed.toString(),
      );
    }
    if (!raw && char == r'\' && j + 1 < src.length) {
      worst.write(src[j + 1]);
      fixed.write(src[j + 1]);
      j += 2;
      continue;
    }
    if (!raw && char == r'$' && j + 1 < src.length) {
      if (src[j + 1] == '{') {
        var depth = 1;
        var k = j + 2;
        final inner = <String>[];
        while (k < src.length && depth > 0) {
          if (_opensLiteral(src, k)) {
            final literal = _readOne(src, k);
            if (literal == null) return null;
            inner.add(literal.worst);
            k = literal.end;
            continue;
          }
          if (src[k] == '{') depth++;
          if (src[k] == '}') depth--;
          k++;
        }
        final longest = inner.fold('', (a, b) => b.length > a.length ? b : a);
        worst.write(longest.isEmpty ? 'X' : longest);
        fixed.write('0');
        j = k;
        continue;
      }
      var k = j + 1;
      while (k < src.length && _isIdentifier(src[k])) {
        k++;
      }
      if (k > j + 1) {
        worst.write('X');
        fixed.write('0');
        j = k;
        continue;
      }
    }
    worst.write(char);
    fixed.write(char);
    j++;
  }
  return null;
}

/// Liest ab [start] ein Literal samt benachbarter Literale ('a' 'b').
_Read? _readLiteral(String src, int start) {
  var read = _readOne(src, start);
  if (read == null) return null;
  while (true) {
    var next = read!.end;
    while (next < src.length && src[next].trim().isEmpty) {
      next++;
    }
    if (next >= src.length || !_opensLiteral(src, next)) return read;
    final more = _readOne(src, next);
    if (more == null) return read;
    read = (
      end: more.end,
      source: read.source + more.source,
      worst: read.worst + more.worst,
      fixed: read.fixed + more.fixed,
    );
  }
}

/// Alle Literale nach [pattern] in [src]; Treffer in Kommentaren zählen
/// nicht.
List<_Literal> _literals(String file, String src, RegExp pattern) => [
  for (final match in pattern.allMatches(src))
    if (!_inComment(src, match.start))
      if (_readLiteral(src, match.end) case final read?)
        (
          file: file,
          line: '\n'.allMatches(src.substring(0, match.end)).length + 1,
          source: read.source,
          worst: read.worst,
          fixed: read.fixed,
        ),
];

bool _inComment(String src, int offset) {
  final lineStart = src.lastIndexOf('\n', offset) + 1;
  return src.substring(lineStart, offset).contains('//');
}

final _kennungPatterns = [
  RegExp(r'\bGainerKennung\(\s*'),
  RegExp(r'\bkennung:\s*'),
];

final _headerPatterns = [
  RegExp(r'\bheader:\s*'),
  RegExp(r'\bGainerSectionHeader\(\s*(?:key:\s*[^,]+,\s*)?title:\s*'),
];

List<_Literal> _scan(List<RegExp> patterns) {
  final files =
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final file in files)
      for (final pattern in patterns)
        ..._literals(
          file.path.replaceAll(r'\', '/'),
          file.readAsStringSync(),
          pattern,
        ),
  ];
}

String _describe(_Literal literal) =>
    "${literal.file}:${literal.line} '${literal.source}'";

void main() {
  group('Leser', () {
    _Literal one(String src) =>
        _literals('x.dart', src, RegExp(r'header:\s*')).single;

    test('feste Texte, benachbarte Literale und Escapes', () {
      expect(one("header: 'Gewicht',").worst, 'Gewicht');
      expect(
        one("header:\n  'Nährwerte ' 'pro 100 g',").worst,
        'Nährwerte pro 100 g',
      );
      expect(one(r"header: 'Ruhepuls \'HRV\''").worst, "Ruhepuls 'HRV'");
    });

    test('Interpolationen: ungünstigste und feste Fassung', () {
      final provider = one(r"header: 'Vorschlag prüfen · ${e.provider}'");
      expect(provider.worst, 'Vorschlag prüfen · X');
      expect(kennungFits(provider.worst), isFalse);
      final portion = one(
        r"header: 'Erkannt${g == null ? '' : ' · ${f(g)} g pro Portion'}',",
      );
      expect(portion.worst, 'Erkannt · X g pro Portion');
      expect(kennungFits(portion.worst), isFalse);
      final set = one(r"header: 'Satz $n von $total'");
      expect(set.fixed, 'Satz 0 von 0');
      expect(kennungFits(set.fixed), isTrue);
    });

    test('Kommentare und Variablen zählen nicht', () {
      expect(
        _literals(
          'x.dart',
          "// header: 'Zu langer Kopf hier'\n",
          RegExp(r'header:\s*'),
        ),
        isEmpty,
      );
      expect(
        _literals('x.dart', 'header: title,', RegExp(r'header:\s*')),
        isEmpty,
      );
    });
  });

  group('Kennungen in lib/', () {
    test('höchstens zwei Wörter und 20 Zeichen, normale Schreibung', () {
      final kennungen = _scan(_kennungPatterns);
      final tooLong = [
        for (final literal in kennungen)
          if (!kennungFits(literal.fixed)) _describe(literal),
      ];
      expect(
        tooLong,
        isEmpty,
        reason:
            'Kennungen: höchstens zwei Wörter aus Buchstaben und 20 Zeichen '
            '(Spec 4.3, Punkt 3).',
      );
      final withSharpS = [
        for (final literal in kennungen)
          // Versalien setzt GainerKennung selbst, „ß“ wird dort „SS“.
          if (kennungCase(literal.fixed).contains('ß') ||
              (literal.source.contains('ß') &&
                  literal.source == literal.source.toUpperCase()))
            _describe(literal),
      ];
      expect(
        withSharpS,
        isEmpty,
        reason: 'Kennungen in normaler Schreibung ohne „ß“ in Versalien.',
      );
    });

    test('kennungCase ersetzt ß vor den Versalien', () {
      expect(kennungCase('Größe'), 'GRÖSSE');
      expect(kennungCase('Maße'), 'MASSE');
    });
  });

  group('Abschnittsköpfe in lib/', () {
    final headers = _scan(_headerPatterns);
    final violations = [
      for (final header in headers)
        if (!kennungFits(header.worst)) header,
    ];
    bool listed(_Literal header) => kennungExceptions.any(
      (entry) => entry.file == header.file && entry.text == header.source,
    );

    test('findet Köpfe', () {
      // Schutz gegen einen Leser, der nichts mehr findet.
      expect(headers.length, greaterThan(100));
    });

    test('ein neuer zu langer Kopf steht in der Ausnahmeliste', () {
      final unlisted = [
        for (final header in violations)
          if (!listed(header)) _describe(header),
      ];
      expect(
        unlisted,
        isEmpty,
        reason:
            'Diese Köpfe fallen auf Geist zurück. Kürzen (höchstens zwei '
            'Wörter, 20 Zeichen) oder begründet in kennung_exceptions.dart '
            'eintragen.',
      );
    });

    test('die Ausnahmeliste enthält nur noch zu lange Köpfe', () {
      final stale = [
        for (final entry in kennungExceptions)
          if (!violations.any(
            (header) =>
                header.file == entry.file && header.source == entry.text,
          ))
            '${entry.file}:${entry.line} ${entry.text}',
      ];
      expect(
        stale,
        isEmpty,
        reason:
            'Diese Einträge sind gekürzt oder entfallen; aus '
            'kennung_exceptions.dart entfernen (die Liste darf nur '
            'schrumpfen).',
      );
    });
  });
}
