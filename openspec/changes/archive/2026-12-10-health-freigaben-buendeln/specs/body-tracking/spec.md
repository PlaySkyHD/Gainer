## REMOVED Requirements

### Requirement: Freiwillige Health-Berechtigungen nach Nutzeraktion
**Reason**: Gewichtsimport, Workout-Export und Aktivitätsimport fragen nicht mehr getrennt; alle Health-Funktionen stellen dieselbe gemeinsame Anfrage (#815).
**Migration**: Ersetzt durch „Freiwillige Health-Berechtigungen in einer gemeinsamen Anfrage“ mit denselben Regeln zu Nutzeraktion, Ablehnung und Serverübermittlung; das Szenario „Gewichtsimport fordert Gewicht-Lesezugriff gesondert an“ wird zu „Gewichtsimport stellt die gemeinsame Anfrage“.

## MODIFIED Requirements

### Requirement: Gemeinsamer Health-Dialog im Check-in-Formular

Für das Check-in-Formular MUST das Öffnen oder der Wechsel des Check-in-Datums die gemeinsame Health-Anfrage für alle Typen der App auslösen, solange diese noch etwas fragen würde; danach fragt das Formular nicht erneut. Das Lesen der Übersicht MUST keine Berechtigungsanforderung auslösen. Das Ergebnis DARF NICHT als Zusage eines Lesezugriffs gewertet werden.

#### Scenario: Ein Systemdialog im Check-in-Formular
- **GIVEN** Apple Health ist auf dem Gerät verfügbar und Gainer hat noch nicht nach Apple Health gefragt
- **WHEN** der Nutzer ein Check-in-Formular öffnet oder im Formular das Datum wechselt
- **THEN** stellt die App genau eine Anforderung für alle Typen, die die iPhone-App liest und schreibt, darunter Gewicht, Körperfett, fettfreie Masse, Schritte und Schlaf (lesen) sowie Gewicht, Körperfett, fettfreie Masse und Schlaf (schreiben)
- **AND** ein weiteres Öffnen oder ein weiterer Datumswechsel fragt nicht erneut

#### Scenario: Kein Berechtigungsdialog beim Lesen der Übersicht
- **GIVEN** der Nutzer hat noch kein Check-in-Formular geöffnet
- **WHEN** die Übersicht die Schritte für heute liest
- **THEN** erscheint kein Berechtigungsdialog

#### Scenario: Check-in-Formular ohne verfügbares Health
- **GIVEN** Apple Health ist auf dem Gerät nicht verfügbar
- **WHEN** der Nutzer ein Check-in-Formular öffnet
- **THEN** fordert die App keine Berechtigung an und der Check-in bleibt manuell nutzbar

### Requirement: Tagesaktivität aus Apple Health

Nach der gemeinsamen Health-Anfrage MUST die App bei Start und Rückkehr die Tagessummen von Schritten und aktiver Energie der letzten 35 lokalen Tage bis jetzt lesen und je Tag als `DailyActivityDay` speichern, nur wenn sich ein Wert geändert hat. Ein Tag ohne Probe MUST null bleiben, nie 0, und ein fehlender Wert DARF einen gespeicherten nicht löschen.

#### Scenario: Unveränderter Tag
- **GIVEN** gestern ist mit 9.200 Schritten gespeichert
- **WHEN** Apple Health beim nächsten Öffnen dieselben Werte meldet
- **THEN** speichert die App nichts neu

#### Scenario: Freigabe durch eine andere Health-Funktion
- **GIVEN** der Nutzer hat „Zugriff erlauben und übernehmen“ nie getippt, aber die gemeinsame Anfrage im Check-in-Formular beantwortet
- **WHEN** die App das nächste Mal startet oder zurückkehrt
- **THEN** liest sie Tagesaktivität und Workouts aus Apple Health ohne weitere Nutzeraktion

### Requirement: Schalter und Freigabe der Gewichtsübernahme

Der Schalter „Gewicht automatisch übernehmen“ unter „Mehr → Apple Health“ SHALL je Installation gespeichert und standardmäßig an sein; aus, übernimmt die App nichts automatisch, auch kein laufender Lauf. Die Übernahme MUST NOT selbst nach Berechtigungen fragen und startet erst, wenn auf dieser Installation schon einmal die gemeinsame Health-Anfrage nach einer Nutzeraktion gestellt wurde. Fehler und fehlender Zugriff werden still übersprungen; danach laden Kalender und Körper-Tab neu.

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
- **GIVEN** auf dieser Installation wurde noch nie nach Apple Health gefragt und Apple Health enthält eine fremde Messung
- **WHEN** die App öffnet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health und übernimmt nichts
- **AND** nach der gemeinsamen Anfrage, gleich ob aus Check-in, Gewichtsimport, Schalter, einer anderen Health-Funktion oder „Apple Health verbinden“, übernimmt sie bei jedem Öffnen selbst

### Requirement: Krafttrainings automatisch in Apple Health sichern

Mit dem Schalter „Trainings automatisch sichern“ (Mehr → Apple Health, je Installation, standardmäßig an) MUST die App eigene Krafttrainings nach Serverbestätigung ohne Nutzeraktion exportieren, beim Öffnen, bei Rückkehr und nach dem Sync noch nicht oder in älterer Version exportierte der letzten 35 Tage nachziehen und in Gainer gelöschte exportierte Trainings in Apple Health löschen. Ohne Schreibrecht oder bei ausgeschaltetem Schalter MUST nichts automatisch geschehen.

#### Scenario: Training nach Serverbestätigung sichern
- **GIVEN** der Schalter ist an und Gainer darf Workouts schreiben
- **WHEN** ein beendetes Krafttraining vom Server bestätigt ist
- **THEN** exportiert die App es ohne Nutzeraktion nach Apple Health und vermerkt die Server-Version im Ledger

#### Scenario: Geändertes Training ersetzen
- **GIVEN** ein exportiertes Krafttraining mit Server-Version 2 im Ledger
- **WHEN** es nach einer Änderung mit Server-Version 3 vorliegt
- **THEN** exportiert die App es mit Version 3 und HealthKit ersetzt den Eintrag; ein unverändertes Training mit Version 2 wird nicht erneut geschrieben

#### Scenario: Gelöschtes Training entfernen
- **GIVEN** ein exportiertes Krafttraining
- **WHEN** der Nutzer es in Gainer löscht
- **THEN** löscht die App nur Gainers eigenes Workout mit dessen Sync-Identifier aus Apple Health und setzt das Ledger auf `deleted`; ein Fehler bleibt als wiederholbar stehen
- **AND** die Löschung eines nie exportierten Trainings ruft Apple Health nicht auf

#### Scenario: Schreibrecht einmal nach dem Beenden anfragen
- **GIVEN** der Schalter ist an und die gemeinsame Health-Anfrage würde noch etwas fragen, etwa das noch unbestimmte Workout-Schreibrecht
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health
- **AND** erst nach dem Beenden eines Trainings oder einer Cardio-Einheit stellt sie genau einmal die gemeinsame Anfrage

#### Scenario: Puls-Schreibrecht trotz erlaubtem Workout fehlt
- **GIVEN** das Workout-Schreibrecht ist schon erlaubt, Puls, Distanz und Energie sind noch unbestimmt
- **WHEN** der Nutzer ein Training oder eine Cardio-Einheit beendet
- **THEN** stellt die App genau einmal die gemeinsame Anfrage, die auch die fehlenden Typen enthält, bevor sie sichert, damit Cardio nicht ohne Puls in Apple Health landet
- **AND** automatische Läufe sichern Cardio-Einheiten erst nach dieser Antwort, auch eine schon vor dem Dialog gespeicherte; Krafttrainings sichern sie weiter
- **AND** bei verweigertem Workout fragt das Beenden nicht

#### Scenario: Schreibrecht verweigert
- **GIVEN** der Schalter ist an und der Workout-Schreibzugriff ist verweigert
- **WHEN** der Nutzer Mehr → Apple Health öffnet oder aus den iOS-Einstellungen zurückkehrt
- **THEN** liest die App den Zugriff ohne Dialog und erklärt unter dem Schalter, wie er sich in iOS unter Health → Datenzugriff & Geräte → Gainer erlauben lässt, statt eine Nachfrage anzukündigen

#### Scenario: Schalter aus
- **GIVEN** der Schalter ist aus
- **WHEN** ein Training beendet, geändert oder gelöscht wird
- **THEN** schreibt und löscht die App nichts in Apple Health und fragt nicht; der Export über „Mehr → Apple Health“ funktioniert weiter

#### Scenario: Exportfehler beim Beenden
- **GIVEN** Apple Health meldet beim automatischen Export einen Fehler
- **WHEN** der Nutzer ein Training beendet
- **THEN** ist das Training beendet und gespeichert, der Fehler steht wiederholbar im Ledger und der nächste Lauf versucht es erneut

## ADDED Requirements

### Requirement: Freiwillige Health-Berechtigungen in einer gemeinsamen Anfrage

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern, in einer gemeinsamen Anfrage für alle Typen der iPhone-App. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen und DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen, außer Schritten, Körperzusammensetzung und Gewicht in Check-ins sowie nach Freigabe Tagesaktivität und Workouts.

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
- **THEN** zeigt der Abschnitt „Verbindung“ die Aktion „Apple Health verbinden“ und darunter „Ein Dialog für alles, was Gainer liest und schreibt: Gewicht, Körperwerte, Schlaf, Schritte, aktive Energie, Trainings, Puls und HRV. Einzelnes kannst du dort abwählen.“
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
