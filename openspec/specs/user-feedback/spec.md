# user-feedback Specification

## Purpose

Feedback der Nutzer an den Betrieb: Senden aus der App und über MCP mit Rate-Limit, private Speicherung, Sichtung durch Admins mit E-Mail des Absenders, Übernahme nach GitHub ohne persönliche Angaben und Löschfristen.

## Requirements

### Requirement: Feedback senden

Ein angemeldetes Konto SHALL Feedback mit Art (`bug`, `wish`, `question`), optionalem Bereich (höchstens 100 Zeichen) und Text (1–2000 Zeichen nach Trim) aus der App über `POST /api/v1/feedback` und über MCP senden können. Der Nutzer MUST aus der Sitzung stammen. Der Eintrag SHALL Quelle (`app` oder `mcp`), Client (App-Version oder Name der verbundenen App) und Status `new` erhalten. Ohne Gesundheits-Einwilligung MUST die API mit `403 health_consent_required` antworten.

#### Scenario: Fehler aus der App melden
- **GIVEN** ein angemeldetes Konto mit Gesundheits-Einwilligung
- **WHEN** die App Art `bug`, Bereich „Training“, einen Text und die Version „1.4.0 (212)“ sendet
- **THEN** antwortet die API mit `201` und einer Id und speichert den Eintrag mit Quelle `app`, Client „1.4.0 (212)“ und Status `new`

#### Scenario: Ungültiger Text
- **GIVEN** ein angemeldetes Konto
- **WHEN** es einen Text nur aus Leerzeichen oder mit 2001 Zeichen sendet
- **THEN** antwortet die API mit `400` und speichert nichts

#### Scenario: Ohne Gesundheits-Einwilligung
- **GIVEN** ein Konto ohne Gesundheits-Einwilligung
- **WHEN** es Feedback über die App oder MCP sendet
- **THEN** antwortet die API mit `403 health_consent_required` und speichert nichts

### Requirement: Rate-Limit für Feedback

Das System MUST je Konto höchstens 10 Feedback-Einträge in gleitenden 24 Stunden speichern, für App und MCP gemeinsam. Ein weiterer Eintrag MUST in der App-API `429` und über MCP einen Tool-Fehler ergeben und nichts speichern. Andere Konten SHALL davon nicht betroffen sein.

#### Scenario: Elftes Feedback
- **GIVEN** ein Konto hat in den letzten 24 Stunden 6 Einträge aus der App und 4 über MCP gesendet
- **WHEN** es ein weiteres Feedback aus der App sendet
- **THEN** antwortet die API mit `429`, es bleiben 10 Einträge, und ein anderes Konto kann weiterhin senden

### Requirement: Feedback-Sichtung durch Admins

Admins (`AccountOperator`) SHALL Feedback aller Konten mit E-Mail des Absenders sehen: Liste nach Status (`new`, `seen`, `done`), neueste zuerst, mit Anzahl `new` und Vorschau von 200 Zeichen, und Detail mit vollem Text. Das Detail MUST `new` auf `seen` setzen. Status `adopted` oder `discarded` SHALL nur aus `new` oder `seen` gesetzt werden; sonst `409`, unbekannte Id `404`. Endpunkte MUST App-Token und aktive Admin-Rolle aus der Datenbank verlangen.

#### Scenario: Admin öffnet und verwirft Feedback
- **GIVEN** zwei Konten haben je ein neues Feedback gesendet
- **WHEN** ein Admin die Liste `new` lädt, ein Feedback öffnet und es auf `discarded` setzt
- **THEN** enthält die Liste beide Einträge mit E-Mail, das geöffnete steht danach auf `seen` und dann auf `discarded`
- **AND** ein weiterer Statuswechsel dieses Eintrags ergibt `409`

#### Scenario: Kein Admin
- **GIVEN** ein Konto ohne Admin-Rolle, ein Connector-Token eines Admins und ein Admin, dessen Rolle in der Datenbank entzogen wurde
- **WHEN** sie die Feedback-Liste abrufen
- **THEN** erhalten sie `403` beziehungsweise `401` und keine Daten

