## ADDED Requirements

### Requirement: Satz auf Zeit oder Strecke eintragen

Übungen auf Zeit SHALL das Feld „Sek.“ zeigen, mit Gewicht zusätzlich „+Kg“ bzw. „+Lbs“; Tragen SHALL „Kg“ bzw. „Lbs“, „Meter“ und „Sek.“ zeigen. Dauer MUST ganze Sekunden von 1 bis 7.200, Strecke ganze Meter von 1 bis 10.000 annehmen. RIR und Aufwärmhinweis entfallen. Außerhalb der Felder steht die Dauer als „45 s“ und ab 60 Sekunden als „1:30 min“, die Strecke als „40 m“.

#### Scenario: Unterarmstütz eintragen
- **GIVEN** ein laufendes Training mit Unterarmstütz
- **WHEN** der Nutzer im ersten Satz 90 einträgt
- **THEN** ist der Satz erfasst, und die fertige Übung zeigt „1:30 min“

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2 und ein Satz Farmer's Walk
- **WHEN** die Satzzeile erscheint
- **THEN** sind Gewicht, Meter und Sekunden lesbar, und nichts läuft über

### Requirement: Stoppuhr für den aktuellen Satz

Der aktuelle Satz mit Sekundenfeld SHALL „Stoppuhr“ anbieten. Sie startet beim Öffnen, zählt hoch und MUST auch nach dem Hintergrund die vergangene Zeit zeigen. Ziel ist die eingetragene, sonst die vorgeschlagene Dauer; beim Erreichen folgen Haptik und „Ziel erreicht“, solange die App im Vordergrund ist, danach zählt sie weiter. Beim Start MUST eine laufende Pause enden. Nur „übernehmen“ trägt die Sekunden ein, danach gelten die Regeln einer getippten Eingabe.

#### Scenario: Zeit übernehmen
- **GIVEN** der aktuelle Satz Unterarmstütz mit Vorschlag 50 s und eine laufende Pause
- **WHEN** der Nutzer die Stoppuhr öffnet, 53 Sekunden hält und „53 s übernehmen“ tippt
- **THEN** endete die Pause beim Öffnen, bei 50 Sekunden kam das Signal, und der Satz ist mit 53 Sekunden erfasst

#### Scenario: Stoppuhr schließen
- **GIVEN** eine laufende Stoppuhr
- **WHEN** der Nutzer das Sheet schließt
- **THEN** bleibt der Satz unverändert

### Requirement: Vorwerte nur aus derselben Messart

Vorwerte MUST nur aus Blöcken stammen, die wie der aktuelle Block messen: in Wiederholungen, auf Zeit (mit und ohne Gewicht) oder als Tragen. Blöcke anderer Messart SHALL die Suche überspringen. Dauer und Strecke eines Vorwerts füllen einen Satz nur, wenn er noch keines von beiden hat; beim Tragen bleibt ein Feld ohne Vorwert leer. Für „auf Zeit“ entfällt das Gewicht des Vorwerts.

#### Scenario: Unterarmstütz nach dem Wechsel
- **GIVEN** das letzte Training hatte Unterarmstütz mit 60 Wiederholungen, das davor einen Satz mit 45 Sekunden
- **WHEN** der Nutzer ein neues Training mit Unterarmstütz auf Zeit startet
- **THEN** ist der Vorwert 45 Sekunden

#### Scenario: Dauer statt Strecke gemessen
- **GIVEN** Farmer's Walk mit dem Vorwert 32 kg und 40 m
- **WHEN** der Nutzer 45 Sekunden einträgt und den Haken antippt
- **THEN** ist der Satz mit 32 kg und 45 Sekunden erfasst, ohne Strecke

### Requirement: Übungstyp beim Wiederholen

„Training wiederholen“ SHALL je Übung den aktuellen Typ aus dem Katalog nehmen. Fehlt die Übung dort, MUST der Typ des wiederholten Trainings gelten. Das wiederholte Training bleibt unverändert.

#### Scenario: Altes Training wiederholen
- **GIVEN** ein altes Training mit Unterarmstütz in Wiederholungen
- **WHEN** der Nutzer es wiederholt
- **THEN** verlangt das neue Training für den Unterarmstütz Sekunden

### Requirement: Zeit und Strecke auf der Uhr

