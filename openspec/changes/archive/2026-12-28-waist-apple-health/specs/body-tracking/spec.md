## MODIFIED Requirements

### Requirement: Freiwillige Health-Berechtigungen in einer gemeinsamen Anfrage

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern, in einer gemeinsamen Anfrage für alle Typen der iPhone-App. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen und DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen, außer Schritten, Körperzusammensetzung und Gewicht in Check-ins, der Taille sowie nach Freigabe Tagesaktivität, Erholung und Workouts.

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

## ADDED Requirements

### Requirement: Taille nach Apple Health

Eine in der App gesicherte Taille MUST genau einmal als Gainer-Wert des Tages in Apple Health stehen; eine Korrektur ersetzt ihn. Liegt für den Tag eine Messung einer anderen Quelle vor und noch kein Gainer-Wert, MUST die App keinen schreiben. Ohne Freigabe oder bei Fehlern SHALL das Sichern und jeder andere Health-Abgleich nutzbar bleiben. Werte des KI-Assistenten und anderer Geräte schreibt die App nicht nach Apple Health.

#### Scenario: Korrektur ersetzt den Wert
- **GIVEN** Apple Health enthält für heute keine Taille
- **WHEN** der Nutzer 82,5 cm sichert und danach auf 82 cm korrigiert
- **THEN** steht für heute genau ein Gainer-Wert mit 82 cm in Apple Health

#### Scenario: Messung einer anderen Quelle
- **GIVEN** Apple Health enthält für heute 83 cm einer anderen App und keinen Gainer-Wert
- **WHEN** der Nutzer 82 cm sichert
- **THEN** ist die Taille in Gainer 82 cm, und Gainer schreibt nichts nach Apple Health

#### Scenario: Apple Health scheitert
- **GIVEN** Apple Health ist nicht freigegeben oder lässt sich nicht lesen
- **WHEN** der Nutzer eine Taille sichert
- **THEN** schließt das Formular wie sonst, die Taille ist in Gainer gespeichert, und Apple Health bleibt unverändert

### Requirement: Automatische Übernahme der Taille

Nach dem ersten vollständigen Pull jeder Vordergrundphase SHALL die App je Tag der letzten 90 Tage die jüngste Taille anderer Quellen übernehmen, auf 0,1 cm gerundet und nur von 40 bis 250 cm; andere Maße des Tages bleiben. Gainers eigene Werte MUST NOT übernommen werden. Eine eingetragene Taille MUST bleiben, eine übernommene ersetzt nur eine neuere Messung desselben Tages. Eine auf diesem Gerät geleerte oder gelöschte Taille MUST NOT aus denselben Messungen zurückkommen.

#### Scenario: Tag mit nur einer Hüfte
- **GIVEN** für gestern ist nur die Hüfte mit 98 cm gespeichert, und Apple Health enthält für gestern 82,54 cm einer anderen App
- **WHEN** die Übernahme läuft
- **THEN** hat gestern Taille 82,5 cm und Hüfte 98 cm

#### Scenario: Eingetragene Taille bleibt
- **GIVEN** der Nutzer oder ein anderes Gerät hat für heute 84 cm eingetragen, und Apple Health enthält für heute 82 cm einer anderen App
- **WHEN** der Pull endet und die Übernahme läuft
- **THEN** bleibt die Taille 84 cm

#### Scenario: Neuere Messung ersetzt übernommene
- **GIVEN** für heute wurden 82 cm aus einer Messung von 8:00 Uhr übernommen
- **WHEN** eine andere App um 10:00 Uhr 81,5 cm schreibt und die Übernahme läuft
- **THEN** ist die Taille 81,5 cm

#### Scenario: Gelöschte Taille bleibt gelöscht
- **GIVEN** eine übernommene Taille, die der Nutzer auf diesem Gerät gelöscht hat
- **WHEN** die Übernahme erneut dieselben Messungen liest
- **THEN** bleibt die Taille leer
- **AND** eine neuere Messung desselben Tages wird übernommen

#### Scenario: Kein vollständiger Pull
- **GIVEN** der Pull ist gescheitert oder begann vor dem Verlassen der App
- **WHEN** Kalender oder Körper-Tab laden
- **THEN** übernimmt die App keine Taille

### Requirement: Schalter der Taillenübernahme

Der Schalter „Taille automatisch übernehmen“ unter „Mehr → Apple Health“ SHALL je Installation gespeichert und standardmäßig an sein. Aus, MUST die App keine Taille übernehmen, auch kein laufender Lauf; das Schreiben nach Apple Health steuert er nicht. Start, Rückkehr und Übernahme MUST NOT nach Berechtigungen fragen. Einschalten stellt die gemeinsame Anfrage, falls sie noch etwas fragen würde, und übernimmt sofort. Lässt sich der Stand nicht lesen, ist der Schalter deaktiviert.

#### Scenario: Ausschalten während eines Laufs
- **GIVEN** die Übernahme schreibt gerade Messungen mehrerer Tage
- **WHEN** der Nutzer den Schalter ausschaltet, während der erste Tag gespeichert wird
- **THEN** wird kein weiterer Tag übernommen

#### Scenario: Bestandsnutzer nach dem Update
- **GIVEN** Gainer hat vor dem Update nach Apple Health gefragt, aber noch nicht nach der Taille
- **WHEN** die App startet oder zurückkehrt
- **THEN** erscheint kein Dialog, und „Verbindung“ zeigt „Neue Daten“
- **AND** nach der nächsten Health-Aktion und deren Freigabe übernimmt die App die Taille

### Requirement: Taille auch in Apple Health löschen

Steht Gainers Wert des Tages in Apple Health, MUST „Messung löschen“ und das Sichern mit geleerter Taille fragen, ob er auch dort gelöscht wird, mit Abbrechen und dem Schalter „Auswahl merken und nicht mehr fragen“. Eine gemerkte Auswahl gilt ohne diese Frage und SHALL unter „Mehr → Apple Health“ änderbar sein. Steht dort keiner oder antwortet Apple Health nicht binnen einer Sekunde, bleibt Apple Health unberührt. Messungen anderer Quellen MUST NOT gelöscht werden.

#### Scenario: Auch in Apple Health löschen
- **GIVEN** Gainers Taille vom 12. Dezember steht in Apple Health
- **WHEN** der Nutzer die Messung löscht und „Auch in Apple Health löschen“ wählt
- **THEN** löscht die App zuerst die Messung in Gainer und danach nur Gainers Wert in Apple Health

#### Scenario: Abbrechen
- **GIVEN** der Dialog ist offen und „Auswahl merken und nicht mehr fragen“ ist an
- **WHEN** der Nutzer „Abbrechen“ tippt
- **THEN** bleibt alles gespeichert, und die App fragt beim nächsten Mal wieder
- **AND** nach geleerter Taille steht er mit seiner Eingabe wieder im Formular

#### Scenario: Gemerkte Auswahl
- **GIVEN** der Nutzer hat „Nur in Gainer löschen“ gemerkt
- **WHEN** er eine weitere Messung löscht
- **THEN** erscheint nur die Rückfrage „Messung löschen?“, und Gainers Wert bleibt in Apple Health
- **AND** unter „Mehr → Apple Health“ steht bei „Beim Löschen“ „Nur in Gainer löschen“

#### Scenario: Ein Löschen scheitert
- **GIVEN** der Nutzer hat „Auch in Apple Health löschen“ gewählt
- **WHEN** nur das Löschen in Apple Health scheitert
- **THEN** meldet die App „In Gainer gelöscht, in Apple Health nicht“
- **AND** scheitert das Löschen in Gainer, bleibt Apple Health unberührt
