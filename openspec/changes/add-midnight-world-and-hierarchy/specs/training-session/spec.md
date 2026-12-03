## MODIFIED Requirements

### Requirement: Vorwerte als Platzhalter

Leere Satzfelder SHALL den positionsgleichen Satz desselben Satztyps der Vorwertquelle zeigen: im aktuellen Satz (erster offener) voll in Geist Mono halbfett und Textfarbe als Entwurf, darunter „zuletzt 95 × 8“, in späteren Sätzen als Platzhalter in Geist Mono Regular und Platzhalterfarbe. Vorwerte MUST NOT gespeichert werden, bis der Nutzer sie einträgt, den Haken tippt oder sie beim Beenden übernimmt; „Ohne Werte beenden“ verwirft den Entwurf.

#### Scenario: Platzhalter anzeigen
- **GIVEN** das letzte Training mit Bankdrücken enthielt 100 kg × 8 und 100 kg × 7
- **WHEN** ein neues Training mit zwei leeren Bankdrück-Sätzen geöffnet wird
- **THEN** zeigt Satz 1 den Entwurf 100 × 8 halbfett mit „zuletzt 100 × 8“ darunter, Satz 2 den blassen Platzhalter 100 × 7, und die gespeicherten Werte beider Sätze bleiben leer

#### Scenario: Platzhalter per Tipp übernehmen
- **GIVEN** der aktuelle Satz zeigt den Entwurf 100 × 8
- **WHEN** der Nutzer auf das Statusfeld rechts in der Zeile tippt
- **THEN** werden 100 kg und 8 Wiederholungen als eigene Werte gespeichert, und der Entwurf rückt zum nächsten offenen Satz

#### Scenario: Keine Vorwerte vorhanden
- **GIVEN** es gibt kein früheres Training mit dieser Übung
- **WHEN** ein Satz angezeigt wird
- **THEN** bleiben die Felder leer, es steht kein „zuletzt …“ darunter und das Statusfeld ist nicht tippbar

#### Scenario: Beenden verwirft den Entwurf
- **GIVEN** der einzige offene Satz zeigt den Entwurf 95 × 8 und nichts ist eingetragen
- **WHEN** der Nutzer „Beenden“ und im Fehlwerte-Dialog „Ohne Werte beenden“ tippt
- **THEN** zählt der Dialog den Satz als „1 Satz ohne Werte“, und nach dem Beenden bleiben Gewicht und Wiederholungen des Satzes leer

### Requirement: Kopf des Trainingsscreens

Ein aktives Training SHALL oben links die Werkzeugtaste Minimieren (⌄), daneben die Laufzeit in Akzenttext und rechts Timer, Menü und die tonale Kopftaste „Beenden“ zeigen, alle auf dem 16-pt-Rand. Sein Menü „…“ beginnt mit „Startzeit ändern“ und „Notiz“. Die Signalfläche MUST der Aktion des Moments gehören („Pause starten“ bzw. Pausenleiste), nicht dem Ausgang. Ein Tipp auf den großen Titel im Inhalt ändert ihn. Ein historisches Training zeigt Schließen (X), Titel mit Datum und das Menü.

#### Scenario: Historisches Training öffnen
- **GIVEN** ein abgeschlossenes Training vom 15. Oktober
- **WHEN** der Nutzer es im Tagebuch öffnet
- **THEN** zeigt der Kopf die Werkzeugtaste Schließen, den Titel mit „Do. 15.10.“ und das Menü, aber keine Taste „Beenden“

#### Scenario: Kopf eines gerade gestarteten Trainings
- **GIVEN** ein aktives Training wurde gerade gestartet
- **WHEN** der Trainingsscreen erscheint
- **THEN** zeigt der Kopf „0:00“ und „Beenden“ als tonale Taste ohne Signalfläche

#### Scenario: Startzeit über das Menü ändern
- **GIVEN** ein laufendes Training
- **WHEN** der Nutzer „…“ und dann „Startzeit ändern“ tippt
- **THEN** öffnet sich das Sheet „Startzeit“ mit „Datum“ und „Uhrzeit“, und über den Übungen stehen keine Meta-Chips

