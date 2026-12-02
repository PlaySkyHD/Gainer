## MODIFIED Requirements

### Requirement: Vorwerte als Platzhalter

Leere Satzfelder SHALL den positionsgleichen Satz desselben Satztyps der Vorwertquelle als Platzhalter zeigen: lesbar in normaler Schrift und Sekundärfarbe, eingetragene Werte halbfett in Primärfarbe, sodass der Unterschied nicht nur an der Farbe hängt. Platzhalter MUST NOT gespeichert werden, solange der Nutzer sie nicht einträgt oder beim Beenden übernimmt.

#### Scenario: Platzhalter anzeigen
- **GIVEN** das letzte Training mit Bankdrücken enthielt 100 kg × 8 und 100 kg × 7
- **WHEN** ein neues Training mit zwei leeren Bankdrück-Sätzen geöffnet wird
- **THEN** zeigen die Sätze als Platzhalter 100 × 8 und 100 × 7, ihre gespeicherten Werte bleiben leer

#### Scenario: Platzhalter per Tipp übernehmen
- **GIVEN** ein Satz zeigt den Platzhalter 100 × 8
- **WHEN** der Nutzer auf den Statuskreis rechts in der Zeile tippt
- **THEN** werden 100 kg und 8 Wiederholungen als eigene Werte gespeichert

#### Scenario: Keine Vorwerte vorhanden
- **GIVEN** es gibt kein früheres Training mit dieser Übung
- **WHEN** ein Satz angezeigt wird
- **THEN** bleiben die Felder leer und der Statuskreis ist nicht tippbar

### Requirement: Kopf des Trainingsscreens

Ein aktives Training SHALL oben links einen Minimieren-Button, mittig die Laufzeit und rechts Timer, Menü und die kompakte, tonale Kapsel „Beenden“ zeigen, alle auf dem 16-pt-Rand. Die gefüllte Akzentfläche MUST der Aktion des Moments gehören („Pause starten“ bzw. Pausenleiste), nicht dem Ausgang. Der Trainingstitel steht groß am Anfang des Inhalts; ein Tipp darauf ändert ihn. Ein historisches Training zeigt links einen runden Schließen-Knopf (X), mittig Titel und Datum und rechts das Menü.

#### Scenario: Historisches Training öffnen
- **GIVEN** ein abgeschlossenes Training vom 15. Oktober
- **WHEN** der Nutzer es im Tagebuch öffnet
- **THEN** zeigt der Kopf einen runden Schließen-Knopf, den Titel mit „Do. 15.10.“ und das Menü, aber keine „Beenden“-Kapsel

#### Scenario: Kopf eines gerade gestarteten Trainings
- **GIVEN** ein aktives Training wurde gerade gestartet
- **WHEN** der Trainingsscreen erscheint
- **THEN** zeigt der Kopf mittig „0:00“ und „Beenden“ als tonale Kapsel ohne Akzentfüllung

### Requirement: Metadatenkarte

Oberhalb der Übungen SHALL eine Karte mit den Zeilen „Startzeit“, bei beendeten Trainings „Endzeit“, und „Notizen“ mit Pfeil stehen; der Titel steht im Kopf. Antippen einer Zeit öffnet ein Sheet mit den Zeilen „Datum“ und „Uhrzeit“, deren Kalender bzw. Uhrzeit unter der Zeile aufklappt; „Fertig“ übernimmt.

#### Scenario: Startzeit ändern
- **GIVEN** die Metadatenkarte eines Trainings
- **WHEN** der Nutzer „Startzeit“ antippt, unter „Uhrzeit“ eine neue Zeit wählt und „Fertig“ tippt
- **THEN** zeigt die Zeile den neuen Wert und die Trainingsdauer im Tagebuch passt sich an

### Requirement: Übungskarte

Jeder Übungsblock SHALL eine Karte sein mit Übungsname (fett), darunter der Übungsnotiz in kleinem Sekundärtext, rechts einem „…“-Menü, einer Spaltenüberschrift, den Satzzeilen und einer Fußzeile mit „+ Satz hinzufügen“. Verlauf, Graph und Rekorde stehen im „…“-Menü der Übung. Supersets werden als zusammenhängende Karte mit Buchstabenkennung A/B dargestellt.

