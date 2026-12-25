## ADDED Requirements

### Requirement: Erholungswerte aus Apple Health

Nach der gemeinsamen Health-Anfrage MUST die App bei Start und Rückkehr je lokalem Tag der letzten 35 Tage Schlaf (Zu Bett bis Aufgestanden, 18:00 Vortag bis 14:00), den jüngsten Ruhepuls und das Mittel der HRV (SDNN) im Schlaffenster als `DailyRecoveryDay` speichern, nur bei Änderung. Ein fehlender Wert MUST leer bleiben, nie 0, und DARF keinen gespeicherten löschen. Nächte nur aus Gainer-Proben zählen nicht. Check-ins MUST unverändert bleiben.

#### Scenario: Werte ohne Check-in
- **GIVEN** Apple Health enthält für heute Schlaf von 23:10 bis 6:45, Ruhepuls 56 bpm und SDNN 48 und 53 ms um 2:00 und 5:00 Uhr, und es gibt keinen Check-in
- **WHEN** die App startet oder zurückkehrt
- **THEN** sind für heute 455 Minuten Schlaf, Ruhepuls 56 bpm und HRV 51 ms gespeichert, und es entsteht kein Check-in

#### Scenario: HRV nur aus dem Schlaf
- **GIVEN** SDNN-Proben um 3:00 Uhr mit 50 ms und um 15:00 Uhr mit 20 ms bei Schlaf von 23:10 bis 6:45
- **WHEN** die App übernimmt
- **THEN** ist die HRV des Tages 50 ms; ohne Schlaf in Apple Health bleibt sie leer

#### Scenario: Unverändert oder nicht mehr geliefert
- **GIVEN** für gestern sind Schlaf, Ruhepuls und HRV gespeichert
- **WHEN** Apple Health dieselben Werte oder für gestern nichts mehr liefert
- **THEN** speichert die App nichts neu, und die gespeicherten Werte bleiben

#### Scenario: Eigener Check-in bleibt
- **GIVEN** der Check-in von heute hat 420 Minuten Schlaf, Ruhepuls 60 bpm und HRV 40 ms, und Apple Health liefert andere Werte
- **WHEN** die App übernimmt
- **THEN** bleibt der Check-in unverändert

#### Scenario: Eigene Schlafproben
- **GIVEN** die Nacht enthält nur Schlafproben, die Gainer geschrieben hat
- **WHEN** die App übernimmt
- **THEN** bleiben Schlaf und HRV des Tages leer

#### Scenario: Ruhepuls noch nicht freigegeben
- **GIVEN** Gainer hat vor einem Update nach Schlaf und HRV gefragt, nach dem Ruhepuls aber noch nicht
- **WHEN** die App startet oder zurückkehrt
- **THEN** übernimmt sie Schlaf und HRV, der Ruhepuls bleibt leer, und es erscheint kein Dialog

### Requirement: Erholungswerte auf dem Server

Der Server MUST je Nutzer und Datum höchstens einen Tag mit Schlaf (1–1440 min), Ruhepuls (25–150 bpm) und HRV als SDNN (1–300 ms) halten, jeder Wert optional. Er MUST Basisversionen prüfen, Nutzer isolieren und die Werte bei der Kontolöschung löschen; der Datenexport MUST sie enthalten.

#### Scenario: Zwei Nutzer am selben Tag
- **GIVEN** Nutzer A und B haben Erholungswerte für denselben Tag gespeichert
- **WHEN** A seine Werte liest, exportiert oder sein Konto löscht
- **THEN** betrifft das nur die Werte von A

#### Scenario: Unzulässiger Wert
- **WHEN** ein Gerät Ruhepuls 24 bpm, HRV 0 ms oder 1441 Minuten Schlaf sendet
- **THEN** lehnt der Server die Änderung ab und speichert nichts

### Requirement: Vergleich mit dem eigenen Schnitt

App und Server SHALL Schlaf, Ruhepuls und HRV eines Tages getrennt mit dem Mittel der vorhandenen Werte der 28 Tage davor vergleichen (`recovery-baseline-v1`), erst ab 14 Werten. Auffällig ist ein Wert nur ab einer Stichproben-Standardabweichung und mindestens 30 min, 3 bpm bzw. 10 % Abstand. Beim Schlaf gilt der Check-in vor Apple Health; Ruhepuls und HRV MUST nur aus Apple Health stammen. Einen gemeinsamen Wert MUST es nicht geben.

#### Scenario: Auffälliger Ruhepuls
- **GIVEN** 14 Tage mit Ruhepuls abwechselnd 55 und 57 bpm und heute 62 bpm
- **WHEN** App oder Server vergleichen
- **THEN** ist der Schnitt 56, die Differenz 6 und der Wert über dem Schnitt

