## MODIFIED Requirements

### Requirement: Gewicht aus und nach Apple Health

Das Gewicht SHALL mit dem jüngsten Apple-Health-Wert des Check-in-Tags vorausgefüllt werden und editierbar bleiben. Liegt für den Tag kein Health-Wert einer anderen Quelle vor, MUST das gespeicherte Gewicht nach Apple Health geschrieben werden, ohne bei erneutem Speichern Duplikate zu erzeugen. Messungen anderer Quellen SHALL die App ohne Bestätigung übernehmen, wie unter „Automatische Gewichtsübernahme aus Apple Health“ beschrieben.

#### Scenario: Vorausgefülltes Gewicht
- **GIVEN** Apple Health enthält für heute 81,4 kg
- **WHEN** der Nutzer den Check-in öffnet
- **THEN** steht 81,4 im Gewichtsfeld mit dem Hinweis „aus Apple Health“

#### Scenario: Gewicht nach Health schreiben
- **GIVEN** Apple Health enthält für heute kein Gewicht
- **WHEN** der Nutzer 80,9 kg speichert und danach auf 81,0 kg korrigiert
- **THEN** enthält Apple Health genau eine Gainer-Probe mit 81,0 kg

### Requirement: Freiwillige Health-Berechtigungen nach Nutzeraktion

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern; Gewichtsimport, Workout-Export und Aktivitätsimport fragen getrennt. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen und DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen, außer Schritten, Körperzusammensetzung und Gewicht in Check-ins sowie nach Freigabe Tagesaktivität und Workouts.

#### Scenario: Health-Zugriff nicht erteilt
- **GIVEN** der Nutzer erlaubt keinen Health-Zugriff oder es werden keine Werte geliefert
- **WHEN** er Körpertracking und Training verwendet
- **THEN** funktionieren manuelle Check-ins und Workouts weiter und die App erklärt den fehlenden Datenstand ohne erfundene Werte

#### Scenario: Schritte beim Laden der Übersicht übernehmen
- **GIVEN** der Check-in von gestern hat 1.200 Schritte und Apple Health meldet für gestern 11.800
- **WHEN** die Übersicht lädt
- **THEN** speichert der Check-in 11.800 Schritte, die Änderung wird synchronisiert, und Gewicht und Schlaf bleiben unverändert

#### Scenario: Körperzusammensetzung beim Laden übernehmen
- **GIVEN** der Check-in von gestern hat kein Körperfett und Apple Health meldet für gestern 23,0 %
- **WHEN** die Übersicht oder der Körper-Tab lädt
- **THEN** speichert der Check-in 23,0 % Körperfett, die Änderung wird synchronisiert, und Gewicht, Schritte und Schlaf bleiben unverändert

#### Scenario: Gewichtsimport fordert Gewicht-Lesezugriff gesondert an
- **GIVEN** der Nutzer hat den Gewichtsimport für einen Zeitraum noch nicht gestartet
- **WHEN** er den Import ausdrücklich startet
- **THEN** fordert die App den Gewicht-Lesezugriff getrennt an, bevor die Gewichtsproben geladen werden

#### Scenario: Workout-Export fordert Schreibzugriff erst nach Bestätigung an
- **GIVEN** ein abgeschlossenes Gainer-Workout und der Dialog „Workout nach Apple Health exportieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** fordert die App keinen Workout-Schreibzugriff an und das Workout bleibt unverändert

#### Scenario: Import erst nach Freigabe
- **GIVEN** der Nutzer hat den Import unter „Mehr → Apple Health“ noch nicht freigegeben
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health und liest nichts
- **AND** nach „Zugriff erlauben und übernehmen“ fragt sie einmal nur nach Lesezugriff und übernimmt danach bei jedem Öffnen selbst

### Requirement: Gewichtsimport mit Prüfung und Duplikatschutz

Die App MUST auf ausdrückliche Anfrage Gewichtsproben des gewählten Zeitraums mit Einheit, Messzeit und Quelle zur Auswahl anzeigen. Im Prüfbildschirm DARF erst ausdrückliche Bestätigung daraus Check-ins mit atomarer Outbox machen und bestehende Check-ins nicht still überschreiben. Dieselbe Health-Probe MUST pro Konto ohne Duplikat bleiben, auch mit der automatischen Übernahme. Vor Bestätigung MUST die App erklären, dass bestätigte Check-ins in den eigenen Gainer-Server-Sync gelangen.

