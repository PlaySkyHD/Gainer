# Design

## Auslieferung der Skills

`WithSkillsFromSubdirectories` (ModelContextProtocol.Extensions.Skills 2.4.0) sammelt jede Datei eines Skill-Ordners rekursiv, berechnet Digest und Größe und liefert sie als Ressource unter `skill://<name>/<pfad>` aus. Symlinks lehnt es ab. Daraus folgt:

- `SKILL.md` bleibt schlank (Regelkern, Tool-Nutzung, Sicherheit, Tabelle „welche Referenz für welche Frage“), Details liegen in `references/*.md` (progressive disclosure).
- Im Skill-Ordner liegt nichts, was nicht an Assistenten gehen soll. Testfälle liegen deshalb unter `tests/mcp-skill-evals/`.
- Der YAML-Leser des SDK lehnt `: ` in ungequoteten Werten ab; Beschreibungen stehen in Anführungszeichen.
- `ConnectorFlowTests` liest jede Datei jedes Skills über `resources/read`, prüft Digest, dass `SKILL.md` jede Referenz nennt, und dass jedes genannte Tool existiert.

## Aufteilung der Skills

Die Beschreibungen liegen bei jedem Client immer im Kontext und entscheiden, welcher Skill geladen wird. Ein Skill pro Frage-Typ hält sie kurz und überschneidungsfrei; ein großer Skill müsste alles in eine Beschreibung pressen und lüde bei jeder Frage tausende Zeilen.

| Skill | Frage des Nutzers | Warum eigener Skill |
|---|---|---|
| `training-program-design` | Wie sieht gutes Training aus? (Split, Volumen, Wiederholungen, RIR, Pausen, Übungswahl) | Statische Gestaltung eines Programms |
| `training-progression-recovery` | Wie geht es über Wochen weiter? (Progression, Plateau, Deload, Erholung, Wiedereinstieg, Ausdauer, Rekomposition) | Zeitlicher Verlauf, eigene Evidenzlage (Periodisierung, Detraining, Interferenz) |
| `nutrition-energy-macros` | Wie viel essen? (Bedarf, Tempo, Protein-Menge, Makros, Sicherheit) | Kern der Ernährung, eng an Gainer-Daten und Rechner |
| `protein-quality-and-diets` | Ist diese Quelle gut genug? (DIAAS, Leucin, pflanzlich, Ernährungsformen) | Eigene Fachsprache, eigene Quellen, betrifft nur Teil der Nutzer |
| `supplement-evidence` | Bringt Produkt X etwas? | Sehr umfangreich (über 30 Produkte), wichtigste Fähigkeit ist begründetes Nein |
| `salt-and-hydration` | Salz, Elektrolyte, Trinken, Sprünge auf der Waage | Eigener Bericht-Teil, Waage-Erklärung gehört zu Wasser und Salz |
| `training-plan-builder` | Erstell mir einen Plan | Ablauf (Interview, Vorschlag, Zustimmung, Schreiben), nutzt die Trainings-Skills |
| `personal-goal` | Setz mir ein Ziel | Ablauf über Training und Ernährung, Visualisierung, Konfiguration der App |

Wasser hat genau ein Zuhause (`salt-and-hydration`), ebenso Protein-Menge (`nutrition-energy-macros`) gegenüber Protein-Qualität (`protein-quality-and-diets`). Jede Beschreibung nennt, wofür sie nicht gilt und welcher Skill dann passt.

## Evidenzregeln

Die Inhalte stammen aus dem Evidenzbericht und den Recherche-Notizen (außerhalb des Repos); der Server hängt zur Laufzeit nicht davon ab. Es gelten die Vorbehalte des Berichts: keine zurückgezogenen Studien als Beleg (Barbalho 2019 und 2020), Zahlen nur aus Preprints (Pelland-Stufen, Remmert 2025 „~11 Sätze pro Einheit“) nur als Richtung, korrigierte Zitate, Finanzierung durch Hersteller genannt, „Ableitung“ für Schlüsse der Rechercheure. Hauptreferenz für die Programmgestaltung ist das ACSM-Positionspapier 2026 (Currier et al., doi 10.1249/mss.0000000000003897). Jede DOI in den Skills steht so im Bericht oder in den Notizen (maschinell geprüft).

## Nutzergedächtnis

Entworfen nach `codebase-design` als tiefes Modul: kleine Schnittstelle, viel Verhalten dahinter.