#### Scenario: Laufzeit in Mitternacht
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus und ein laufendes Training
- **WHEN** der Trainingsscreen erscheint
- **THEN** steht die Laufzeit im Kopf in Akzenttext (Mint), in Graphit in Textfarbe

### Requirement: Metadatenkarte

Unter dem Titel eines beendeten Trainings SHALL eine Reihe Meta-Chips stehen: „Start 18:53“ und „Ende 19:40“ mit Uhr und „Notiz“ mit Sprechblase; sie öffnen die vorhandenen Editoren. Im laufenden Training stehen Startzeit und Notiz im Menü „…“, eine vorhandene Notiz als Zeile unter dem Titel. Antippen einer Zeit öffnet ein Sheet mit den Zeilen „Datum“ und „Uhrzeit“, deren Kalender bzw. Uhrzeit unter der Zeile aufklappt; „Fertig“ übernimmt.

#### Scenario: Startzeit ändern
- **GIVEN** die Meta-Chips eines beendeten Trainings mit „Start 18:53“
- **WHEN** der Nutzer „Start 18:53“ antippt, unter „Uhrzeit“ eine neue Zeit wählt und „Fertig“ tippt
- **THEN** zeigt der Chip den neuen Wert und die Trainingsdauer im Tagebuch passt sich an

#### Scenario: Notiz im laufenden Training
- **GIVEN** ein laufendes Training ohne Notiz
- **WHEN** der Nutzer über „…“ und „Notiz“ den Text „Knie warm“ einträgt und „Fertig“ tippt
- **THEN** ist die Notiz gespeichert und steht als Zeile unter dem Titel; ein Tipp darauf öffnet sie wieder

### Requirement: Übungskarte

Jeder Übungsblock SHALL eine Karte sein mit Name, Stammnotiz in kleinem Sekundärtext, „…“-Menü (Verlauf, Graph, Rekorde), Spaltenüberschrift, Satzzeilen und am Ende den gleichrangigen Zeilenaktionen „+ Satz hinzufügen“ und „Übungsnotiz“ (Sprechblase, 500). „Übungsnotiz“ öffnet die Notiz der Übung für dieses Training; eine vorhandene steht unter dem Namen und öffnet sich per Tipp. Passen beide nicht nebeneinander, steht „Übungsnotiz“ darunter. Supersets bilden eine Gruppe mit A/B.

#### Scenario: Fußzeilenaktionen
- **GIVEN** eine Übungskarte „Beinbeuger“
- **WHEN** der Nutzer ihr „…“-Menü öffnet und „Rekorde“ wählt
- **THEN** öffnen sich die persönlichen Rekorde von „Beinbeuger“ in einem Sheet

#### Scenario: Notiz zur Übung ohne Umweg
- **GIVEN** eine Übungskarte „Bankdrücken“ ohne Notiz auf 390 pt
- **WHEN** der Nutzer rechts neben „Satz hinzufügen“ „Übungsnotiz“ tippt, „Schulter zwickt“ einträgt und „Fertig“ tippt
- **THEN** ist die Notiz nur für dieses Training gespeichert und steht unter „Bankdrücken“; ein Tipp darauf öffnet sie wieder, die Stammnotiz des Katalogs bleibt unverändert

#### Scenario: Notiz-Aktion bei großer Schrift
- **GIVEN** dieselbe Karte auf 320 pt bei Textgröße 1,3 oder 2,0
- **WHEN** das Training angezeigt wird
- **THEN** steht „Übungsnotiz“ unter „Satz hinzufügen“, und nichts läuft über

### Requirement: Satzzeile

Über den Sätzen einer Übung SHALL einmal die Spaltenköpfe „Satz“, „Kg“, „Wdh.“ (und „RIR“) als Kennungen stehen. Eine Satzzeile zeigt links die Satznummer als Pull-down-Taste (Feld mit Ziffer und Menüpfeil; beim aktuellen Satz 1,5-pt-Rahmen und Ziffer in Textfarbe, ohne Signal), dann die Eingabefelder und rechts das Statusfeld (40 pt). Eine Satznotiz steht nur, wenn es eine gibt, unter der Zeile. Spalten richten sich nach dem Übungstyp.