#### Scenario: Mindestabstand
- **GIVEN** 14 Tage mit Ruhepuls 56 bpm und heute 58 bzw. 59 bpm
- **WHEN** App oder Server vergleichen
- **THEN** ist 58 im üblichen Bereich und 59 über dem Schnitt

#### Scenario: Zu wenige Tage
- **GIVEN** in den 28 Tagen davor gibt es 13 Werte, ein weiterer liegt 29 Tage zurück
- **WHEN** App oder Server vergleichen
- **THEN** gibt es keinen Schnitt, sondern „zu wenige Tage“ mit 13

#### Scenario: Messmethoden bleiben getrennt
- **GIVEN** 20 Check-ins mit HRV aus der geführten Messung und keine HRV aus Apple Health
- **WHEN** App oder Server vergleichen
- **THEN** gibt es für die HRV weder Wert noch Schnitt

### Requirement: Gruppe Erholung im Check-in-Tab

Der Check-in-Tab SHALL unter „Heute“ die Gruppe „Erholung“ mit je einer Zeile für Schlaf, Ruhepuls und „HRV (SDNN, Apple Watch)“ zeigen: Wert von heute und darunter den Vergleich in Worten. Eine Zeile fehlt, wenn es in den letzten 28 Tagen und heute keinen Wert gab. Die Gruppe MUST keine Warnfarbe und keinen Gesamtwert zeigen und auf den Zeitraum und die fehlende medizinische Bewertung hinweisen. VoiceOver MUST jede Zeile als ein Element lesen.

#### Scenario: Vergleich in Worten
- **GIVEN** heute Ruhepuls 62 bpm bei Schnitt 56, HRV 38 ms bei Schnitt 52 und Schlaf 7 h 18 min bei Schnitt 7 h 5 min
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht unter Ruhepuls „6 über deinem Schnitt (56 bpm)“, unter HRV „14 ms unter deinem Schnitt (52 ms)“ und unter Schlaf „im üblichen Bereich (Schnitt 7 h 5 min)“

#### Scenario: Zu wenige Tage und kein Wert heute
- **GIVEN** Ruhepuls liegt heute und an 5 Tagen davor vor, HRV nur an früheren Tagen
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht unter Ruhepuls „Vergleich ab 14 Tagen, bisher 5“ und unter HRV „heute noch kein Wert“

#### Scenario: Ohne Erholungswerte
- **GIVEN** es gibt weder Werte aus Apple Health noch Schlaf in Check-ins
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** fehlt die Gruppe

#### Scenario: Schlaf nicht doppelt
- **GIVEN** der Check-in von heute hat Schlaf, Ruhepuls und HRV aus einer geführten Messung
- **WHEN** der Nutzer den Check-in-Tab öffnet
- **THEN** steht der Schlaf nur unter „Erholung“, und Ruhepuls und HRV unter „Heute“ tragen „aus dem Check-in“

#### Scenario: Erholung bei großer Schrift
- **GIVEN** die Textgröße ist 1,3 oder 2,0
- **WHEN** die Gruppe erscheint
- **THEN** läuft nichts über und alle Texte bleiben lesbar

## MODIFIED Requirements

### Requirement: Freiwillige Health-Berechtigungen in einer gemeinsamen Anfrage

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern, in einer gemeinsamen Anfrage für alle Typen der iPhone-App. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen und DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen, außer Schritten, Körperzusammensetzung und Gewicht in Check-ins sowie nach Freigabe Tagesaktivität, Erholung und Workouts.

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

#### Scenario: Gewichtsimport stellt die gemeinsame Anfrage
- **GIVEN** Gainer hat auf diesem Gerät noch nicht nach Apple Health gefragt
- **WHEN** der Nutzer den Gewichtsimport für einen Zeitraum ausdrücklich startet
- **THEN** stellt die App die gemeinsame Anfrage für alle Typen, bevor die Gewichtsproben geladen werden

#### Scenario: Workout-Export fordert Schreibzugriff erst nach Bestätigung an
- **GIVEN** ein abgeschlossenes Gainer-Workout und der Dialog „Workout nach Apple Health exportieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** fordert die App keinen Workout-Schreibzugriff an und das Workout bleibt unverändert

#### Scenario: Import erst nach Freigabe
- **GIVEN** der Nutzer hat den Import unter „Mehr → Apple Health“ noch nicht freigegeben
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health und liest nichts
- **AND** nach „Zugriff erlauben und übernehmen“ stellt sie die gemeinsame Anfrage, falls diese noch etwas fragen würde, und übernimmt danach bei jedem Öffnen selbst