- **Schnittstelle** `IUserMemory` mit drei Methoden: `ListAsync(category?)`, `SaveAsync(category, text, id?, baseVersion?)`, `DeleteAsync(id, baseVersion)`. Dazu gehören die Invarianten (Nutzer aus der Sitzung, Normalisierung, keine doppelten Texte, höchstens 100 Einträge zu 300 Zeichen, Versionsprüfung, `reviewDue`) und die Fehlercodes von `UserMemoryException`.
- **Hinter der Schnittstelle**: Normalisierung, Duplikat-Schlüssel, Grenze pro Nutzer unter einer Advisory-Sperre je Nutzer, Versionsvergleich, Prüffälligkeit nach Kategorie und Alter (`TimeProvider`), Nutzerisolation über den Query-Filter.
- **Seam**: ein Adapter (`UserMemoryStore`, Postgres). Kein zweiter Adapter, also keine Fake-Implementierung; Tests laufen über die Schnittstelle gegen Postgres.
- **Aufrufer**: die MCP-Tools (dünn: Kategorie parsen, Bestätigung, Ergebnis formen) und der Datenexport.
- **Kategorien** folgen der Tabelle „speichern / periodisch prüfen / jedes Mal fragen“ aus dem Bericht: `health`, `equipment`, `availability`, `experience`, `exercisePreference`, `sport`, `nutrition`, `supplements`, `goal`, `observation`, `other`. Veränderliche Kategorien (`availability`, `experience`, `supplements`, `goal`, `observation`) werden nach zwölf Wochen prüffällig (oberes Ende der 4 bis 12 Wochen). Zustände (Schmerz heute, Schlaf diese Woche) werden nicht gespeichert, sondern jedes Mal erfragt; das steht in den Skills und in der Tool-Beschreibung.
- **Bestätigung** wie bei allen Schreib-Tools: Neues ohne, Ersetzen und Löschen mit Token, gebunden an Eintrag und Version.
- **Nicht im Sync-Feed**: kein Protokollwechsel, keine Kollision mit PR #436 (Profil, Protokoll 8). Alter, Geschlecht und Größe liefert künftig das Profil aus #436; das Gedächtnis speichert sie nicht.
- **Export und Löschung**: eigener Abschnitt `userMemories` im Export (Schemaversion bleibt 1, Feld optional), Fremdschlüssel auf `identity.users` mit Cascade. Eine Kontolöschung in der App gibt es noch nicht; wer den Nutzer löscht, löscht das Gedächtnis mit.
- **Keine App-Ansicht in diesem Change.** Die Einträge sind über jeden Assistenten (lesen, ändern, löschen) und den Datenexport sichtbar. Eine Ansicht unter „Mehr“ wäre ein eigener App-Change mit Endpunkt, Sync-Frage und UI-Tests.

## Ausgabeschema

Das SDK erzeugt das Ausgabeschema aus den Ergebnis-Records und führt jede Eigenschaft als Pflicht; `McpJsonUtilities.DefaultOptions` ließ `null` weg. `ToolJson` setzt jetzt `DefaultIgnoreCondition = Never`. Das Schema erlaubt `null` bereits für nullable Eigenschaften. Ein Test ruft jedes lesende Tool ohne Pflichtargumente für ein Konto ohne Gewicht und Zieldatum auf und prüft das Ergebnis gegen das Schema; ohne den Fix fehlten in `get_overview` zwölf Pflichtfelder.

## Bedarfsrechner (#410)

Der Rechner `kcal-calc-v1` ist noch nicht auf `main` (PR #434), ein MCP-Tool dafür auch nicht (#417). Der Ernährungs-Skill nutzt deshalb die Rechnung der App: gespeicherte Ziele mit `origin: Calculated` und `derivation` aus `get_nutrition_targets`, sonst den Verweis auf den Rechner in der App. Eigene Formeln gibt der Skill nicht vor; er prüft die Rechnernummern gegen die Evidenz und korrigiert nach 2 bis 4 Wochen über geloggte Aufnahme und Gewichtstrend. Die Widersprüche zwischen Rechner und Bericht stehen im PR.

## Abwägungen

- `fitness-data-principles` verbot bisher jede eigene Zahl für Ernährungsziele. Für den Ziel-Skill gilt jetzt: Vorschlag auf Wunsch, gekennzeichnet und hergeleitet, gespeichert nur nach ausdrücklicher Annahme.
- `set_body_goal` kennt nur ein Zieldatum. Der Ziel-Skill lässt es leer und hält die Spanne im Gedächtnis; nur auf Wunsch speichert er den späten Rand der Spanne.