„Satz bereit“ SHALL bei Übungen auf Zeit „Sek.“ und beim Tragen das Gewicht mit genau einem Maß zeigen: Meter, oder Sekunden, wenn der Startwert nur eine Dauer hat. Hat er beides, bleibt die Dauer beim Erledigen erhalten; auch „zuletzt“ und das Ziel nennen dann nur die Meter. Die Digital Crown MUST Sekunden und Meter in Fünferschritten innerhalb der Grenzen des iPhones einstellen. „Satz erledigt“ folgt der Erfassungsregel des Übungstyps und der Regel „Letzte Änderung gilt“.

#### Scenario: Farmer's Walk auf der Uhr
- **GIVEN** der nächste Satz ist Farmer's Walk mit den Startwerten 32 kg und 40 m
- **WHEN** der Nutzer die Meter um eine Raste erhöht und „Satz erledigt“ tippt
- **THEN** ist der Satz am iPhone mit 32 kg und 45 m erfasst

## MODIFIED Requirements

### Requirement: Erfassungsregel je Übungstyp

Ein Satz MUST als erfasst gelten, wenn alle Pflichtfelder seines Übungstyps gesetzt sind: Kraft und assistiert benötigen Gewicht und Wiederholungen, Körpergewicht mit Zusatzlast nur Wiederholungen, reines Körpergewicht nur Wiederholungen, auf Zeit und auf Zeit mit Gewicht die Dauer, Tragen Gewicht und Strecke oder Dauer. Eine Übung gilt als vollständig, wenn alle ihre Sätze erfasst sind.

#### Scenario: Übung vollständig
- **GIVEN** eine Kraftübung mit drei Sätzen, von denen zwei Gewicht und Wiederholungen enthalten
- **WHEN** der Nutzer auch im dritten Satz beide Werte einträgt
- **THEN** wird die Übung als vollständig dargestellt

#### Scenario: Blasse Vorwerte zählen nicht
- **GIVEN** ein Satz, der nur blasse Vorwerte als Platzhalter zeigt
- **WHEN** die Vollständigkeit geprüft wird
- **THEN** gilt der Satz als nicht erfasst

#### Scenario: Klimmzug ohne Zusatzgewicht
- **GIVEN** eine Übung vom Typ Körpergewicht mit Zusatzlast
- **WHEN** der Nutzer nur 10 Wiederholungen ohne Gewicht einträgt
- **THEN** gilt der Satz als erfasst mit Zusatzgewicht 0

#### Scenario: Tragen ohne Strecke
- **GIVEN** ein Satz Farmer's Walk mit 32 kg ohne Strecke und Dauer
- **WHEN** der Nutzer 45 Sekunden einträgt
- **THEN** gilt der Satz als erfasst, und das leere Feld „Meter“ ändert daran nichts

### Requirement: Übungen umordnen, ersetzen und entfernen

Der Nutzer SHALL Blöcke in einer eigenen Ansicht per Ziehgriff umordnen und dort entfernen können. Über das Blockmenü kann eine Übung durch eine andere ersetzt werden; erfasste Satzwerte bleiben dabei erhalten. Misst die neue Übung anders oder läuft sie „auf Zeit“ ohne Gewicht, MUST wegfallen, was sie nicht erfasst. Die Auswahl beim Ersetzen folgt „Alternativen beim Ersetzen“. Nach dem Tausch bestätigt die App „Ersetzt durch …“.

#### Scenario: Reihenfolge ändern
- **GIVEN** die Blöcke Bankdrücken, Rudern, Kniebeuge
- **WHEN** der Nutzer Kniebeuge an die erste Position zieht und bestätigt
- **THEN** lautet die gespeicherte Reihenfolge Kniebeuge, Bankdrücken, Rudern

#### Scenario: Übung ersetzen
- **GIVEN** ein Block „Langhantel-Bankdrücken“ mit zwei erfassten Sätzen
- **WHEN** der Nutzer die Übung durch „Kurzhantel-Bankdrücken“ ersetzt
- **THEN** zeigt der Block die neue Übung mit denselben zwei Satzwerten und die Vorwerte beziehen sich auf die neue Übung

#### Scenario: Durch eine Übung auf Zeit ersetzen
- **GIVEN** ein Block „Beinheben“ mit einem Satz 10 kg × 12
- **WHEN** der Nutzer die Übung durch „Unterarmstütz (Plank)“ ersetzt
- **THEN** ist der Satz leer und verlangt Sekunden
