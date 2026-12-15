# Design

## Kontext

SonarCloud führt sonar-python 5.34. Grundlage ist der Analyzer-Quellcode auf `master` an `9ae0129e` (nach 4.26 gibt es keine Tags): `SingleInvocationRuntimeExceptionCheck`, `SingleInvocationUtils`, `UnittestUtils` und `NestedConditionalExpressionCheck`.

## Entscheidungen

- **Ein Skript für S5778 und S3358 per `ast`.** Beide Regeln sind syntaktisch; ein Skript hält die Dateiliste von `lint.sh` an einer Stelle. Verworfen: S3358 nur als Prosa, weil der Nachbau klein und exakt ist.
- **S5778 wie Sonar:** `with`-Blöcke mit `self.assertRaises`/`assertRaisesRegex`/`assertRaisesRegexp` in einer TestCase-Klasse oder `pytest.raises`, dazu der direkte Aufruf mit Lambda-Argument (erstes Lambda). Gezählt werden Aufrufe im Rumpf ohne verschachtelte `lambda`/`def`. Ausnahmen: Builtins und Typen aus `ALWAYS_SAFE_CALL_MATCHER`, `set`/`frozenset`/`object` ohne Argumente, ein Aufruf eines importierten Namens als Argument eines anderen Aufrufs, ein argumentloser Konstruktor mit großem Anfangsbuchstaben als Empfänger und `getattr`/`functools.partial`/`operator.attrgetter`/`methodcaller` als Callee.
- **S3358 wie Sonar:** jeder bedingte Ausdruck mit einem bedingten Ausdruck als Vorfahr, außer ein Vorfahr ist eine Comprehension oder ein Generator-Ausdruck.
- **Kein Unterdrückungskommentar.** Meldet das Skript etwas, das Sonar nicht meldet, wird das Skript mit Testfall korrigiert.
- **Nicht parsende Dateien werden übersprungen**; Ruff meldet den Syntaxfehler in derselben Runde. Pfadargumente außerhalb von Arbeits- und Temp-Verzeichnis enden mit Exit 2 (Sonar S8707).
- **Coverage-Gate als REMOVED plus ADDED statt MODIFIED.** Das Refinement sah ein MODIFIED vor, das den S1871-Satz und sein Szenario streicht. Die gepinnte CLI lehnt ein MODIFIED ab, das ein Szenario weglässt; die Anforderung heißt deshalb neu „Coverage-Gate und Subprozess-Regel für Agent-Skripte“ mit unverändertem übrigem Text, das Szenario geht umformuliert in die neue S1871-Anforderung.
- **S1871 bleibt Prosa**, eingeschränkt auf nicht benachbarte mehrzeilige Zweige, die Ruff `SIM114` nicht meldet. Ein Nachbau von `CheckUtils.areEquivalent` gehört nicht hierher.

## Risiken

- Sonar löst Typen auf, das Skript nähert sie über Namen und die Imports der Datei an: Ein Builtin-Name, den die Datei lokal neu bindet, gilt weiter als sicher; „importiert“ heißt importiert irgendwo in der Datei. Eine Klasse gilt als TestCase, wenn eine Basis direkt, über einen Import-Alias (`from unittest import TestCase as Base`) oder über Klassen derselben Datei `TestCase` heißt oder darauf endet; Basen aus anderen Dateien mit anderem Namen erkennt das Skript nicht. Dateien liest es als Bytes, damit `ast` eine Kodierungsangabe wie der Interpreter beachtet. Ein Resolver wie `getattr(obj, "x")` ist nur als Callee ausgenommen; sein angewendetes Ergebnis als Argument eines anderen Aufrufs zählt wie bei Sonar, dessen Argument-Aufrufe einen `RegularArgument` als Elternknoten haben (Codex-Review Runde 1). Klassen erkennt das Skript über ihren einfachen Namen; zwei gleichnamige Klassen in verschiedenen Scopes überschreiben sich in dieser Tabelle. Python-`ast` verwirft überflüssige Klammern, Sonars Baum behält sie als eigenen Knoten: `run((io.StringIO()))` und `(getattr(obj, "x"))(1)` zählt Sonar mit, das Skript nicht, und `self.assertRaises(E, (lambda: f(g())))` meldet nur das Skript (Codex-Review Runde 2). Beides kommt im Repository nicht vor; ein Nachbau mit Klammergrenzen aus den Tokens oder Scope-Auflösung lohnt sich erst bei einem echten Abweichungsfall. Prototyp und Tests: auf `main` 0 Treffer wie die Sonar-API, auf den alten Commits genau die früheren Sonar-Befunde.