#### Scenario: Zeile mit Vorwert und Eintrag
- **GIVEN** Satz 1 ist mit 20 kg × 6 eingetragen, Satz 2 ist der aktuelle und Satz 3 zeigt den Vorwert 15 × 7
- **WHEN** die Übungskarte angezeigt wird
- **THEN** erscheinen 20 und 6 halbfett in Primärtext ohne Feldfläche, 15 und 7 in Satz 3 normal in Platzhalterfarbe, und die Kennungen Kg und Wdh. stehen nur einmal über den Sätzen

#### Scenario: Reines Körpergewicht
- **GIVEN** eine Übung vom Typ reines Körpergewicht
- **WHEN** ihre Satzzeile angezeigt wird
- **THEN** fehlt die Spalte „Kg“ und „Wdh.“ rückt nach links

#### Scenario: Aktuelle Satznummer ohne Signal
- **GIVEN** eine Übung mit fünf Sätzen, von denen vier erledigt sind, und keine Pause läuft
- **WHEN** das Training angezeigt wird
- **THEN** steht die Nummer des fünften Satzes auf dem Feld mit Rahmen in Textfarbe, Signal tragen nur die vier Haken (eine Gruppe) und „Pause starten“

### Requirement: Vollständiger Satz wird bestätigt

Wird ein Satz durch eine Eingabe vollständig, MUST die App leichte Haptik geben, „Übung: Satz N erfasst“ ansagen, die Werte ohne Feldfläche auf der erledigten Tönung zeigen und das Statusfeld als gefülltes Signalquadrat mit Tintenhaken zeigen. Die Tönung ist nur in Mitternacht sichtbar. Ein erfasster Satz mit genau den Vorwerten ohne RIR und Notiz SHALL sich per Tipp auf den Haken wieder öffnen, nicht innerhalb von 500 ms nach dem Erfassen, damit ein Doppeltipp ihn nicht sofort zurücknimmt.

#### Scenario: Satz wird vollständig
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und keine Wiederholungen
- **WHEN** der Nutzer 8 Wiederholungen einträgt
- **THEN** gibt die App leichte Haptik, sagt „Bankdrücken: Satz 1 erfasst“ an und zeigt den Haken von Satz 1 als gefülltes Signalquadrat

#### Scenario: Versehentlich übernommenen Satz wieder öffnen
- **GIVEN** Satz 2 wurde per Statusfeld mit den Vorwerten 80 kg × 8 erfasst
- **WHEN** der Nutzer eine Sekunde später den Haken erneut tippt
- **THEN** ist Satz 2 wieder offen und zeigt 80 kg × 8 als Vorwert

#### Scenario: Fehlerzeile auf der Tönung
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus, auch mit „Kontrast erhöhen“, und ein erfasster Satz
- **WHEN** der Nutzer in sein Gewichtsfeld „abc“ eingibt
- **THEN** steht „Kein gültiges Gewicht“ mit Fehlersymbol auf der Tönung der Zeile und erreicht mindestens 4,5:1

## ADDED Requirements

### Requirement: Aktive Übung als Jetzt-Karte

Die Übung mit dem aktuellen Satz (erster offener Satz des laufenden Trainings) SHALL die Jetzt-Karte sein: Kante in Textfarbe, darüber der Kicker „SATZ 3 VON 4“, der Name groß als Überschrift und, solange keine Pause läuft, der Glow. Läuft eine Pause, trägt die Pausenleiste den Glow.

#### Scenario: Aktive Übung als Jetzt-Karte
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus und Bankdrücken mit drei Sätzen, Satz 1 erledigt
- **WHEN** keine Pause läuft
- **THEN** steht über „Bankdrücken“ der Kicker „SATZ 2 VON 3“ in Mint, die Karte trägt den einzigen Glow des Screens, und VoiceOver liest „Satz 2 von 3“ und „Bankdrücken“ als Überschrift

