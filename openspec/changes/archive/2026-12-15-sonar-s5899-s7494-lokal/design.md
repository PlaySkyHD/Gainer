# Design

## Regelquelle

sonar-python `master` an `9ae0129e3f7b41be37b3b128e4b6447b467c278a` (Plugin 5.34.0.50317 hat keinen Tag): `NotDiscoverableTestMethodCheck` (S5899), `RewriteCollectionConstructorAsComprehensionCheck` mit `IsComprehensionTransformedChecker` (S7494). Details im Refinement von #1078.

## Entscheidungen

- Beide Regeln als Methoden `Module.s5899()` und `Module.s7494()` im bestehenden Skript; Import-Auflösung, Elternkarte, CLI und Pfadschutz werden wiederverwendet. Ein eigenes Skript würde Code doppeln (Duplikationsgrenze 3 %).
- S5899-Klasse: genau ein Eintrag in `bases`, der über Klassen derselben Datei auf einen qualifizierten Namen mit `unittest` und `TestCase` führt. Ausnahmen wie Sonar: Präfix `test` oder `_`, Name aus `UnittestUtils.allMethods()`, Dekorator, ein Parameter außer `self` und außer Namen von `@pytest.fixture`-Funktionen der Datei. Verwendet ist ein Helfer, wenn sein Name als `self.<n>`/`cls.<n>`-Attribut oder bloßer Name in einer Methode der Klasse vorkommt. Geprüft wird jede Klasse über ihren AST-Knoten; Basen löst die Prüfung über den Klassennamen auf.
- S7494 nur für `builtins.dict` mit genau einem Generator-Argument. Nicht gemeldet: Element ist ein Tupel-Literal (Ruff C402 bzw. Sonar-Ausnahme) oder Aufruf von `tuple` bzw. einer Modulfunktion mit Rückgabe-Annotation `tuple`.

## Bekannte Grenzen der Heuristik

- S5899: Basisklassen aus anderen Dateien sind nicht auflösbar und werden übersprungen (False Negative). Heute erben alle Hilfsbasen in derselben Datei.
- S5899: Sonar wertet Verwendungen über Symbole; die lokale Prüfung zählt jedes gleichnamige Attribut `self.<n>`/`cls.<n>` und jeden gleichnamigen Namen in einer Methode der Klasse. Ein gleichnamiges Attribut eines anderen Objekts kann einen Befund verdecken.
- S5899: Basen werden über den Namen aufgelöst, ohne Scope. Gibt es in der Datei eine TestCase-Klasse und eine gewöhnliche Klasse desselben Namens in verschiedenen Scopes, gilt eine Unterklasse dieses Namens als TestCase-Klasse. Abhilfe: Klassen umbenennen.
- S5899: Eine Verwendung nur auf Klassenebene (`alias = helper`) zählt lokal nicht; Sonar wertet sie als Verwendung. Abhilfe wie beim Befund.
- S5899: Eine im Klassenrumpf doppelt definierte Methode meldet die lokale Prüfung je Definition; Sonar überspringt sie, weil das Symbol dann keine Funktion ist.
- S5899: Als Fixture zählen `@pytest.fixture`-Modulfunktionen und -Methoden der Klasse unabhängig von der Reihenfolge der Definitionen.
- S7494: Tupel-Rückgaben, die Sonar aus Typeshed kennt (etwa `divmod`), kennt die lokale Prüfung nicht und meldet strenger; die Abhilfe, eine Comprehension, ist harmlos.
- S7494: Rückgabe-Annotationen zählen nur bei Modulfunktionen; Methodenaufrufe wie `self.pair(x)` mit Tupel-Annotation werden gemeldet.
- S7494: Sonar meldete `tests/skills/test_testflight_refresh.py:181` auf `669093f8` nicht, obwohl der Quellcode der Regel es verlangt; die Ursache ist unbelegt. Die Zeile wird als Comprehension geschrieben statt eine Ausnahme zu bauen.
