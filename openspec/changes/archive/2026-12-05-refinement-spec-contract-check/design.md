# Design

## Kontext

`refine-issue` ist der L2-Baustein, den `refinement` (schreibend) und `deliver-issue`/`implement-issue` (Readiness-Preflight) nutzen. Der Absatz „Prüfe den Vorschlag gegen den aktuellen Zielstand …“ verlangt bereits Produzenten, Aufrufer, Verträge, Tests und `git grep`-Existenznachweise, nennt die Hauptspecs aber nicht.

## Entscheidungen

- **Ort:** Die Regel steht einmal im vorhandenen L2-Skill, nach „Fehlen sie …“ (das Pronomen bleibt auf Typen/Member/Pfade bezogen) und vor „Bei Bugs …“. Keine neue Skill-Kante, keine Kopie in Delivery-Skills.
- **Umfang der Suche:** proportional zu den fachlich geänderten Aussagen, mit Synonymen und Pfaden; Treffer im Zusammenhang lesen, damit alte Szenarionamen, negierte Aussagen oder unveränderte Themen keine Scheinwidersprüche erzeugen.
- **Konfliktbehandlung:** Konflikte werden im Issue als Änderungsauftrag dokumentiert (Capability, Anforderung, nötige Änderung, betroffene Szenarien), nicht im Refinement in Specs behoben. Eine bestehende Spec deutet eine bestätigte Nutzerentscheidung nicht um; fehlt die Entscheidung, gilt der bestehende Blockade-Vertrag.
- **Spec-Form:** Die bestehende Anforderung wird per MODIFIED um einen kurzen Satz ergänzt (Anforderungstext bleibt unter 500 Zeichen); die Details stehen in vier neuen Szenarien, die bestehenden vier Szenarien bleiben unverändert.
- **Verworfen:** eigenes Suchskript (Treffer brauchen fachliche Bewertung); Prüfung im Delivery-Preflight (würde Exploration nach Delivery verlagern).

## Prüfung

Semantisches Regelreview mit vier Fällen:

1. Historischer Backup-Konflikt (#637 auf `68acde19`): `git grep -n -E 'Höchstfrist|/datenschutz' 68acde19 -- openspec/specs` findet in `ios-app` beide Anforderungen; die gedachte Übergabe nimmt `ios-app` mit beiden Anforderungen und dem Szenario „Speicherdauer ohne Höchstfrist“ auf.
2. Derselbe Konflikt auf aktuellem main: Die Anforderungen beschreiben „bis zu 12 Monate“; kein offener Widerspruch, Ergebnis als geprüft festgehalten.
3. Reine Formulierung ohne Vertragsänderung: keine erfundene Spec-Änderung.
4. Materieller Konflikt ohne bestätigte Entscheidung: nicht ready (agentic: `blocked-needs-refinement` mit konkreter Frage).