#### Scenario: Glow wandert ins Pausenfenster
- **GIVEN** die aktive Übung trägt den Glow
- **WHEN** eine Pause startet
- **THEN** trägt die Pausenleiste den Glow und die Übungskarte keinen mehr; nach dem Ende der Pause kehrt er auf die Karte zurück

### Requirement: Satzmenü an der Satznummer

Ein Tipp auf die Satznummer SHALL das Satzmenü mit Satzart, „Notiz zum Satz“, Duplizieren, Verschieben und Entfernen öffnen. Die Taste MUST mindestens 44 × 44 pt Trefferfläche haben; Ziffer und Menüpfeil wachsen mit der Textgröße bis zum 1,5-fachen. VoiceOver nennt sie „Satzmenü“ mit dem Hinweis „Satz 1: Art, Notiz, Duplizieren, Entfernen“. Ein Satz mit Notiz trägt oben rechts an der Taste ein kleines Notiz-Symbol, der Hinweis endet dann mit „mit Notiz“.

#### Scenario: Satzmenü erkennbar mit Notiz zum Satz
- **GIVEN** Satz 1 von Bankdrücken ohne Notiz
- **WHEN** der Nutzer die Nummer mit dem Menüpfeil tippt und „Notiz zum Satz“ wählt
- **THEN** öffnet sich der Editor „Notiz zum Satz“, und die gespeicherte Notiz steht unter der Zeile von Satz 1

#### Scenario: Menüpfeil wächst mit der Schrift
- **GIVEN** ein laufendes Training bei Textgröße 2,0
- **WHEN** die Satzzeilen erscheinen
- **THEN** ist der Menüpfeil 1,5-mal so groß wie bei Textgröße 1, die Trefferfläche der Satznummer mindestens 44 × 44 pt, und nichts läuft über

#### Scenario: Satz mit Notiz
- **GIVEN** Satz 2 von Bankdrücken hat die Notiz „Griff eng“
- **WHEN** das Training angezeigt wird
- **THEN** trägt die Nummer von Satz 2 das Notiz-Symbol, Satz 1 nicht, und VoiceOver hört bei Satz 2 „mit Notiz“

### Requirement: Notiz zum aktuellen Satz

Unter dem aktuellen Satz SHALL neben „zuletzt 95 × 8“ die leise Zeilenaktion „Notiz zum Satz“ (Sprechblase, 500) stehen, ohne Vorwert allein; passt sie nicht daneben, steht sie darunter. Sie öffnet den Editor der Satznotiz. Hat der Satz schon eine Notiz, MUST die Aktion fehlen: Die Notiz steht unter der Zeile und öffnet sich per Tipp. Andere Sätze erreichen ihre Notiz über das Satzmenü.

#### Scenario: Satznotiz ohne Umweg
- **GIVEN** ein laufendes Training, Satz 1 von Bankdrücken ist der aktuelle und hat keine Notiz
- **WHEN** der Nutzer unter der Zeile „Notiz zum Satz“ tippt, „Letzte Wdh. mit Hilfe“ einträgt und „Fertig“ tippt
- **THEN** ist die Notiz an Satz 1 gespeichert und steht unter seiner Zeile, und die Aktion „Notiz zum Satz“ entfällt

#### Scenario: Nur am aktuellen Satz
- **GIVEN** Bankdrücken mit zwei offenen Sätzen
- **WHEN** das Training angezeigt wird
- **THEN** trägt nur Satz 1 die Aktion „Notiz zum Satz“, rechts neben „zuletzt 95 × 8“

#### Scenario: Notiz zum Satz bei großer Schrift
- **GIVEN** ein laufendes Training auf 320 pt bei Textgröße 1,3 oder 2,0
- **WHEN** der aktuelle Satz erscheint
- **THEN** ist „Notiz zum Satz“ vollständig im Bild, und nichts läuft über