#### Scenario: Messung prüfen und übernehmen
- **GIVEN** eine gültige Health-Gewichtsprobe und Konto A als aktives Schreibgerät
- **WHEN** A den Import prüft und bestätigt
- **THEN** wird ein eigener Check-in mit korrekt normalisierter Einheit/Datum und genau einer stabilen Mutation erzeugt

#### Scenario: Probe erneut importieren oder Konto wechseln
- **GIVEN** eine bereits importierte Probe von A oder ein bestehender Check-in am gleichen Tag
- **WHEN** im Prüfbildschirm ein erneuter Import oder ein Import unter Konto B angefragt wird
- **THEN** wird bei A kein Duplikat angelegt, ein fachlicher Tageskonflikt verlangt eine Entscheidung und eine Bestätigung unter A erzeugt keinen Check-in für B

#### Scenario: Review abbrechen
- **GIVEN** Health-Werte werden im Review angezeigt
- **WHEN** der Nutzer den Import abbricht
- **THEN** entstehen keine Gainer-Fachdaten und keine Servermutationen und temporäre Auswahlwerte werden verworfen

## ADDED Requirements

### Requirement: Automatische Gewichtsübernahme aus Apple Health

Die App MUST beim Öffnen und bei jeder Rückkehr Gewichtsmessungen der letzten 90 Tage einschließlich heute übernehmen, ein Lauf zur Zeit; Kalender und Körper-Tab starten nur einen, wenn in dieser Phase noch keiner las. Je Tag gilt die jüngste Messung fremder Quellen; eigene Gainer-Proben MUST NOT übernommen werden. Ein Tag ohne Check-in erhält einen nur mit Gewicht. Ein gespeichertes Gewicht SHALL nur ersetzt werden, wenn es selbst ein Health-Wert des Tages ist. Jede Probe zählt je Konto einmal.

#### Scenario: Waagenwert ohne Check-in
- **GIVEN** die Waage schreibt heute 80,4 kg nach Apple Health, es gibt noch keinen Check-in von heute, und der Gewichts-Lesezugriff wurde schon einmal angefragt
- **WHEN** der Nutzer Gainer öffnet
- **THEN** gibt es einen Check-in von heute mit 80,4 kg, der synchronisiert wird

#### Scenario: Eigene Gainer-Probe
- **GIVEN** Apple Health enthält für einen Tag ohne Check-in nur eine von Gainer geschriebene Gewichtsprobe
- **WHEN** die automatische Übernahme läuft
- **THEN** entsteht kein Check-in

#### Scenario: Eingabe bleibt
- **GIVEN** ein Check-in von heute mit eingegebenen 82,0 kg und eine fremde Messung von heute mit 80,4 kg
- **WHEN** die automatische Übernahme läuft
- **THEN** bleibt das Gewicht 82,0 kg

#### Scenario: Neuere Messung ersetzt übernommenes Gewicht
- **GIVEN** ein Check-in von heute mit 80,4 kg, übernommen aus einer Messung um 7:00 Uhr
- **WHEN** die Waage um 9:00 Uhr 80,1 kg schreibt und die Übernahme läuft
- **THEN** zeigt der Check-in 80,1 kg

#### Scenario: Jüngste Messung und Zeitraum
- **GIVEN** heute eine Messung um 7:00 Uhr mit 80,6 kg und um 8:00 Uhr mit 80,2 kg sowie eine Messung vor 90 Tagen
- **WHEN** die automatische Übernahme läuft
- **THEN** hat der Check-in von heute 80,2 kg und für den Tag vor 90 Tagen entsteht kein Check-in

#### Scenario: Wiederholte und gleichzeitige Läufe
- **GIVEN** eine fremde Messung wurde bereits übernommen
- **WHEN** die Übernahme erneut läuft oder zwei Auslöser gleichzeitig kommen
- **THEN** entsteht keine zweite Übernahme derselben Probe und Apple Health wird je Lauf nur einmal gelesen

#### Scenario: Kein erneutes Lesen nach jedem Sync
- **GIVEN** die Übernahme hat in dieser Vordergrundphase Apple Health gelesen
- **WHEN** weitere Syncs folgen und Kalender oder Körper-Tab danach neu laden
- **THEN** liest die App Apple Health bis zur nächsten Rückkehr nicht erneut

### Requirement: Schalter und Freigabe der Gewichtsübernahme