#### Scenario: Fußzeilenaktionen
- **GIVEN** eine Übungskarte „Beinbeuger“
- **WHEN** der Nutzer ihr „…“-Menü öffnet und „Rekorde“ wählt
- **THEN** öffnen sich die persönlichen Rekorde von „Beinbeuger“ in einem Sheet

### Requirement: Satzzeile

Über den Sätzen einer Übung SHALL einmal eine Spaltenüberschrift „Satz“, „Kg“, „Wdh.“ (und „RIR“, falls eingeschaltet) stehen. Eine Satzzeile SHALL links das Satzlabel im Kreis (Nummer, W oder D), dann die Eingabefelder als graue Felder und rechts einen Statuskreis zeigen. Ein Tipp auf das Satzlabel öffnet das Satzmenü (Satzart, Notiz, Duplizieren, Verschieben, Entfernen). Eine Satznotiz steht nur, wenn es eine gibt, als Zeile darunter. Spalten richten sich nach dem Übungstyp. Platzhalter-Vorwerte sind klar von eingetragenen Werten unterschieden.

#### Scenario: Zeile mit Vorwert und Eintrag
- **GIVEN** Satz 1 ist mit 20 kg × 6 eingetragen, Satz 2 zeigt den Vorwert 15 × 7
- **WHEN** die Übungskarte angezeigt wird
- **THEN** erscheinen 20 und 6 halbfett in Primärtext, 15 und 7 normal in Sekundärtext, und die Labels Kg und Wdh. stehen nur einmal über den Sätzen

#### Scenario: Reines Körpergewicht
- **GIVEN** eine Übung vom Typ reines Körpergewicht
- **WHEN** ihre Satzzeile angezeigt wird
- **THEN** fehlt die Spalte „Kg“ und „Wdh.“ rückt nach links

### Requirement: Übungsauswahl

Die Übungsauswahl SHALL als Sheet mit dem Standard-Kopf (Schließen links, Titel mittig, „+“ für eine neue Übung rechts) erscheinen, mit einem Suchfeld, direkt darunter dem Umschalter „Normal | Superset“ und einer Liste der Körperregionen mit Pfeilen; „Ohne Muskelzuordnung“ steht nur da, wenn es solche Übungen gibt. Im Superset-Modus sind mehrere Übungen markierbar; unten steht dann „Als Superset hinzufügen“, aktiv ab zwei Übungen.

#### Scenario: Supersatz wählen
- **GIVEN** die Übungsauswahl im Modus „Superset“
- **WHEN** der Nutzer in den Regionen „Arme“ und „Brust“ je eine Übung markiert und „Als Superset hinzufügen“ tippt
- **THEN** werden beide Übungen als Superset hinzugefügt

#### Scenario: Umschalter unter dem Suchfeld
- **GIVEN** die Übungsauswahl ist offen
- **WHEN** der Nutzer sie betrachtet
- **THEN** steht „Normal | Superset“ unter dem Suchfeld und über „Zuletzt verwendet“

#### Scenario: Superset mit nur einer Übung
- **GIVEN** die Übungsauswahl im Modus „Superset“
- **WHEN** der Nutzer erst eine Übung markiert hat
- **THEN** ist „Als Superset hinzufügen“ deaktiviert

### Requirement: Satzlabel übernimmt Vorwerte

Der Statuskreis rechts in der Satzzeile SHALL eine Trefferfläche von mindestens 44 × 44 pt haben und nur dann tippbar sein, wenn ein Vorwert mindestens ein leeres Feld des Satzes füllen würde; sonst ist er für VoiceOver nur Anzeige. Die Übernahme SHALL mit leichter Haptik und Ansage bestätigt werden.

#### Scenario: Kein Vorwert vorhanden
- **GIVEN** Satz 1 hat keinen Vorwert
- **WHEN** VoiceOver den Statuskreis erreicht
- **THEN** liest es „Satz 1“ ohne Button-Eigenschaft, und ein Tipp ändert nichts

