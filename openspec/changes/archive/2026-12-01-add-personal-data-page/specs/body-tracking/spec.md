## MODIFIED Requirements

### Requirement: Persönliche Daten

Jeder Nutzer SHALL höchstens ein synchronisiertes Profil mit Geburtsdatum, Größe (100 bis 250 cm, höchstens eine Nachkommastelle), Geschlecht für die Formeln (männlich oder weiblich), maximaler Herzfrequenz (100 bis 250 bpm), Ruhepuls (30 bis 120 bpm) und Gewichtseinheit (kg oder lb) haben. Jedes Feld MUST leer sein dürfen; ein Geburtsdatum MUST zwischen dem 01.01.1900 und heute in UTC+14 liegen. App und Server MUST Werte außerhalb der Grenzen ablehnen; die App prüft nur geänderte Felder.

#### Scenario: Anlegen, ändern und teilweise leeren
- **GIVEN** Nutzer A hat noch kein Profil
- **WHEN** er Größe 180,5 cm und Geschlecht weiblich speichert, danach die Größe auf 181 cm ändert und den Ruhepuls leert
- **THEN** hat das Profil 181 cm, weiblich und keinen Ruhepuls, die übrigen Felder sind unverändert
- **AND** sein zweites Gerät zeigt nach dem Sync dieselben Werte

#### Scenario: Ungültige Werte
- **WHEN** die App oder der Server eine Größe von 99 oder 251 cm, ein Geburtsdatum in der Zukunft, eine maximale Herzfrequenz von 99 oder 251 bpm oder einen Ruhepuls von 29 oder 121 bpm speichern soll
- **THEN** wird nichts gespeichert und das Feld als ungültig gemeldet

#### Scenario: Fehlende Pflichtangaben
- **GIVEN** das Profil hat nur die Größe
- **WHEN** die App die fehlenden Angaben für den Kalorienrechner bestimmt
- **THEN** sind es Geburtsdatum und Geschlecht

#### Scenario: Fehlende Pflichtangaben auf der Seite
- **GIVEN** das Profil hat nur die Größe 180,5 cm
- **WHEN** der Nutzer „Persönliche Daten“ öffnet
- **THEN** zeigt die Größe „180,5 cm“, Geburtsdatum und Geschlecht zeigen „Fehlt“ in Akzentfarbe

## ADDED Requirements

### Requirement: Seite Persönliche Daten

Die App SHALL alle Angaben über die Person auf der Seite „Persönliche Daten“ zeigen, erreichbar unter Mehr über die Konto-Karte und die Gruppe „Über dich“: Geburtsdatum mit Alter, Größe, Geschlecht, maximale Herzfrequenz (ohne Eintrag die Schätzung aus dem Alter), Ruhepuls und Gewichtseinheit. Jede Änderung MUST sofort im Profil gespeichert werden, offline lokal. Ziele und Geräte-Einstellungen MUST NOT auf der Seite stehen.

#### Scenario: Anzeige mit Alter
- **GIVEN** das Geburtsdatum ist der 14.03.1998, heute ist der 30.11.2026
- **WHEN** der Nutzer die Seite öffnet
- **THEN** steht beim Geburtsdatum „14.03.1998 · 28 Jahre“

#### Scenario: Schätzwert ohne Max-HF
- **GIVEN** der Nutzer ist 23 Jahre alt und hat keine maximale Herzfrequenz eingetragen
- **WHEN** er die Seite öffnet
- **THEN** steht bei der maximalen Herzfrequenz „geschätzt 192 bpm (aus dem Alter)“

#### Scenario: Erreichbar unter Mehr
- **GIVEN** dem Profil fehlen Pflichtangaben
- **WHEN** der Nutzer Mehr öffnet
- **THEN** zeigt die Zeile „Persönliche Daten“ in „Über dich“ einen roten Punkt und „Angaben fehlen“, und Zeile wie Konto-Karte öffnen die Seite

