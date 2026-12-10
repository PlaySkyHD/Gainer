## MODIFIED Requirements

### Requirement: Watch-App während Cardio

Startet auf dem iPhone eine Cardio-Einheit mit der Uhr als Quelle, MUST die Gainer-Watch-App automatisch starten und eine Workout-Sitzung mit Live-Puls führen. Ihre Hauptseite SHALL groß die aktive Dauer, ein Zonenband 1–5 mit der Zone als Wort und dem Puls sowie unten Energie und Distanz zeigen; ihre Sitzung misst diese Werte für das iPhone. Starten nur auf der Uhr MUST NOT möglich sein. Während der Erholungsmessung MUST die Uhr weiter Puls liefern.

#### Scenario: Start auf dem iPhone
- **GIVEN** die Uhr ist als Quelle gemerkt
- **WHEN** der Nutzer auf dem iPhone eine Einheit „Laufen“ startet
- **THEN** startet die Watch-App, zeigt groß die Dauer, das Zonenband mit der Zone als Wort und den Puls, und das iPhone erhält ihre Pulswerte sowie Energie und Distanz

#### Scenario: Zone ohne Farbe erkennbar
- **GIVEN** eine laufende Einheit mit Zonen 1–5 und Puls 142 in Zone 3
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** ist das dritte Segment höher und umrandet, daneben steht „Zone 3“ und „142“, der Hintergrund bleibt schwarz, und VoiceOver liest „Zone 3, Puls 142“

#### Scenario: Kein Pulssignal
- **GIVEN** eine laufende Einheit, und die Uhr misst keinen Puls
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** bleibt das Zonenband ohne Markierung, und daneben steht „Kein Signal“

#### Scenario: Energie und Distanz auf der Uhr
- **GIVEN** eine laufende Einheit „Laufen“ mit gezählten 212 kcal und 3 420 m der Uhr
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** stehen unten „3,42 km“ und „212 kcal“; ohne Uhrwerte steht dort nur der Puls, nie eine Schätzung

### Requirement: Pause von der Uhr

Mit der Uhr als Quelle SHALL die Steuerseite der Uhr „Pause“ bzw. „Fortsetzen“ über „Beenden“ anbieten. Pausiert SHALL die Hauptseite „Pausiert“ mit Symbol, die stehende Dauer in Sekundärfarbe und „Fortsetzen“ als Hauptaktion zeigen. Pause und Fortsetzen von der Uhr MUST wie auf dem iPhone wirken; das iPhone verwirft Befehle mit fremder Session-ID oder unpassendem Zustand. Ohne erreichbares iPhone MUST beides deaktiviert sein. Der Puls der Uhr MUST in der Pause weiter ankommen.

#### Scenario: Pause auf der Uhr
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle
- **WHEN** der Nutzer auf der Steuerseite der Uhr „Pause“ tippt
- **THEN** ist die Einheit auf iPhone und Uhr pausiert, die Uhr wechselt auf die Hauptseite und zeigt „Pausiert“ mit „Fortsetzen“, und ihr Puls kommt weiter an

#### Scenario: Pause für eine andere Einheit
- **GIVEN** die Uhr sendet „Pause“ mit der Session-ID einer beendeten Einheit
- **WHEN** das iPhone den Befehl empfängt
- **THEN** bleibt die laufende Einheit unverändert

#### Scenario: iPhone nicht erreichbar
- **GIVEN** eine laufende Einheit, und das iPhone ist nicht erreichbar
- **WHEN** die Uhr die Einheit zeigt
- **THEN** ist „Pause“ deaktiviert

### Requirement: Uhr ohne iPhone beenden

Ist das iPhone nicht erreichbar, SHALL die Uhr statt der Kopfzeile „iPhone nicht erreichbar“ und den letzten bekannten Stand mit deaktivierten Aktionen zeigen. Läuft ihre Workout-Sitzung, SHALL ihre Steuerseite „Auf der Uhr beenden“ anbieten, auch in Erholung und Ruhemessung. Es MUST nur die Sitzung der Uhr beenden und ihr Workout verwerfen; Einheit, Training oder Messung auf dem iPhone MUST unverändert bleiben. Ist das iPhone erreichbar, MUST die Uhr diese Aktion nicht zeigen.