### Requirement: Vollständiger Satz wird bestätigt

Wird ein Satz durch eine Eingabe vollständig, MUST die App leichte Haptik geben, „Übung: Satz N erfasst“ ansagen, die Zeile getönt hinterlegen und den Statuskreis als gefüllten Haken in Akzentfarbe zeigen. Tippt der Nutzer den Statuskreis, während ein Feld desselben Satzes offen ist, MUST die App zuerst dessen Text speichern und die Tastatur schließen. Ein erfasster Satz, der genau die Vorwerte ohne RIR und Notiz enthält, SHALL sich per Tipp auf den Haken wieder öffnen; innerhalb von 500 ms nach dem Erfassen nicht, damit ein Doppeltipp ihn nicht sofort zurücknimmt.

#### Scenario: Satz wird vollständig
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und keine Wiederholungen
- **WHEN** der Nutzer 8 Wiederholungen einträgt
- **THEN** gibt die App leichte Haptik, sagt „Bankdrücken: Satz 1 erfasst“ an, tönt die Zeile und zeigt den Haken von Satz 1

#### Scenario: Versehentlich übernommenen Satz wieder öffnen
- **GIVEN** Satz 2 wurde per Statuskreis mit den Vorwerten 80 kg × 8 erfasst
- **WHEN** der Nutzer eine Sekunde später den Haken erneut tippt
- **THEN** ist Satz 2 wieder offen und zeigt 80 kg × 8 als Vorwert

### Requirement: Trefferflächen der Übungskarte

Satzlabel, Statuskreis, Satzfelder und „Satz hinzufügen“ der Übungskarte SHALL mindestens 44 pt groß sein. Bei Textgröße 1,3 und 2 MUST die Satzzeile ohne Überlauf bleiben; Felder und Satzkreis wachsen mit der Schrift.

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2
- **WHEN** ein Training mit Satzzeilen angezeigt wird
- **THEN** läuft keine Satzzeile über, und das Satzlabel ist mindestens 44 pt groß

### Requirement: Plan- und Wiederholen-Ansichten

Der Planeditor SHALL einen großen Titel, darunter einen ruhigen Knopf „Training beginnen“, eine Karte mit Name und Notizen, die Wahl „Gewichte übernehmen aus“ mit den Haken-Zeilen „Letztem Training der Übung“ und „Letztem Training mit diesem Plan“ sowie je eine Karte pro Eintrag mit Satzanzahl und „+ Übung hinzufügen“ zeigen. „Training wiederholen“ ist ein Sheet mit „Training beginnen“ und den Vorwertquellen „Aktuellste“, „Wiederholtes Training“ sowie, nur bei einem Training aus einem Plan, „Trainingsplan“, mit Haken an der gewählten.

#### Scenario: Vorwertquelle beim Wiederholen
- **GIVEN** das Sheet „Training wiederholen“ für ein Training vom 9. Oktober
- **WHEN** der Nutzer „Wiederholtes Training“ wählt und „Training beginnen“ tippt
- **THEN** startet ein neues Training, dessen Platzhalter die Werte vom 9. Oktober zeigen

### Requirement: Aktive Session minimieren statt pausieren

Eine aktive Session MUST keine Pausenfunktion besitzen. Der Nutzer SHALL sie minimieren können; die App zeigt dann eine kompakte Leiste mit Titel, Trainingszeit seit Start und dem nächsten offenen Satz, über die das Training wieder geöffnet wird. Der nächste offene Satz ist der erste nicht erfasste Satz der ersten unvollständigen Übung („Kniebeuge · Satz 2 von 3“); sind alle Sätze erfasst, entfällt diese Zeile.

#### Scenario: Minimieren und andere Bereiche nutzen
- **GIVEN** ein aktives Training ist geöffnet
- **WHEN** der Nutzer es minimiert und ein historisches Training ansieht
- **THEN** bleibt das aktive Training unverändert aktiv, die kompakte Leiste zeigt die weiterlaufende Trainingszeit und ein Tipp darauf öffnet es wieder

