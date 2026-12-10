## Context

Siehe proposal.md, Abschnitt Why. Belege auf `origin/main` 3d916164 am 2026-12-10:

- `refinement-readiness.md` Z. 24 verlangt für neue sichtbare Elemente im Klärungsmodus hybrid einen visuellen Entwurf „(eigenständige HTML-Seite oder Bild, keine ASCII-Vorschau)“. Eine Vorlage nennt sie nicht. Unter `.agents/skills/apple-design/` liegt nur `SKILL.md`.
- Die Entwürfe zu #821 (`watch-821.html`, vom Nutzer am 2026-12-10 bestätigt) und #832 (`watch-832.html`, Bestätigung ausstehend) liegen nur im Scratchpad des Laufs `rwr-20261209-training-feedback`. Beide nutzen dieselben Farbtöne (`--w-bg #000` bis `--w-warn #ffd60a`, #821 zusätzlich `--z1`–`--z5`) und denselben Uhrrahmen (`.watch` 200 × 244 px, Rundung 44 px, Rand 6 px `#2c2c2e`). #821 bringt Satzpunkte, Zonenband, Steuerseite und `.btn.off`, #832 die Wertfelder (`.field`, `.focus`) und `.btn.idle`.
- `scripts/check_skill_layers.py` liest nur `*/SKILL.md`; `references/` gibt es bereits unter `graphify/`. Die Architektur zählt eigene Referenzdateien nicht als Skills.
- Chrome 155.0.8059.39 unter Linux: `--headless=new --screenshot=<png> --window-size=1400,600` auf eine 2000 px hohe Seite schreibt ein PNG mit 1400 × 600 px, nimmt also nur das Fenster auf.
- `sonar-backend.yml` analysiert das ganze Repository außer `**/Migrations/**`, `apps/**` und `docs/skill-graph.html`; die neue HTML-Datei liegt im Scope.

## Goals / Non-Goals

Goals: Ein Agent ohne frühere Scratchpads baut Uhr-Entwürfe im selben Stil wie #821 und #832 und rendert das PNG der ganzen Seite im ersten Lauf.

Non-Goals: keine Prüfung per Skript, ob ein Entwurf die Vorlage nutzt; das bleibt Sorgfalt im Refinement.

## Decisions

- **Ort `apple-design/references/watch-draft.html`.** So steht es im Issue. Der Skill `apple-design` ist für die Gestaltung zuständig, und `references/` ist der übliche Ort für Begleitdateien eines Skills. Verworfen: `docs/`, weil die Vorlage nur Agenten im Refinement dient.
- **Beispielansichten aus dem bestätigten Entwurf zu #821.** „Satz bereit“ (Ansicht 1) und „Cardio läuft“ (Ansicht 6) übernehmen Texte und Werte von dort. Der Entwurf zu #832 ist noch nicht bestätigt; seine Wertfelder stehen deshalb nur als Klassen in der Vorlage, nicht in einer Beispielansicht. Ein Kommentar sagt, dass die Beispiele nur den Stil zeigen und der Text im Issue maßgeblich ist (#840).
- **`.btn.idle` statt `.btn.off`.** Das Issue nennt `.btn.idle` (gedämpft, aus #832). Ein zweiter Name für denselben Zustand würde das Ziel „Klassen nicht neu erfinden“ verwässern.
- **Klassen über die Liste des Issues hinaus nur, wenn die Beispielansichten sie brauchen oder sie zu einem genannten Baustein gehören:** `.hero.xl` und `.hero .u` (Hauptwert), `.zrow` (Zone und Puls unter dem Band), `.lab`, `.val`, `.val.none` (Inhalt eines Wertfelds), `.pair`, `.ctrl` und `.cap` (Knöpfe nebeneinander und Steuerseite aus #821). Jede Gruppe erhält einen kurzen CSS-Kommentar, damit ein kopierender Agent sie ohne Beispielansicht versteht.
- **Verweis in der Klammer zum Entwurf.** Das Issue will nach „(eigenständige HTML-Seite oder Bild, keine ASCII-Vorschau)“ den Zusatz „; für Apple-Watch-Ansichten die Vorlage … kopieren“. Hinter der Klammer bezöge sich das folgende „und die Bestätigung des Nutzers … festhalten“ grammatisch auf die Uhr-Vorlage. Der Zusatz steht deshalb vor der schließenden Klammer: „(eigenständige HTML-Seite oder Bild, keine ASCII-Vorschau; für Apple-Watch-Ansichten die Vorlage `apple-design/references/watch-draft.html` kopieren)“. Der Pfad ist relativ zu `refinement-readiness.md` und als Code gesetzt, wie im Issue.
- **Kommentar nach `<!doctype html>`.** Vor dem Doctype stünde der Kommentar am Dateianfang, aber Prüfer, die den Doctype als erstes Element erwarten, würden ihn melden. In Zeile 2 erfüllt er denselben Zweck.
- **Platzhalter im Kommentar ohne spitze Klammern.** `--screenshot=ENTWURF.png --window-size=1400,HÖHE file:///ABSOLUTER/PFAD/ENTWURF.html` statt `<png>` und `<html>`, damit der Kommentar nicht wie auskommentiertes Markup aussieht. Dazu der Hinweis, dass eine zu große Höhe nur Seitenhintergrund anhängt.
- **Keine `<a>` für Knöpfe, keine `<b>` und `<i>`, keine Inline-Styles, kein `!important`.** Die Entwürfe nutzten `<a class="btn">` ohne `href`, `<b>` für Werte, `<i>` für Punkte und Inline-Styles; die Vorlage nutzt `<span>`, `<strong>` und Klassen, damit Sonar keine Befunde zu Links, Auszeichnungen oder Stilen meldet. Die Regel für das abgedunkelte Zonenband steht nach den Zonenfarben und gewinnt bei gleicher Spezifität durch die Reihenfolge.
- **ADDED statt MODIFIED.** Die Pflicht ist neu und bekommt nach `implement-issue` Schritt 2 eine eigene Anforderung, statt „Visueller Entwurf im hybrid-Refinement“ zu verlängern.
- **Eigene Testdatei.** #826 und #839 ändern danach dieselbe Readiness-Datei; ein eigener Test hält Konflikte klein, wie bei #840 und #846. Der Test liest die Vorlage mit `html.parser` der Standardbibliothek und prüft Farbtöne, Klassen, Beispielansichten, Selbstständigkeit und den Kommentar.

## Risks / Trade-offs

- [Die Vorlage veraltet, wenn sich die Watch-App ändert] → Sie hält nur den Stil fest; Texte und Abläufe kommen aus dem Issue und dem Code (#846). Ändert ein späterer bestätigter Entwurf den Stil, aktualisiert sein Refinement die Vorlage.
- [Chrome ändert das Screenshot-Verhalten] → Der Kommentar verlangt nur eine ausreichende Fensterhöhe; das gilt auch, falls Chrome künftig die ganze Seite aufnimmt.
- [Sonar meldet Befunde in HTML oder CSS] → Die Vorlage vermeidet die bekannten Auslöser; verbleibende Befunde behebt pr-delivery am PR.
