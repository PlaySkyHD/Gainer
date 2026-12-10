## ADDED Requirements

### Requirement: Intervall-Vorlagen in Protokoll 18

`CardioTemplate` MUST Protokoll 18 verlangen und mit `saveCardioTemplate` (Anlegen mit Basis 0 und vollständiges Ersetzen) und `deleteCardioTemplate` idempotent je Mutation synchronisieren. Pull, Registrierung und Push einer älteren App für ein Konto mit Vorlagen MUST mit `upgrade_required` enden, ohne dass offene Änderungen verloren gehen. Die App MUST den Typ erzwingbar führen, weil die Mutation den ganzen Stand trägt.

#### Scenario: App mit Protokoll 17 nach einer Vorlage
- **GIVEN** ein Gerät des Kontos mit Protokoll 18 hat „Schwelle 3×10“ gespeichert
- **WHEN** eine App mit Protokoll 17 desselben Kontos abruft, sich registriert oder eine Vorlage sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, die App behält ihre offenen Änderungen, und eine App mit Protokoll 18 erhält „Schwelle 3×10“

#### Scenario: Offline angelegt, geändert und gelöscht
- **GIVEN** die App legt offline „Schwelle 3×10“ an und ändert danach ihren Namen
- **WHEN** das Gerät wieder online ist
- **THEN** wartet genau ein Eintrag mit dem neuen Namen, der Server legt die Vorlage einmal an, und ein Löschen danach entfernt sie und schreibt eine Löschmarke in den Änderungsfeed

#### Scenario: Lokalen Stand erzwingen
- **GIVEN** die Änderung von „Schwelle 3×10“ steht wegen `stale_base_version` in der Konfliktliste
- **WHEN** der Nutzer „Lokalen Stand erzwingen“ wählt
- **THEN** sendet die App den ganzen lokalen Stand auf die aktuelle Server-Version

### Requirement: Intervall-Vorlagen zusammenführen

Für Intervall-Vorlagen MUST die App fremde Änderungen je Feld zusammenführen: `name` je Feld, `phases` als ein Wert, weil Phasen keine IDs haben. Ändern beide Seiten dasselbe Feld verschieden, MUST es ein Konflikt sein. Löscht die fremde Seite eine Vorlage mit wartender eigener Änderung, MUST es ein sichtbarer Konflikt sein; nichts geht still verloren.

#### Scenario: Name und Phasen von verschiedenen Seiten
- **GIVEN** der Assistent benennt „Schwelle“ in „Schwelle 3×10“ um, während das Telefon offline ihre Phasen ändert
- **WHEN** das Telefon synchronisiert
- **THEN** stehen der neue Name und die neuen Phasen ohne Konflikt auf dem Server und in der App

#### Scenario: Beide ändern den Namen
- **GIVEN** der Assistent benennt „Schwelle“ in „Schwelle A“ um, das Telefon offline in „Schwelle B“
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint „Schwelle B“ in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Fremdes Löschen gegen eigene Änderung
- **GIVEN** der Assistent löscht „Schwelle“, während das Telefon offline ihre Phasen ändert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint „Schwelle“ in der Konfliktliste, und die geänderten Phasen bleiben lokal erhalten, bis der Nutzer entscheidet