#### Scenario: App-Neustart während aktiver Session
- **GIVEN** ein aktives Training ist lokal gespeichert
- **WHEN** die App beendet und neu gestartet wird
- **THEN** wird das Training mit seinem zuletzt gespeicherten Stand und der aus der Startzeit berechneten Trainingszeit wiederhergestellt

#### Scenario: Nächster Satz in der Leiste
- **GIVEN** im Training „Ganzkörper A“ ist Satz 1 von 3 der Kniebeuge erfasst
- **WHEN** der Nutzer das Training minimiert
- **THEN** zeigt die Leiste „Ganzkörper A“, „Kniebeuge · Satz 2 von 3“ und die Trainingszeit

#### Scenario: Alle Sätze erfasst
- **GIVEN** alle Sätze des Trainings sind erfasst
- **WHEN** der Nutzer das Training minimiert
- **THEN** zeigt die Leiste Titel und Trainingszeit ohne Zeile für den nächsten Satz

### Requirement: Training beenden mit Fehlwerte-Dialog

Beim Beenden MUST das System prüfen, ob Sätze fehlende Pflichtwerte haben. Gibt es solche Sätze, SHALL ein Dialog mit dem Titel „n Sätze ohne Werte“ (bzw. „1 Satz ohne Werte“) erscheinen und darunter ohne erklärenden Absatz je Übung die offenen Sätze nennen (höchstens vier Übungen, danach „und k weitere“). Er bietet „Vorwerte übernehmen“ als Standardaktion, „Ohne Werte beenden“ als destruktive Aktion und „Weitertrainieren“ zum Abbrechen an. Ohne fehlende Werte wird direkt beendet.

#### Scenario: Vorwerte übernehmen
- **GIVEN** ein Satz ohne Wiederholungen und mit vorhandenem Vorwert 100 kg × 8
- **WHEN** der Nutzer beendet und „Vorwerte übernehmen“ wählt
- **THEN** werden nur die leeren Felder mit 100 kg beziehungsweise 8 gefüllt, bereits eingetragene Werte bleiben unverändert und die Endzeit wird gesetzt

#### Scenario: Vorwert fehlt bei Übernahme
- **GIVEN** ein leerer Satz ohne passenden Vorwert
- **WHEN** der Nutzer „Vorwerte übernehmen“ wählt
- **THEN** bleiben dessen Felder leer und es wird weder 0 noch ein geschätzter Wert eingesetzt

#### Scenario: Trotzdem beenden
- **GIVEN** Sätze mit fehlenden Werten
- **WHEN** der Nutzer „Ohne Werte beenden“ wählt
- **THEN** wird die Endzeit gesetzt und die fehlenden Werte bleiben leer

#### Scenario: Weitertrainieren
- **GIVEN** der Fehlwerte-Dialog ist offen
- **WHEN** der Nutzer „Weitertrainieren“ wählt
- **THEN** bleibt das Training ohne Endzeit aktiv und unverändert

#### Scenario: Offene Sätze je Übung
- **GIVEN** Kniebeuge mit offenem Satz 3 und Rudern mit drei leeren Sätzen
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** zeigt der Dialog „4 Sätze ohne Werte“, darunter „Kniebeuge: Satz 3“ und „Rudern: alle 3 Sätze“ und die Aktionen „Vorwerte übernehmen“ (Standard), „Ohne Werte beenden“ (destruktiv) und „Weitertrainieren“ (Abbrechen)

#### Scenario: Fehlwerte-Dialog bei großer Schrift
- **GIVEN** Textgröße 2 und Sätze mit fehlenden Werten
- **WHEN** der Fehlwerte-Dialog erscheint
- **THEN** sind Titel, Liste und Aktionen vollständig lesbar, und keine Knopfbeschriftung bricht mitten im Wort um

### Requirement: Fehlwerte-Dialog und Zusammenfassung

Der Fehlwerte-Dialog SHALL wie in „Training beenden mit Fehlwerte-Dialog“ aufgebaut sein: ein Titel mit der Zahl der Sätze ohne Werte, die Liste je Übung, keine Erklärung und die Aktionen „Vorwerte übernehmen“, „Ohne Werte beenden“ und „Weitertrainieren“. Die Zusammenfassung zeigt eine Illustration, einen motivierenden Titel, „Dein n. Training · m. diese Woche“, eine Karte mit Volumen, Sätzen, Wiederholungen und bestem Satz je Übung sowie „Noch nicht fertig? Training fortsetzen“.

