# Design

## Kontext

`@fission-ai/openspec` 2.3.0 pinnt `skills` 1.9.0; `skills` (auch 1.10.1) verlangt `tar@^7.5.22`. Die Dependabot-Warnungen nennen 8.0.0 und 8.0.2 als erste behobene Versionen.

## Entscheidungen

- npm-`overrides` `tar: ^8.0.2` in `tools/openspec/package.json` (Nutzerentscheidung in #629). `npm ci --ignore-scripts` in `openspec.yml` übernimmt die Auflösung aus dem Lock.
- Begründung im Feld `description`, weil JSON keine Kommentare kennt.
- Verträglichkeit belegt: `skills` nutzt nur `tar.x({ strict, filter, … })` in `extractTar`; ein Probelauf mit tar 8.1.2 entpackte ein Archiv korrekt, `openspec validate --specs --strict` bestand 23/23, `npm audit` meldete 0 Lücken.
- Test liest das Lock mit `json` aus der Standardbibliothek und vergleicht die Version numerisch; keine neue Dependency.
- Verworfen: Warnungen als „vulnerable code not used“ schließen; abwarten auf ein `skills`-Update.

## Risiken

- Ein späteres OpenSpec-Update kann den Override überflüssig machen; dann zeigt der Test weiter grün, und der Override lässt sich bei Gelegenheit entfernen.