#### Scenario: iPhone nicht erreichbar
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle, und das iPhone ist nicht erreichbar
- **WHEN** der Nutzer auf der Steuerseite der Uhr „Auf der Uhr beenden“ tippt
- **THEN** endet die Workout-Sitzung der Uhr ohne Workout in Apple Health, und die Einheit auf dem iPhone läuft weiter

#### Scenario: iPhone erreichbar
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle, und das iPhone ist erreichbar
- **WHEN** die Uhr die Einheit zeigt
- **THEN** bietet ihre Steuerseite „Pause“ und „Beenden“ an, nicht „Auf der Uhr beenden“

#### Scenario: Statuszeile ohne iPhone
- **GIVEN** ein aktives Training auf der Uhr mit offenem Satz, und das iPhone wird unerreichbar
- **WHEN** die Uhr den Zustand zeigt
- **THEN** steht oben „iPhone nicht erreichbar“, Übung und Satz bleiben sichtbar, und „Satz erledigt“ ist deaktiviert

## ADDED Requirements

### Requirement: Aufbau der Watch-App

Bei laufender Einheit SHALL die Watch-App zwei Seiten zeigen: rechts die Hauptseite, mit der sie öffnet, links die Steuerseite mit seltenen Aktionen; ohne solche Aktionen nur die Hauptseite. Bei neuer Session-ID oder neuem Zustandstyp und nach jeder Aktion der Steuerseite MUST sie auf die Hauptseite wechseln. Die Hauptseite zeigt Titel, groß die Hauptinfo, höchstens eine Hauptaktion und unten die Fußzeile; in Bedienungshilfen-Schriftgrößen darf sie scrollen.

#### Scenario: Öffnen auf der Hauptseite
- **GIVEN** die Uhr zeigt die Steuerseite einer Cardio-Einheit
- **WHEN** der Nutzer die Einheit am iPhone beendet und die Erholung beginnt
- **THEN** zeigt die Uhr die Hauptseite der Erholung

#### Scenario: Große Schrift
- **GIVEN** die größte Bedienungshilfen-Schriftgröße auf der Uhr
- **WHEN** die Uhr „Satz bereit“ zeigt
- **THEN** lässt sich die Hauptseite scrollen, und Hauptwert und „Satz erledigt“ sind vollständig erreichbar, ohne abgeschnitten zu sein

#### Scenario: Leerlauf unverändert
- **GIVEN** auf dem iPhone läuft keine Einheit
- **WHEN** die Uhr-App geöffnet wird
- **THEN** zeigt sie wie bisher „Gainer“ mit dem Hinweis zum Start auf dem iPhone, ohne Steuerseite

### Requirement: Abgedunkelte Uhr

Bei abgedunkeltem Display MUST die Uhr Hauptwert und Fußzeile gedimmt zeigen, ohne Knöpfe, Seitenpunkte und Farbflächen; das Zonenband steht nur als Kontur, das Wort der Zone bleibt. Text MUST auf schwarzem Grund lesbar bleiben; einen zonenfarbigen Hintergrund gibt es in keinem Zustand.

#### Scenario: Handgelenk gesenkt in Cardio
- **GIVEN** eine laufende Einheit in Zone 3
- **WHEN** der Nutzer das Handgelenk senkt und das Display abdunkelt
- **THEN** zeigt die Uhr Dauer, Zonenband als Kontur, „Zone 3“ und die Fußzeile gedimmt, ohne Knöpfe und Seitenpunkte

### Requirement: Erholung und Ruhemessung auf der Uhr

In der Erholung SHALL die Hauptseite groß den Puls und „Ruhig bleiben · noch m:ss“ bis 60 s nach dem Ende der Einheit zeigen, in der Ruhemessung groß den Puls und „Ruhig sitzen bleiben.“; beide ohne Hauptaktion und ohne Fußzeile.

#### Scenario: Erholung nach dem Laufen
- **GIVEN** der Nutzer hat eine Einheit vor 22 s beendet, Puls 131
- **WHEN** die Uhr die Erholung zeigt
- **THEN** steht groß „131“ und darunter „Ruhig bleiben · noch 0:38“

#### Scenario: Ruhemessung
- **GIVEN** eine laufende Ruhemessung mit der Uhr, Puls 58
- **WHEN** die Uhr die Messung zeigt
- **THEN** steht groß „58“ und darunter „Ruhig sitzen bleiben.“