#### Scenario: Zusammenfassung
- **GIVEN** das 248. Training des Nutzers, das 4. in dieser Woche, wurde gerade beendet
- **WHEN** die Zusammenfassung erscheint
- **THEN** zeigt sie „Dein 248. Training · 4. diese Woche“ und über „Noch nicht fertig? Training fortsetzen“ kann das Training wieder geöffnet werden, wobei die Endzeit entfernt wird

#### Scenario: Ein Satz ohne Werte
- **GIVEN** ein aktives Training, in dem nur bei einem Satz die Wiederholungen fehlen
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** heißt der Dialog „1 Satz ohne Werte“, und unter dem Titel steht nur die Liste ohne erklärenden Absatz

### Requirement: Übungen umordnen, ersetzen und entfernen

Der Nutzer SHALL Blöcke in einer eigenen Ansicht per Ziehgriff umordnen und dort entfernen können. Über das Blockmenü kann eine Übung durch eine andere ersetzt werden; erfasste Satzwerte bleiben dabei erhalten. Die Auswahl beim Ersetzen folgt „Alternativen beim Ersetzen“. Nach dem Tausch bestätigt die App „Ersetzt durch …“.

#### Scenario: Reihenfolge ändern
- **GIVEN** die Blöcke Bankdrücken, Rudern, Kniebeuge
- **WHEN** der Nutzer Kniebeuge an die erste Position zieht und bestätigt
- **THEN** lautet die gespeicherte Reihenfolge Kniebeuge, Bankdrücken, Rudern

#### Scenario: Übung ersetzen
- **GIVEN** ein Block „Langhantel-Bankdrücken“ mit zwei erfassten Sätzen
- **WHEN** der Nutzer die Übung durch „Kurzhantel-Bankdrücken“ ersetzt
- **THEN** zeigt der Block die neue Übung mit denselben zwei Satzwerten und die Vorwerte beziehen sich auf die neue Übung

### Requirement: Zahleneingabe mit Navigationsleiste

Beim Fokus auf ein Zahlenfeld SHALL über der Ziffernblock-Tastatur eine Leiste mit „zurück“, „weiter“ und „fertig“ sowie einem Button zum Ausblenden der Tastatur erscheinen. „Weiter“ springt von Kg zu Wdh. und von Wdh. zum Kg-Feld des nächsten Satzes. Darüber bleibt die kompakte Timerleiste sichtbar. Ein Tipp in ein Zahlenfeld ohne Fokus sowie „weiter“ und „zurück“ MUST den Wert im Zielfeld markieren, damit eine neue Zahl ihn ersetzt; ein von iOS wiederhergestellter Fokus markiert nichts. Kehrt die App nach dem Sperren oder einem App-Wechsel zurück, MUST das zuvor fokussierte Feld den Fokus behalten, wenn beim Verlassen die Tastatur offen war; sonst MUST kein Feld den Fokus haben.

#### Scenario: Durch Sätze navigieren
- **GIVEN** das Wdh.-Feld von Satz 1 ist fokussiert und 6 ist eingetragen
- **WHEN** der Nutzer „weiter“ tippt
- **THEN** wird das Kg-Feld von Satz 2 fokussiert und der Wert 6 ist gespeichert

#### Scenario: Rückkehr mit offener Tastatur
- **GIVEN** das Kg-Feld von Satz 1 ist fokussiert und die Tastatur ist offen
- **WHEN** der Nutzer das iPhone sperrt und über die Live Activity zurückkehrt
- **THEN** hat das Kg-Feld weiter den Fokus und die Leiste mit dem Button zum Ausblenden der Tastatur ist sichtbar

#### Scenario: Rückkehr ohne offene Tastatur
- **GIVEN** ein Zahlenfeld hat den Fokus, die Tastatur ist aber nicht sichtbar
- **WHEN** die App zurückkehrt
- **THEN** hat kein Feld den Fokus und iOS blendet keine Tastatur ein