### Requirement: Löschfristen für Feedback

Ein täglicher Dienst SHALL `adopted` und `discarded` 30 Tage nach der Statusänderung und jedes Feedback spätestens 180 Tage nach dem Eingang löschen. Mit dem Konto MUST sein Feedback gelöscht werden.

#### Scenario: Bereinigung
- **GIVEN** Einträge `discarded` vor 31 Tagen, `adopted` vor 29 Tagen, `new` vor 181 Tagen und `seen` vor 179 Tagen
- **WHEN** die Bereinigung läuft
- **THEN** sind der `discarded`- und der `new`-Eintrag gelöscht und die anderen beiden bleiben

#### Scenario: Höchstfrist auch nach Übernahme
- **GIVEN** ein Eintrag ging vor 181 Tagen ein und wurde gestern übernommen
- **WHEN** die Bereinigung läuft
- **THEN** ist er gelöscht

#### Scenario: Kontolöschung
- **GIVEN** ein Konto hat Feedback gesendet
- **WHEN** das Konto gelöscht wird
- **THEN** existiert kein Feedback des Kontos mehr

### Requirement: Feedback-Formular in der App

Die App SHALL unter „Mehr → Info“ die Zeile „Feedback senden“ anbieten. Das Formular hat Art (Fehler, Wunsch, Frage), optionalen Bereich, eine Beschreibung mit Zähler bis 2000 Zeichen und Diktat wie bei „Mahlzeit schätzen“. „Senden“ MUST ohne Art oder Text deaktiviert sein, während des Sendens gesperrt sein und eine laufende Aufnahme zuerst beenden. Bei Offline, Fehler oder `429` MUST der Text erhalten bleiben und ein Hinweis erscheinen; Erfolg zeigt „Danke, Feedback gesendet“.

#### Scenario: Diktiertes Feedback senden
- **GIVEN** der Nutzer hat „Fehler“ gewählt und diktiert die Beschreibung
- **WHEN** er während der Aufnahme auf „Senden“ tippt
- **THEN** endet die Aufnahme, der endgültige Text wird mit der App-Version gesendet und die App zeigt „Danke, Feedback gesendet“

#### Scenario: Senden scheitert
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer zweimal schnell auf „Senden“ tippt
- **THEN** geht höchstens ein Aufruf hinaus, ein Hinweis erscheint und der Text bleibt stehen

### Requirement: Admin-Ansicht mit kg/kcal-Markierung und GitHub-Link

Die Kontoverwaltung SHALL eine Zeile „Feedback“ mit der Zahl neuer Einträge, eine Liste mit Status-Segmenten und ein Detail zeigen. Zahlen mit Einheit (kg, g, kcal, kJ, lb, lbs, bpm, ml, l, %) MUST in der Vorschau ein Badge „kg/kcal“ in der Liste und im Text eine Markierung im Detail auslösen. „Als GitHub-Issue übernehmen“ SHALL eine GitHub-URL ohne E-Mail, Konto-Id, Feedback-Id und Eingangszeit mit Label nach Art öffnen und `adopted` setzen; „Verwerfen“ setzt nach Rückfrage `discarded`.

#### Scenario: Gesundheitswerte im Text
- **GIVEN** ein Feedback mit dem Text „Nach 82 kg und 2400 kcal stürzt die App ab“
- **WHEN** der Admin Liste und Detail öffnet
- **THEN** zeigt die Zeile das Badge „kg/kcal“ und das Detail markiert „82 kg“ und „2400 kcal“
- **AND** ein Text ohne solche Werte zeigt weder Badge noch Markierung

#### Scenario: Als GitHub-Issue übernehmen
- **GIVEN** ein Feedback der Art „Wunsch“ im Status `seen`
- **WHEN** der Admin „Als GitHub-Issue übernehmen“ tippt
- **THEN** öffnet sich `github.com/PlaySkyHD/Gainer/issues/new` mit Titel „[Feedback] …“, Label `enhancement` und einem Body ohne E-Mail, Konto-Id, Feedback-Id und Eingangszeit
- **AND** der Status wird `adopted`