### Requirement: Hinweis bei fehlenden persönlichen Daten

Fehlen einem bestätigten Profilstand Pflichtangaben, SHALL die App die Seite einmal je Konto von selbst als Vollbild mit „Später“ öffnen, nie während eines Trainings, einer Cardio-Einheit oder eines anderen Vollbilds, dann beim nächsten Wechsel zur Übersicht. Danach MUST die Übersicht oben eine einzeilige Karte mit den fehlenden Feldern zeigen. Ein unbekannter Profilstand MUST keine fehlenden Angaben melden.

#### Scenario: Einmal nach der Anmeldung
- **GIVEN** ein Konto mit leerem Profil, der Pull ist abgeschlossen
- **WHEN** die Übersicht erscheint und der Nutzer „Später“ tippt
- **THEN** öffnet sich die Seite genau einmal, und die Übersicht zeigt „Persönliche Daten fehlen: Geburtsdatum, Größe, Geschlecht“

#### Scenario: Training läuft
- **GIVEN** ein Training ist aktiv und Pflichtangaben fehlen
- **WHEN** die App startet
- **THEN** öffnet sich die Seite erst, wenn das Training endet und die Übersicht sichtbar ist

#### Scenario: Alles eingetragen
- **GIVEN** die Übersicht zeigt die Hinweiskarte
- **WHEN** der Nutzer das letzte fehlende Pflichtfeld speichert
- **THEN** verschwinden Karte und roter Punkt sofort

#### Scenario: Offline-Start ohne Profil
- **GIVEN** das Gerät startet offline und kennt noch keinen Profilstand
- **WHEN** die Übersicht erscheint
- **THEN** erscheinen weder Seite noch Karte

### Requirement: Übernahme lokaler persönlicher Daten

Die App SHALL lokal gespeicherte Max-HF, Ruhepuls und eine gewählte Einheit lbs einmal je Konto nur per Übernahme (`fillMissingOnly`) ins Profil schreiben, nie Standardwerte oder das Alter; das Alter MUST nur als Hinweis erscheinen. Abgeschlossen ist sie erst nach Verarbeitung durch den Server; bis dahin gelten die lokalen Werte als Rückfall, danach nicht mehr. Abbruch und Neustart MUST fortsetzen, ohne doppelte Übernahme.

#### Scenario: Werte erscheinen auf einem zweiten Gerät
- **GIVEN** lokal Max-HF 190, Ruhepuls 55 und Einheit lbs, das Profil ist leer
- **WHEN** das Gerät synchronisiert und danach ein zweites Gerät
- **THEN** zeigt das zweite Gerät 190 bpm, 55 bpm und lbs

#### Scenario: Profilwert hat Vorrang
- **GIVEN** das Profil hat schon Max-HF 180, lokal stehen 190
- **WHEN** die Übernahme läuft
- **THEN** bleibt 180

#### Scenario: Altes Alter
- **GIVEN** in Cardio war Alter 34 gespeichert, heute ist 2026
- **WHEN** der Nutzer die Seite öffnet und das Geburtsdatum wählt
- **THEN** steht „In Cardio war Alter 34 hinterlegt“, der Datumswähler startet beim 01.01.1992, und kein Geburtsdatum wird automatisch gesetzt

#### Scenario: Erster Start offline
- **GIVEN** lokal Max-HF 190 und keine Verbindung
- **WHEN** die App startet und später wieder online ist
- **THEN** wartet die Übernahme bis zur Serverbestätigung, Cardio nutzt bis dahin 190, und danach ist sie abgeschlossen

#### Scenario: Kontowechsel mit wartender Übernahme
- **GIVEN** die Übernahme von Konto A wartet auf den Server
- **WHEN** sich Konto B anmeldet
- **THEN** bleibt der Auftrag bei Konto A, und Konto B übernimmt keine Werte von A