#### Scenario: Wert beim Antippen ersetzen
- **GIVEN** Satz 2 zeigt 80 kg
- **WHEN** der Nutzer das Kg-Feld antippt und 82,5 eingibt
- **THEN** steht 82,5 kg im Feld und nicht 8082,5

## ADDED Requirements

### Requirement: Trainingsmenü mit Zustand

Das Menü „…“ eines Trainings SHALL ein Sheet „Optionen“ sein: unter „Aktionen“ zuerst („Als Trainingsplan speichern“, „Übungen neu anordnen“, „Titel ändern“), dann unter „Anzeige“ Einstellungen mit sichtbarem Zustand – Schalter „RIR anzeigen“ und „Details in Live-Aktivität“, „Aufwärmhinweis“ und „Gewichtseinheit“ mit ihrem Wert – und am Ende „Training löschen“ als rote Zeile mit Bestätigung. Schalter wirken sofort, das Sheet bleibt offen.

#### Scenario: RIR einschalten
- **GIVEN** ein aktives Training ohne RIR-Spalte
- **WHEN** der Nutzer im Menü „RIR anzeigen“ einschaltet
- **THEN** zeigt die Übungskarte die Spalte „RIR“ und das Menü bleibt offen

### Requirement: Neues Training aus dem Trainings-Tab

Oben rechts im Trainings-Tab SHALL auf allen Segmenten „+“ (VoiceOver „Training hinzufügen“) ein Pull-down-Menü mit „Leeres Training starten“ und „Cardio starten“ öffnen; ohne Cardio startet „+“ direkt ein leeres Training. Das Satzmenü öffnet als Pull-down an der Satznummer. Unter „Pläne“ stehen „Rhythmus“ als Zeile und „Neuer Plan“ als letzte Zeile der Liste.

#### Scenario: Cardio starten
- **GIVEN** der Trainings-Tab mit verfügbarem Cardio
- **WHEN** der Nutzer „+“ und dann „Cardio starten“ tippt
- **THEN** öffnet sich das Sheet „Cardio starten“ direkt aus dem Pull-down

### Requirement: Leiste des Trainings-Tabs

Der Trainings-Tab SHALL in allen Segmenten dieselbe Leiste zeigen: rechts „+“, links den Textknopf „Bearbeiten“ bzw. „Fertig“ nur dort und nur dann, wo der Inhalt bearbeitbar ist (Tagebuch mit Einträgen, Pläne mit Plänen), immer an derselben Stelle. Die Planliste MUST kein eigenes „Bearbeiten“ neben ihrer Überschrift zeigen.

#### Scenario: Gleiche Leiste in allen Segmenten
- **GIVEN** ein Tagebucheintrag und ein Plan
- **WHEN** der Nutzer zwischen Tagebuch, Pläne und Statistik wechselt
- **THEN** steht „+“ immer am selben Ort, „Bearbeiten“ links in Tagebuch und Pläne an derselben Stelle und in Statistik nicht

#### Scenario: Leeres Tagebuch
- **GIVEN** das Tagebuch hat keine Einträge
- **WHEN** der Nutzer es öffnet
- **THEN** steht links kein „Bearbeiten“, und „+“ steht rechts

### Requirement: Position beim Wiederöffnen

Beim Wiederöffnen eines minimierten Trainings MUST der Trainingsscreen an der zuletzt gesehenen Position stehen. Klappt dabei eine Übung zu, die beim Verlassen offen stand, oder gibt es keine gemerkte Position, SHALL er bei einem Training mit erfassten Sätzen zur ersten unvollständigen Übung springen. Die Position gilt nur im Speicher und verfällt beim Beenden, Löschen oder Wechsel des Trainings.

#### Scenario: Position beim Wiederöffnen
- **GIVEN** der Nutzer hat bis zur dritten Übung gescrollt und das Training minimiert
- **WHEN** er es über die kompakte Leiste wieder öffnet
- **THEN** steht der Trainingsscreen wieder bei der dritten Übung