Der Schalter „Gewicht automatisch übernehmen“ unter „Mehr → Apple Health“ SHALL je Installation gespeichert und standardmäßig an sein; aus, übernimmt die App nichts automatisch, auch kein laufender Lauf. Die Übernahme MUST NOT selbst nach Berechtigungen fragen und startet erst, wenn der Gewicht-Lesezugriff auf dieser Installation schon einmal nach einer Nutzeraktion angefragt wurde. Fehler und fehlender Zugriff werden still übersprungen; danach laden Kalender und Körper-Tab neu.

#### Scenario: Ausschalten während eines Laufs
- **GIVEN** die Übernahme schreibt gerade Messungen mehrerer Tage
- **WHEN** der Nutzer den Schalter ausschaltet, während der zweite Tag gespeichert wird
- **THEN** bleibt nur der erste Tag übernommen und kein weiterer Tag wird geschrieben

#### Scenario: Speichern beim Ausschalten scheitert
- **GIVEN** der Schalter ist an
- **WHEN** der Nutzer ihn ausschaltet und das Speichern scheitert
- **THEN** bleibt der Schalter an, und die Übernahme läuft weiter

#### Scenario: Schalter aus
- **GIVEN** der Schalter „Gewicht automatisch übernehmen“ ist aus
- **WHEN** die App öffnet und Apple Health eine neue Messung enthält
- **THEN** übernimmt die App nichts; nach einer Neuinstallation ist der Schalter an

#### Scenario: Gewichtsübernahme ohne frühere Anfrage
- **GIVEN** der Gewicht-Lesezugriff wurde auf dieser Installation noch nie angefragt und Apple Health enthält eine fremde Messung
- **WHEN** die App öffnet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health und übernimmt nichts
- **AND** nach dem Health-Dialog im Check-in, dem manuellen Gewichtsimport oder dem Einschalten des Schalters übernimmt sie bei jedem Öffnen selbst

### Requirement: Gewichtsübernahme erst nach vollständigem Pull

Jeder Lauf der automatischen Gewichtsübernahme MUST einen vollständigen Pull in der aktuellen Vordergrundphase voraussetzen, damit „Eingabe behalten“ auch für Check-ins anderer Geräte und des KI-Assistenten gilt. Der erste vollständige Pull, der nach dem Öffnen oder einer Rückkehr beginnt, startet die Übernahme; ohne ihn übernimmt die App nichts. Ein Lauf schreibt nur in der Vordergrundphase, in der er begann.

#### Scenario: Server-Eingabe bleibt
- **GIVEN** auf dem Server liegt für heute ein von Hand eingegebener Check-in mit 82,0 kg, den das Gerät noch nicht gezogen hat, und Apple Health enthält für heute 80,4 kg einer Waage
- **WHEN** die App zurückkehrt, Kalender oder Körper-Tab laden und danach der Pull läuft
- **THEN** übernimmt die App vor dem Pull nichts, und nach dem Pull bleibt das Gewicht 82,0 kg ohne neue Änderung für den Server

#### Scenario: Pull scheitert
- **GIVEN** der Gewicht-Lesezugriff wurde schon angefragt und der Pull scheitert
- **WHEN** die App öffnet oder Kalender und Körper-Tab laden
- **THEN** liest die App kein Gewicht aus Apple Health und legt keinen Check-in an

#### Scenario: Verlassen während eines Laufs
- **GIVEN** die Übernahme liest nach dem Pull gerade Apple Health
- **WHEN** der Nutzer die App verlässt und zurückkehrt
- **THEN** schreibt der alte Lauf keinen Check-in, und erst der Pull der neuen Phase startet einen eigenen Lauf

#### Scenario: Pull vor dem Verlassen
- **GIVEN** ein Sync, etwa vom Sync-Bildschirm, beginnt, und der Nutzer verlässt die App, bevor sein Pull endet
- **WHEN** nach der Rückkehr ein weiterer Sync diesen Lauf mitnutzt
- **THEN** startet sein Pull keine Übernahme; erst ein Pull, der nach der Rückkehr beginnt

#### Scenario: Verlassen während des ersten Pulls
- **GIVEN** der erste Sync nach Anmeldung oder Kontowiederherstellung zieht noch
- **WHEN** der Nutzer die App verlässt und zurückkehrt, bevor dieser Pull endet
- **THEN** gibt dieser Pull keine Übernahme frei; erst ein Pull, der nach der Rückkehr beginnt
