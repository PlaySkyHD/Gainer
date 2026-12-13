## MODIFIED Requirements

### Requirement: Fachlich geprüfter Parent-Abschluss
Delivery SHALL nach vollständig erledigten Kind-Issues den nativen Parent erneut prüfen, auch bei bereits erledigten Issues im Wiederanlauf. complete-parent-issue SHALL als L2 nur tiefere Adapter nutzen, sämtliche Kind-Ergebnisse und eigene Parent-Kriterien belegen und Done/closed/completed nur nach frischer vollständiger Prüfung bestätigen. Geschlossene Kinder allein SHALL keine automatische Schließung bewirken.

#### Scenario: Erfüllte Übersicht
- **GIVEN** ein Parent besteht ausschließlich aus vollständig erfüllten Sub-Issues mit gemergten PRs
- **WHEN** ein autorisierter Delivery-Lauf den letzten Kind-Abschluss bestätigt
- **THEN** prüft er den Parent-Scope und alle paginierten Beziehungen, setzt Done und verifiziert closed/completed.

#### Scenario: Verbleibender Scope oder verworfenes Kind
- **GIVEN** alle Kinder sind geschlossen, aber ein Kind ist ohne Erfüllungsbeleg not-planned oder der Parent hat eine offene Abnahme
- **WHEN** der Parent-Abschluss geprüft wird
- **THEN** bleibt der Parent offen; konkrete Restkriterien werden gemeldet und keine neue Implementierung gestartet.

#### Scenario: Unvollständige Daten oder fremde Arbeit
- **GIVEN** Beziehungen sind nicht vollständig gelesen oder der Parent gehört zu fremder laufender Arbeit
- **WHEN** die Prüfung einen Abschluss erwägt
- **THEN** blockiert sie den Write, ohne eine vollständige oder leere Hierarchie anzunehmen.

#### Scenario: Wiederaufnahme und Vorfahren
- **GIVEN** ein Kind ist bereits erledigt und weitere native Parents sind erreichbar
- **WHEN** der höhere Delivery-Aufrufer die Abschlussprüfung wiederaufnimmt
- **THEN** prüft er höchstens zehn deduplizierte Vorfahren einzeln, verändert bereits geschlossene Parents nicht und stoppt beim ersten unerfüllten Parent oder Blocker; kein L2-Selbstaufruf findet statt.

#### Scenario: Verschachtelte Kinder und getrennter Abschluss
- **GIVEN** ein Kind ist vollständig geliefert, aber bei der Parent-Prüfung bleibt ein verschachteltes Sub-Issue offen oder dessen API-Seite unvollständig
- **WHEN** der Ablauf die vollständig paginierte Hierarchie mit höchstens 100 Issues einschließlich des Parents prüft
- **THEN** bleibt der Parent offen beziehungsweise blockiert; der belegte Kind-Abschluss bleibt separat erhalten und die fachliche Parent-Prüfung wird über eine eigene deduplizierte Abschluss-ID zur Retro übergeben.

#### Scenario: Read-only und begrenzte Vorfahren
- **GIVEN** die Prüfung ist read-only oder die Vorfahren-Queue erreicht zehn Parents einschließlich des ersten
- **WHEN** ein weiterer Abschluss erwogen wird
- **THEN** erfolgen keine Writes außerhalb des Auftrags und keine weiteren Vorfahren-Aufrufe; candidate, unerfüllter Scope und Blocker stoppen die Kette.

#### Scenario: Parent mit eigenem Lieferumfang
- **GIVEN** ein Parent hat eigene Akzeptanzkriterien und nimmt seine offenen Sub-Issues ausdrücklich davon aus
- **WHEN** sein eigener PR mit schließender Verknüpfung gemergt wird
- **THEN** ist der Parent closed/completed, die Kinder bleiben offen mit eigenem Status, und offene Kinder halten den Parent nicht offen.