#### Scenario: Erledigte Übung klappt beim Wiederöffnen zu
- **GIVEN** der Nutzer hat den letzten Satz der Kniebeuge erfasst, Kniebeuge steht noch offen, und er minimiert das Training
- **WHEN** er es über die kompakte Leiste wieder öffnet
- **THEN** ist Kniebeuge zugeklappt und der Trainingsscreen steht bei der ersten unvollständigen Übung

### Requirement: Alternativen beim Ersetzen

Die Auswahl beim Ersetzen SHALL im Kopf „<Übung> ersetzen“ heißen, die Übung selbst nicht anbieten und oben „Alternativen“ zeigen: mit mindestens einem erfassten Satz trainierte Übungen mit denselben Hauptmuskeln, in der Rangfolge der Alternativen-Abfrage. Alle Zeilen zeigen beim Ersetzen „Hauptmuskel · Gerät“; bei Alternativen ist es ein gemeinsamer Hauptmuskel, ersatzweise ein anderer gemeinsamer Muskel. Ohne Muskelzuordnung, ohne passende Historie und beim Suchen entfällt der Abschnitt.

#### Scenario: Alternativen beim Ersetzen
- **GIVEN** Langhantel-Bankdrücken (Brust) im Training und Kurzhantel-Bankdrücken (Brust, Kurzhantel) mit erfassten Sätzen in der Historie
- **WHEN** der Nutzer im Blockmenü „Ersetzen“ wählt
- **THEN** heißt das Sheet „Langhantel-Bankdrücken ersetzen“, und unter „Alternativen“ steht Kurzhantel-Bankdrücken mit „Brust · Kurzhantel“
- **AND** Langhantel-Bankdrücken fehlt in der Auswahl

#### Scenario: Suchen beim Ersetzen
- **GIVEN** die Auswahl beim Ersetzen zeigt „Alternativen“
- **WHEN** der Nutzer etwas ins Suchfeld eingibt
- **THEN** entfällt der Abschnitt „Alternativen“, und jede Trefferzeile zeigt „Hauptmuskel · Gerät“

### Requirement: Erledigte Übungen zusammenklappen

Im laufenden Training SHALL eine Übung, deren Sätze alle erfasst sind, zu einer Zeile mit Haken, Name, „n/n Sätze“ und den erfassten Werten in Kurzform zusammenklappen; ein Tipp klappt sie auf. Sie MUST NOT im Moment ihres letzten Hakens zuklappen, sondern erst, wenn danach in einer anderen Übung etwas geändert oder das Training wieder geöffnet wird; die bearbeitete Übung bleibt dabei an ihrer Stelle im Bild. Leere und beendete Trainings klappen nichts zu.

#### Scenario: Letzter Satz klappt nicht sofort zu
- **GIVEN** Kniebeuge mit zwei von drei erfassten Sätzen
- **WHEN** der Nutzer Satz 3 erfasst
- **THEN** bleibt Kniebeuge offen

#### Scenario: Zuklappen nach Änderung in einer anderen Übung
- **GIVEN** Kniebeuge ist mit 95 kg × 8, 7 und 8 vollständig erfasst und steht noch offen
- **WHEN** der Nutzer danach in Bankdrücken einen Wert einträgt
- **THEN** zeigt Kniebeuge die Zeile „Kniebeuge · 3/3 Sätze · 95 kg × 8, 7, 8“
- **AND** Bankdrücken bleibt an derselben Bildschirmstelle

#### Scenario: Zahlenleiste überspringt zugeklappte Übungen
- **GIVEN** Kniebeuge ist zugeklappt und steht zwischen Bankdrücken und Rudern
- **WHEN** der Nutzer im Wdh.-Feld des letzten Bankdrück-Satzes „weiter“ tippt
- **THEN** wird das Kg-Feld des ersten Rudern-Satzes fokussiert, und Kniebeuge bleibt zugeklappt

#### Scenario: Zugeklappte Übung aufklappen
- **GIVEN** Kniebeuge ist zugeklappt
- **WHEN** der Nutzer die Zeile antippt
- **THEN** zeigt Kniebeuge wieder alle Sätze
