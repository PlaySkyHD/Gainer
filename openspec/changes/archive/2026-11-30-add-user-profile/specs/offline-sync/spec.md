## MODIFIED Requirements

### Requirement: Neue Ressourcen nur für Apps, die sie kennen

Jeder Ressourcentyp SHALL ein Mindestprotokoll haben. Ein Pull ohne `protocolVersion` MUST als Protokoll 3 gelten. Der Server DARF einem Client keine Änderung eines Typs liefern, den dessen Protokoll nicht kennt, und MUST davor anhalten. Ist davor nichts zu liefern oder registriert sich ein solcher Client bei einem Konto mit solchen Änderungen, MUST er mit `upgrade_required` antworten. Das Nutzerprofil (`UserProfile`) MUST Protokoll 8 verlangen.

#### Scenario: Alte App nach dem ersten Wasser

- **GIVEN** ein Gerät des Kontos hat Wasser erfasst und ein zweites Gerät hat eine App mit Protokoll 3
- **WHEN** das zweite Gerät synchronisiert
- **THEN** antwortet die Registrierung mit `upgrade_required`, die App zeigt „Aktualisiere die App, um die Synchronisierung fortzusetzen.“ und behält ihre offenen Änderungen

#### Scenario: Pull ohne Protokollangabe

- **GIVEN** der Feed enthält eine Check-in-Änderung und danach eine Wasser-Änderung
- **WHEN** ein Client ohne `protocolVersion` abruft
- **THEN** erhält er die Check-in-Änderung mit Protokoll 3 in der Antwort, und der nächste Abruf ab diesem Cursor endet mit `upgrade_required`

#### Scenario: Neue App

- **GIVEN** derselbe Feed
- **WHEN** eine App mit Protokoll 4 abruft
- **THEN** erhält sie beide Änderungen und die Antwort meldet Protokoll 4

#### Scenario: App mit Protokoll 7 nach dem ersten Profil

- **GIVEN** ein Gerät des Kontos mit Protokoll 8 hat das Profil gespeichert
- **WHEN** eine App mit Protokoll 7 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 8 erhält das Profil

### Requirement: Ein wartender Stand je Ressource

Lokale Änderungen SHALL den noch nicht gesendeten Eintrag derselben Ressource ersetzen, sodass höchstens ein wartender Eintrag mit dem neuesten Stand übertragen wird. Bereits gesendete Einträge MUST unverändert bleiben. Änderungen des Nutzerprofils MUST einzeln warten, weil jede ihre ausdrücklich geänderten Felder oder den Übernahmemodus trägt.

#### Scenario: Offline begonnen und beendet
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer ein Training startet, Sätze einträgt und es beendet
- **THEN** wartet genau ein Eintrag „Training anlegen“ mit dem beendeten Training

#### Scenario: Angelegt und gelöscht
- **GIVEN** ein lokal angelegtes, noch nicht gesendetes Training
- **WHEN** der Nutzer es löscht
- **THEN** wartet für dieses Training kein Eintrag mehr

#### Scenario: Zwei Profiländerungen
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer erst die Größe und danach den Ruhepuls im Profil ändert
- **THEN** warten zwei Einträge, der erste nur mit der Größe, der zweite nur mit dem Ruhepuls

### Requirement: Lokalen Stand erzwingen

Für einen Sync-Konflikt SHALL der Nutzer den aktuellen lokalen Stand der Ressource erzwingen können. Die App MUST alle wartenden Änderungen dieser Ressource durch eine Änderung ersetzen, die den lokalen Stand überträgt, und MUST Server-Löschungen nicht wiederbeleben. Für das Nutzerprofil MUST die App das Erzwingen nicht anbieten, weil es aus einer Übernahme oder einer Änderung einzelner Felder eine Speicherung aller Felder machte; „Serverstand nutzen“ und „Erneut senden“ bleiben.

#### Scenario: Altes aktives Training
- **GIVEN** ein Konflikt „active_workout_exists“ für ein Training, das lokal inzwischen beendet ist und auf dem Server nicht existiert
- **WHEN** der Nutzer „Lokalen Stand erzwingen“ wählt und bestätigt
- **THEN** sendet die App das beendete Training als Neuanlage und der Konflikt verschwindet nach erfolgreichem Sync

#### Scenario: Lokal gelöscht und nie auf dem Server
- **GIVEN** ein Konflikt für ein Training, das lokal gelöscht ist und auf dem Server nie existierte
- **WHEN** der Nutzer den lokalen Stand erzwingt
- **THEN** werden Konflikt und wartende Änderungen entfernt und nichts gesendet

#### Scenario: Konflikt im Profil
- **GIVEN** ein Konflikt für eine Profiländerung
- **WHEN** die Konfliktliste ihn zeigt
- **THEN** heißt die Zeile „Persönliche Daten“, und „Lokalen Stand erzwingen“ fehlt

## ADDED Requirements

### Requirement: Profiländerungen im Sync

Abweichend von „Fremde Änderungen zusammenführen“ gilt für das Nutzerprofil: Die zusammengeführte Änderung MUST genau die Felder der ersetzten Änderungen nennen. Übernahmen ins Profil MUST nie zusammengeführt werden. Warten nur Übernahmen, MUST eine fremde Änderung ohne Konflikt den Serverstand vorrücken; die Übernahmen warten unverändert weiter, und die App zeigt den fremden Stand mit den noch füllbaren Werten.

#### Scenario: Profil von beiden Seiten
- **GIVEN** das Telefon hat offline die Größe geändert und der Assistent danach die maximale Herzfrequenz gesetzt
- **WHEN** das Telefon synchronisiert
- **THEN** wartet eine Änderung, die nur die Größe nennt, und beide Werte stehen im Profil

#### Scenario: Übernahme und fremde Änderung
- **GIVEN** auf einem Gerät, das nicht schreibt, wartet eine Übernahme mit Größe und maximaler Herzfrequenz, und ein anderes Gerät hat inzwischen die Größe gesetzt
- **WHEN** das Gerät synchronisiert
- **THEN** entsteht kein Konflikt, die App zeigt die Größe des anderen Geräts und die übernommene Herzfrequenz, und die Übernahme wartet unverändert