#### Scenario: Eine Anfrage für alle Health-Funktionen
- **GIVEN** Apple Health ist verfügbar und Gainer hat auf diesem Gerät noch nie nach Apple Health gefragt
- **WHEN** der Nutzer ein Check-in-Formular öffnet und danach das Datum wechselt, „Zugriff erlauben und übernehmen“ und „Gewichte laden“ tippt, „Gewicht automatisch übernehmen“ einschaltet, ein Training und eine Cardio-Einheit beendet und eine Ruhemessung mit der Uhr startet
- **THEN** stellt die App genau eine Anfrage mit allen Typen, die die iPhone-App liest und schreibt, und keine dieser Funktionen fragt danach erneut

#### Scenario: Gleichzeitige Auslöser teilen sich eine Anfrage
- **GIVEN** die gemeinsame Anfrage würde noch etwas fragen
- **WHEN** zwei Auslöser kurz nacheinander kommen, etwa zwei schnell beendete Einheiten
- **THEN** stellt die App genau eine Anfrage, und beide Auslöser warten auf deren Antwort

#### Scenario: Neue Typen nach einem Update
- **GIVEN** Gainer hat schon einmal nach Apple Health gefragt, und eine neue App-Version liest oder schreibt einen weiteren Typ
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht
- **AND** erst die nächste Nutzung einer Health-Funktion stellt die gemeinsame Anfrage erneut, und iOS fragt darin nur nach dem Neuen

#### Scenario: Keine Anfrage ohne offene Typen
- **GIVEN** die gemeinsame Anfrage würde nichts mehr fragen
- **WHEN** der Nutzer eine Health-Funktion nutzt
- **THEN** stellt die App keine Anfrage

### Requirement: Verbindung zu Apple Health

„Mehr → Apple Health“ SHALL ganz oben einen Abschnitt „Verbindung“ zeigen, der beim Öffnen und bei jeder Rückkehr in die App ohne Dialog liest, ob die gemeinsame Health-Anfrage noch etwas fragen würde. Ist das so, MUST er sie als Aktion anbieten; sonst zeigt er „Verbunden“, ohne einen Lesezugriff zu behaupten. Ohne Apple Health auf dem Gerät MUST der Abschnitt entfallen. Ein abgelehntes Schreibrecht erklärt weiter „Trainings sichern“.

#### Scenario: Noch nie verbunden
- **GIVEN** Apple Health ist verfügbar und Gainer hat auf diesem Gerät noch nie nach Apple Health gefragt
- **WHEN** der Nutzer „Mehr → Apple Health“ öffnet
- **THEN** zeigt der Abschnitt „Verbindung“ die Aktion „Apple Health verbinden“ und darunter „Ein Dialog für alles, was Gainer liest und schreibt: Gewicht, Körperwerte, Schlaf, Schritte, aktive Energie, Trainings, Puls, Ruhepuls und HRV. Einzelnes kannst du dort abwählen.“
- **AND** nach dem Tippen stellt die App die gemeinsame Anfrage, und nach der Antwort zeigt der Abschnitt „Status · Verbunden“

#### Scenario: Verbunden
- **GIVEN** die gemeinsame Anfrage würde nichts mehr fragen
- **WHEN** der Nutzer „Mehr → Apple Health“ öffnet
- **THEN** zeigt der Abschnitt „Status · Verbunden“ ohne Aktion und darunter „Ob Gainer lesen darf, verrät iOS keiner App. Ändern kannst du alles in Health → Datenzugriff & Geräte → Gainer.“

#### Scenario: Neue Daten nach einem Update
- **GIVEN** Gainer hat auf diesem Gerät schon nach Apple Health gefragt, und die gemeinsame Anfrage würde wegen neuer Typen wieder etwas fragen
- **WHEN** der Nutzer „Mehr → Apple Health“ öffnet
- **THEN** zeigt der Abschnitt „Status · Neue Daten“, die Aktion „Freigaben ergänzen“ und darunter „Diese Version nutzt weitere Daten aus Apple Health. Ein Dialog fragt nur das Neue ab.“

#### Scenario: Ohne Apple Health
- **GIVEN** Apple Health ist auf dem Gerät nicht verfügbar
- **WHEN** der Nutzer „Mehr → Apple Health“ öffnet
- **THEN** fehlt der Abschnitt „Verbindung“, und die übrigen Abschnitte bleiben

#### Scenario: Rückkehr aus den Einstellungen
- **GIVEN** „Mehr → Apple Health“ ist offen
- **WHEN** der Nutzer aus der Health-App oder den iOS-Einstellungen zurückkehrt
- **THEN** liest der Abschnitt den Stand neu, ohne einen Dialog zu zeigen

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 2,0 oder 1,3
- **WHEN** der Abschnitt „Verbindung“ in einem seiner drei Zustände erscheint
- **THEN** läuft nichts über und alle Texte bleiben lesbar
