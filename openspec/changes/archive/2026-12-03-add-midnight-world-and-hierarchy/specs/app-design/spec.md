## RENAMED Requirements

- FROM: `### Requirement: Auswahl als Umkehrung`
- TO: `### Requirement: Auswahl mit Rahmen`

## MODIFIED Requirements

### Requirement: Farbrollen

Die App SHALL Farben ausschließlich über benannte Rollen verwenden: Seite, Panel, Feld, Kante, Trenner, Spur, Steuerkontur, Primär-, Sekundär- und Platzhaltertext, Akzent, Signal mit Signal-Inhalt, Akzenttext, Kicker, Info, die drei Makrofarben, erledigte Tönung, Auswahlfläche und -rahmen, Warnung und Destruktiv. Jede Farbwelt hat eine Familie von Neutralen und einen Stil: Graphit (warm, dunkel mit Akzent), Iris (warm, flach) oder Mitternacht (blau, Tiefe). Panels grenzt eine feine Kante ab.

#### Scenario: Dunkelmodus-Grundfarben
- **GIVEN** die Farbwelt Graphit und der Dunkelmodus sind aktiv
- **WHEN** ein beliebiger Hauptbereich angezeigt wird
- **THEN** ist die Seite fast schwarz und warm, Panels tragen eine feine Kante, höchstens eine Taste ist mit der Signalfarbe gefüllt und destruktive Aktionen sind rot

#### Scenario: Keine fest codierten Farben
- **GIVEN** ein beliebiger Screen der App
- **WHEN** zwischen Hell- und Dunkelmodus oder zwischen Farbwelten gewechselt wird
- **THEN** wechseln alle Flächen-, Text- und Akzentfarben gemeinsam und es bleiben keine Elemente in der Farbe des anderen Modus oder der anderen Welt stehen

#### Scenario: Mitternacht dunkel
- **GIVEN** die Farbwelt Mitternacht und der Dunkelmodus sind aktiv
- **WHEN** die Übersicht angezeigt wird
- **THEN** ist die Seite mitternachtsblau, Panels liegen eine Stufe heller mit feiner Kante, der Kicker der Jetzt-Karte steht in Mint und die Makros sind farbig

### Requirement: Signal nur als Fläche

Die Signalfarbe SHALL nur als Fläche erscheinen: für die Hauptaktion, laufenden Fortschritt und das, was gerade läuft. Sie MUST nie Text- oder Symbolfarbe sein und nie allein Information tragen; farbiger Text nutzt die eigene Rolle Akzenttext. Je Screen gibt es höchstens eine Signaltaste und vier Signalgruppen; die erledigten Satz-Haken einer Übung zählen als eine, Glow, Tönungen, Akzenttext und Makrofarben zählen nicht. Hell und mit „Kontrast erhöhen“ trägt jede Signalfläche eine Kontur.

#### Scenario: Signaltaste im Hellmodus
- **GIVEN** Hellmodus und ein geplantes Training für heute
- **WHEN** die Übersicht die Taste „Starten“ zeigt
- **THEN** ist die Taste mit der Signalfarbe gefüllt, trägt eine Kontur in Textfarbe und ihre Beschriftung steht in dunkler Tinte

#### Scenario: Erledigte Sätze als eine Gruppe
- **GIVEN** eine Übung mit fünf Sätzen, von denen vier erledigt sind
- **WHEN** das Training angezeigt wird
- **THEN** sind die vier Haken Quadrate in der Signalfarbe, sie zählen als eine Signalgruppe und der Screen zeigt höchstens vier Signalgruppen

### Requirement: Skala statt Ring

Fortschritt SHALL als gerade Skala mit Zeiger dargestellt werden: Spur, Füllung bis zum aktuellen Wert und ein Zeiger in Textfarbe, der die Spur überragt; die Leitskala trägt Teilstriche bei 0, 25, 50, 75 und 100 %. Einzige Ausnahme in allen Welten ist der Kalorienbogen. Über dem Ziel MUST die Skala voll in Warnfarbe mit Kerbe erscheinen, dazu Warnsymbol und Text. Makros bleiben gerade Balken, jetzt in ihrer Domänenfarbe.

#### Scenario: Kalorien unter dem Ziel
- **GIVEN** 1.264 von 2.400 kcal sind gegessen und die Textgröße ist 1,3 oder größer
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** steht „1.136 kcal übrig“ als Anzeige, darunter eine Skala mit dem Zeiger etwa in der Mitte, und VoiceOver sagt „1.264 von 2.400 Kilokalorien“

#### Scenario: Über dem Ziel
- **GIVEN** 2.712 von 2.400 kcal sind gegessen und die Textgröße ist 1,3 oder größer
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** ist die Skala voll in Warnfarbe mit Kerbe am Ende und daneben stehen Warnsymbol und „über Ziel“

### Requirement: Farbwelten

Die App SHALL unter „Mehr › Darstellung“ die Farbwelten „Graphit“ (Limette, Standard), „Mitternacht“ (Mint auf Blau wie das App-Symbol, mit Tiefe) und „Iris“ (Lavendel) anbieten, je mit Vorschau in Hell und Dunkel. Bedeutungs-, Status- und Makrofarben MUST in allen Welten gleich sein; Iris ändert gegenüber Graphit nur das Signal, Mitternacht hat eigene Flächen. Die Wahl wirkt sofort, bleibt nur auf dem Gerät, und eine gespeicherte Welt „Mint“ lädt als Mitternacht.

#### Scenario: Farbwelt wechseln
- **GIVEN** die App zeigt die Farbwelt Graphit
- **WHEN** der Nutzer unter „Mehr › Darstellung“ das Panel „Mitternacht“ tippt
- **THEN** sind Flächen, Signaltasten, Skalenfüllungen und erledigte Satz-Haken sofort in Mitternacht, ohne Sichern und ohne Neustart, die Seite bleibt offen und „Mitternacht“ ist ausgewählt

#### Scenario: Bedeutungsfarben bleiben fest
- **GIVEN** die Farbwelt Iris und ein überschrittenes Fettziel
- **WHEN** die Übersicht die Makros zeigt
- **THEN** steht „über Ziel“ weiter in Warnfarbe mit Warnsymbol, und Texte, Flächen, Kanten und Makrofarben sehen aus wie in der Farbwelt Graphit

#### Scenario: Live Activity bleibt Signal
- **GIVEN** die Farbwelt Mitternacht und eine laufende Pause
- **WHEN** der Nutzer den Sperrbildschirm ansieht
- **THEN** zeigen Widgets und Live Activity den Pausenbalken in Limette der Farbwelt Graphit, und die Seite „Darstellung“ nennt das in ihrer Fußnote

#### Scenario: Farbwelt mit VoiceOver wählen
- **GIVEN** VoiceOver ist aktiv und die Farbwelt Mitternacht gewählt
- **WHEN** der Fokus auf dem Panel „Mitternacht“ liegt
- **THEN** liest VoiceOver „Mitternacht, Mint auf Blau wie das App-Symbol, ausgewählt“ als ein Element, und die Vorschau liest es nicht vor

#### Scenario: Gespeicherte Welt Mint
- **GIVEN** auf dem Gerät ist die frühere Farbwelt „Mint“ gespeichert
- **WHEN** die App startet
- **THEN** erscheint sie in Mitternacht, „Mitternacht“ ist unter „Darstellung“ ausgewählt und das nächste Speichern schreibt die neue Kennung

#### Scenario: Farbwelt als Einzelauswahl
- **GIVEN** die Farbwelt Graphit ist gewählt
- **WHEN** der Nutzer „Mehr › Darstellung“ öffnet
- **THEN** trägt nur das Panel „Graphit“ rechts das Auswahlquadrat mit Haken und die Kante in Textfarbe, und „Mitternacht“ und „Iris“ zeigen dort kein leeres Kästchen

### Requirement: Kontrast erhöhen

Ist in den iOS-Bedienungshilfen „Kontrast erhöhen“ an, MUST die App kontrastreichere Rollen nutzen: Sekundärtext, Akzenttext und Statusfarben mindestens 7:1, Platzhalter 5,5:1, Trennlinien, Kanten von Panels, Konturen von Feldern und Signaltasten sowie die Auswahl 3:1 und Schrift auf gefüllten Tasten 7:1. Glow und Verläufe entfallen; Mitternacht hell zeigt dann keinen Akzenttext und ist ganz flach, Graphit dunkel behält den Akzenttext und verliert die Tönung erledigter Sätze.

#### Scenario: Kontrast erhöhen
- **GIVEN** „Kontrast erhöhen“ ist in den iOS-Einstellungen an
- **WHEN** der Nutzer die App öffnet
- **THEN** sind Sekundärtext, Trennlinien und Platzhalter deutlich kräftiger als ohne die Einstellung, und Panels, Felder und Signaltasten tragen eine deutliche Kontur

#### Scenario: Mitternacht ohne Glow
- **GIVEN** die Farbwelt Mitternacht, Dunkelmodus und „Kontrast erhöhen“ ist an
- **WHEN** die Übersicht mit einem geplanten Training erscheint
- **THEN** trägt die Jetzt-Karte keinen Glow, der Kalorienbogen ist einfarbig und die erledigte Satzzeile bleibt getönt

### Requirement: Farbkontrast nach WCAG

Alle Textrollen SHALL auf Seite, Panel, Feld und gedrückter Zeile in Hell und Dunkel mindestens 4,5:1 erreichen (WCAG 2.2 AA), auch auf Tönung, Auswahl und Glow-Hellpunkt; Warnung, Rot, Status, Akzenttext und Platzhalter gelten als Text, die Signalfarbe ist nie Text. Zeiger, Steuerkonturen, Symbole und Makrofarben erreichen gegen Fläche bzw. Spur mindestens 3:1. Warnung und Rot MUST sich im Farbton und im Symbol (Dreieck bzw. Achteck) unterscheiden.

#### Scenario: Verweis im Hellmodus
- **GIVEN** Hellmodus
- **WHEN** „Alle anzeigen ›“ in Akzenttext mit Chevron auf dem Seitenhintergrund steht
- **THEN** beträgt der Kontrast des Texts mindestens 4,5:1 und der des Chevrons mindestens 3:1

#### Scenario: Fehler und Warnung bei Farbfehlsichtigkeit
- **GIVEN** der iOS-Farbfilter für Protanopie ist an
- **WHEN** eine Warnung „vor 3 Tagen“ und ein Ladefehler zugleich sichtbar sind
- **THEN** trägt die Warnung ein Dreieck und der Fehler ein Achteck, jeweils mit Text

### Requirement: Anzeigen und Kennungen

Zahlen mit Einheit ab 17 pt, Timer, Satzwerte mit Platzhaltern und Skalenbeschriftungen SHALL als Anzeigen in Geist Mono stehen; Wörter, Sätze, Tasten und Werte in Listen in Geist. Abschnittstitel stehen in Geist 600 in normaler Schreibung als Überschrift. Kennungen in Geist Mono und Versalien mit höchstens zwei Wörtern und 20 Zeichen bleiben für Panelköpfe, Kicker, Satz-Chips, Spaltenköpfe und das Anzeigefenster. VoiceOver MUST Kennungen normal und Anzeigen mit Einheit ansagen.

#### Scenario: Gewicht als Anzeige
- **GIVEN** ein Check-in mit 82,4 kg
- **WHEN** die Gewichtskarte angezeigt wird
- **THEN** steht „82,4“ in Geist Mono ohne breite Lücke vor dem Komma, „kg“ klein daneben, und VoiceOver sagt „82,4 Kilogramm“

#### Scenario: Kennung mit ß
- **GIVEN** ein Panel „Maße“
- **WHEN** sein Kopf als Kennung erscheint
- **THEN** steht dort „MASSE“ und VoiceOver liest „Maße“

#### Scenario: Abschnittstitel in Geist
- **GIVEN** die Essen-Seite mit der Mahlzeit „Frühstück“
- **WHEN** der Abschnitt angezeigt wird
- **THEN** steht „Frühstück“ in Geist 600 in Textfarbe als Überschrift, rechts der Wert „380 kcal“ in Sekundärtext

### Requirement: Schwebende Tableiste

Die Hauptnavigation SHALL eine schwebende, gerundete Leiste am unteren Rand mit dauerhaft beschrifteten Icons sein. Der aktive Tab MUST als Auswahlform markiert sein: Auswahlfläche mit Rahmen in Akzenttext, Symbol in Akzenttext und Beschriftung in Textfarbe 600; die übrigen stehen in Sekundärtext. Die Leiste enthält in dieser Reihenfolge die Bereiche Übersicht, Check-in, Essen, Training und Mehr.

#### Scenario: Tab wechseln
- **GIVEN** der Tab „Übersicht“ ist aktiv
- **WHEN** der Nutzer „Training“ antippt
- **THEN** wird der Trainingsbereich angezeigt und „Training“ ist als Fläche mit Rahmen hervorgehoben, ohne weiße Füllung

#### Scenario: Aktives Training minimiert
- **GIVEN** ein minimiertes aktives Training
- **WHEN** ein beliebiger Tab angezeigt wird
- **THEN** liegt die kompakte Trainingsleiste direkt über der Tableiste, ohne Inhalte oder Tabs zu verdecken

### Requirement: Aktionen ohne Farbe erkennbar

Jede Aktion SHALL ohne Farbe an ihrer Form erkennbar sein. Kein tippbares Element besteht nur aus Text; jede Aktion ist eine Taste mit Fläche, eine Zeilenaktion mit gerahmtem Aktionssymbol, ein Verweis mit Chevron oder eine Werkzeugtaste. Beschriftungen von Zeilenaktionen und Verweisen stehen in 500, Inhaltszeilen wie Speisen und Pläne in 600; Verweise nutzen Akzenttext. Beschriftungen MUST nie unterstrichen sein.

#### Scenario: Satz hinzufügen
- **GIVEN** eine Übungskarte im Training
- **WHEN** der Nutzer die Aktion „Satz hinzufügen“ sucht
- **THEN** steht vor der Beschriftung ein gerahmtes Plus-Symbol und die ganze Zeile ist mindestens 44 pt hoch tippbar

#### Scenario: Farbfehlsichtigkeit
- **GIVEN** der iOS-Farbfilter für Deuteranopie ist an
- **WHEN** der Nutzer die Übersicht ansieht
- **THEN** erkennt er jede Aktion an Taste, Aktionssymbol, Chevron oder Werkzeugtaste

### Requirement: Auswahl mit Rahmen

Ausgewählte Zustände SHALL als Auswahlform erscheinen: Auswahlfläche mit 1,5-pt-Rahmen in Akzenttext, innen gezeichnet, Inhalt in Textfarbe 600. Das gilt für Tab, Chip, Segment, Kalendertag, Monats- und Jahreswahl sowie Zeit- und Dauerwahl. Gewählte Chips MUST zusätzlich einen Haken tragen. Umkehrung bleibt nur für den Schalter (an), das Initialen-Quadrat, das Auswahlquadrat der Farbwelt und die aktuelle Satznummer der Kurzansicht. Die Signalfarbe markiert keine Auswahl.

#### Scenario: Gewählter Datums-Chip
- **GIVEN** das Check-in-Sheet ist offen
- **WHEN** der Nutzer „Gestern“ wählt
- **THEN** ist „Gestern“ eine Auswahlfläche mit Rahmen und Haken und VoiceOver sagt „ausgewählt“

#### Scenario: Mahlzeit im Hinzufügen-Sheet
- **GIVEN** das Hinzufügen-Sheet ist offen
- **WHEN** der Nutzer in der Mahlzeit-Auswahl „Mittag“ wählt
- **THEN** trägt „Mittag“ den Daumen des Segments mit Rahmen und fettem Label, und VoiceOver sagt „ausgewählt“

#### Scenario: Eingeschalteter Schalter
- **GIVEN** ein eingeschalteter Schalter in den Einstellungen
- **WHEN** er angezeigt wird
- **THEN** ist seine Spur in Textfarbe und nicht in der Signalfarbe

### Requirement: Bestätigung, Fehler und Haptik

Das Ergebnis einer Aktion SHALL kurz bestätigt werden (dunkle Bestätigung im Anzeigefenster oben, Haptik, VoiceOver-Ansage), Fehler MUST sichtbar und angesagt werden. Haptik SHALL nur für bedeutsame Momente erfolgen: Auswahl, Bestätigen, Löschen, Erfolg, Warnung und Fehler. Eine Bestätigung DARF eine Aktion wie „Rückgängig“ tragen: tonale Text-Taste ab 44 pt, mindestens 5 Sekunden sichtbar, löst höchstens einmal aus und wird angesagt; nur sie ist antippbar.

#### Scenario: Bestätigung einer Aktion
- **GIVEN** eine Aktion ist erfolgreich abgeschlossen
- **WHEN** der Screen sie bestätigt
- **THEN** erscheint oben kurz eine dunkle Bestätigung mit Haken-Quadrat und Text, in Hell und Dunkel gleich, das Gerät gibt eine leichte Haptik, VoiceOver sagt den Text an und die Bestätigung verschwindet nach etwa 1,6 Sekunden von selbst

#### Scenario: Fehler wird angesagt
- **GIVEN** VoiceOver ist aktiv
- **WHEN** eine Fehlermeldung erscheint
- **THEN** sagt VoiceOver sie sofort an und das Gerät gibt die Fehler-Haptik

#### Scenario: Bestätigung mit Rückgängig
- **GIVEN** der Nutzer hat Skyr über „+“ in „Zuletzt verwendet“ zu den Snacks hinzugefügt
- **WHEN** die Bestätigung erscheint und er zweimal schnell auf „Rückgängig“ tippt
- **THEN** steht rechts in der Kapsel (bei großer Schrift darunter) die Taste „Rückgängig“, VoiceOver hört „… Rückgängig möglich.“, die Aktion läuft genau einmal, und ohne Tipp verschwindet die Kapsel frühestens nach 5 Sekunden

## ADDED Requirements

### Requirement: Tiefe in der Farbwelt Mitternacht

Die Farbwelt Mitternacht SHALL im Dunkeln Tiefe zeigen: Flächen dürfen sich stärker abstufen, die Jetzt-Karte bzw. das laufende Pausenfenster trägt genau einen statischen Glow im Signal, Kalorienbogen und Pausenbalken tragen einen Verlauf von Teal zu Mint, erledigte Satzzeilen und Auswahlflächen sind getönt. Glow und Verlauf MUST mit „Kontrast erhöhen“ entfallen; hell bleibt nur der Akzenttext. Iris bleibt flach, Graphit zeigt nur dunkel Akzent und Tönung.

#### Scenario: Ein Glow je Screen
- **GIVEN** die Farbwelt Mitternacht, Dunkelmodus und ein geplantes Training
- **WHEN** die Übersicht erscheint
- **THEN** trägt nur die Jetzt-Karte einen Glow, und Bogen und Pausenbalken zeigen einen Verlauf

#### Scenario: Pause läuft
- **GIVEN** die Farbwelt Mitternacht, Dunkelmodus und ein Training mit laufender Pause
- **WHEN** das Training angezeigt wird
- **THEN** trägt das Pausenfenster den Glow und die Übungskarte nicht

### Requirement: Akzenttext

Die App SHALL eine eigene Rolle Akzenttext haben: in Graphit dunkel Limette, in Mitternacht Mint (hell ein dunkles Grün), in Graphit hell, im Anzeigefenster von Graphit und in Iris gleich der Textfarbe. Akzenttext steht nur für Kicker, das Symbol des gewählten Tabs, Live-Werte und Verweise mit Chevron. Er MUST nie das einzige Zeichen einer Aktion sein und nie für Tastenbeschriftungen, Fließtext, Werte in Listen, Warnung, Fehler, Status oder Makros stehen.

#### Scenario: Verweis in Mitternacht
- **GIVEN** die Farbwelt Mitternacht und Dunkelmodus
- **WHEN** „Alle anzeigen ›“ erscheint
- **THEN** steht die Beschriftung in Mint, der Chevron in Steuerfarbe und die Aktion ist an ihm erkennbar

#### Scenario: Graphit ohne Akzent
- **GIVEN** die Farbwelt Graphit im Hellmodus
- **WHEN** der Kicker „HEUTE · TRAINING“ erscheint
- **THEN** steht er in Sekundärtext, und kein Text trägt die Signalfarbe

#### Scenario: Graphit dunkel mit Limette
- **GIVEN** die Farbwelt Graphit im Dunkelmodus
- **WHEN** die Übersicht mit einem geplanten Training erscheint
- **THEN** stehen der Kicker „HEUTE · TRAINING“ und das Symbol des gewählten Tabs in Limette, Werte und Fließtext bleiben in Textfarbe

### Requirement: Akzent in Graphit dunkel

Die Standardwelt Graphit SHALL im Dunkeln auf Seite und Sheet Akzenttext und Kicker in Limette zeigen und erledigte Satzzeilen zu 9 % in Limette über dem Panel tönen. Hell und im Anzeigefenster bleibt Graphit flach, weil Limette auf Papier als Text keinen Kontrast erreicht. Mit „Kontrast erhöhen“ MUST die Tönung entfallen; Akzenttext bleibt nur, weil er dort 7:1 hält. Glow und Verlauf bleiben Mitternacht vorbehalten.

#### Scenario: Erledigter Satz in Graphit dunkel
- **GIVEN** die Farbwelt Graphit, Dunkelmodus und ein Training mit einem erledigten Satz
- **WHEN** das Training angezeigt wird
- **THEN** liegt die erledigte Satzzeile auf einer leichten Limettentönung, der Haken bleibt Signal und Werte, Sekundärtext und Platzhalter bleiben lesbar

#### Scenario: Graphit dunkel mit „Kontrast erhöhen“
- **GIVEN** die Farbwelt Graphit, Dunkelmodus und „Kontrast erhöhen“ ist an
- **WHEN** ein Training mit erledigtem Satz erscheint
- **THEN** ist die erledigte Zeile ungetönt, und der Kicker steht in Limette mit mindestens 7:1

### Requirement: Schnellwahl und Segmente bei großer Schrift

Schnellwahl-Chips im Datums-Kalender SHALL mit der Textgröße wachsen und MUST nie schrumpfen; sie haben Schrift und Höhe von „Heute“ und „Gestern“ und brechen in Zeilen um, wenn drei Vorschläge nicht in gleich breite Spalten passen. Segment-Beschriftungen wachsen ab vergrößerter Textgröße mit, schrumpfen dann nie und brechen nur zwischen Wörtern um; passt ein Wort nicht in sein Segment, stehen die Segmente untereinander und bleiben einzeln antippbar.

#### Scenario: Zieldatum bei Textgröße 2
- **GIVEN** Textgröße 2 auf einem 320 pt breiten iPhone
- **WHEN** der Nutzer im Körperziel das Zieldatum aufklappt
- **THEN** stehen „In 8 Wochen“, „In 12 Wochen“ und „In 16 Wochen“ so groß wie „Heute“ in mehreren Zeilen, und nichts ist gekürzt

#### Scenario: Ziel-Art bei großer Schrift
- **GIVEN** eine Textgröße, bei der „Abnehmen“ nicht mehr in ein Drittel der Breite passt
- **WHEN** das Körperziel die Segmente „Aufbau“, „Halten“ und „Abnehmen“ zeigt
- **THEN** stehen sie in voller Größe untereinander, kein Wort ist getrennt, und ein Tipp auf „Abnehmen“ wählt es

### Requirement: Deckendes Pull-down-Menü

Einträge, Überschriften und Gruppenabstände eines Pull-down-Menüs SHALL auf deckendem Feld der Farbwelt liegen, mit eigenen Haarlinien zwischen den Einträgen. Eine farbige Fläche unter dem Menü, etwa die Signaltaste, MUST nicht durchscheinen. Titel stehen in Textfarbe, destruktive in Rot der Palette, Untertitel in Sekundärtext, jeweils mindestens 4,5:1 auf dem Feld.

#### Scenario: Menü über der Signaltaste
- **GIVEN** der Essen-Tab mit der Signaltaste „+“ neben „…“
- **WHEN** der Nutzer „…“ tippt und das Menü über der Taste aufgeht
- **THEN** scheint die Limette nicht durch das Menü, und „Noch keine Vorlage gespeichert.“ unter dem deaktivierten Eintrag bleibt mit mindestens 4,5:1 lesbar

### Requirement: Farbige Makros

Protein (blau), Kohlenhydrate (gelb bzw. amber) und Fett (pink) SHALL in allen Welten als Domänenfarben erscheinen: als 8-pt-Farbmarke vor dem Namen und als Füllung ihres Balkens, nur in Ernährungsansichten, in fester Reihenfolge. Farbe MUST nie allein Information tragen: Name, Wert und über dem Ziel Warnsymbol und Text stehen daneben. Makrofarben sind nie Aktion, Auswahl, Status oder Text. VoiceOver liest „Protein, 105 / 165 g, noch 60 g“.

#### Scenario: Makros im Tageskopf
- **GIVEN** 105 von 165 g Protein sind gegessen
- **WHEN** die Ernährung angezeigt wird
- **THEN** steht vor „Protein“ eine blaue Farbmarke, der Balken ist blau gefüllt und darunter steht „noch 60 g“ hervorgehoben

#### Scenario: Fett über dem Ziel
- **GIVEN** 87 von 75 g Fett sind gegessen
- **WHEN** die Ernährung angezeigt wird
- **THEN** ist der Fettbalken voll in Warnfarbe mit Kerbe, die Farbmarke bleibt pink und darunter steht „12 g über Ziel“ mit Warnsymbol

### Requirement: Kalorienbogen

Die Ernährungszusammenfassung mit Ziel SHALL die Kalorien als 270°-Bogen zeigen, unten offen, mit Zeiger und der übrigen Menge „kcal übrig“ in der Mitte; gegessen und Ziel daneben oder darunter. Über dem Ziel MUST der Bogen voll in Warnfarbe mit Kerbe erscheinen und die Mitte „über Ziel“ mit Warnsymbol zeigen. Ab Textgröße 1,3 oder mit mehr als fünf Zeichen gilt die Leitskala. Die Übersicht nutzt bis Textgröße 1,1 einen kompakten Bogen. VoiceOver liest Mitte, Summen und Grafik getrennt.

#### Scenario: Kalorien im Bogen
- **GIVEN** 1.264 von 2.400 kcal sind gegessen bei normaler Textgröße
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** steht „1.136“ mit „kcal übrig“ in der Mitte des Bogens, der Zeiger etwa in der Mitte, und VoiceOver sagt „1.136 Kilokalorien übrig“ und „1.264 von 2.400 Kilokalorien“

#### Scenario: Kompakter Bogen in der Übersicht
- **GIVEN** normale Textgröße und ein Tag mit Kalorienziel
- **WHEN** die Übersicht die Ernährung zeigt
- **THEN** ist der Bogen 28 pt niedriger als im Tab „Essen“, „1.136“ und „kcal übrig“ stehen mit Luft innerhalb des Bands, und der Tab „Essen“ zeigt den großen Bogen

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 1,3 oder größer
- **WHEN** die Ernährung angezeigt wird
- **THEN** zeigt sie statt des Bogens die Leitskala mit „0 … 2.400 Ziel“ und nichts läuft über

### Requirement: Jetzt-Panel

Was gerade dran ist, SHALL als Jetzt-Panel erscheinen: Kicker über einem großen Titel, eine Zeile Meta, optional Inhalt und genau eine Taste in voller Breite. Je Screen MUST höchstens ein Jetzt-Panel sichtbar sein. In Mitternacht dunkel trägt es den einen Glow des Screens; ohne Glow hebt es sich über Lage, Titelgröße und die eine Taste ab. Ruhetag und erledigtes Training zeigen kein Jetzt-Panel.

#### Scenario: Heutiges Training
- **GIVEN** ein geplantes Training „Ganzkörper A“ für heute
- **WHEN** die Übersicht erscheint
- **THEN** zeigt das Jetzt-Panel „HEUTE · TRAINING“, den Titel „Ganzkörper A“, die Übungen und die Signaltaste „Training starten“

#### Scenario: Ruhetag
- **GIVEN** heute ist ein Ruhetag
- **WHEN** die Übersicht erscheint
- **THEN** gibt es kein Jetzt-Panel und keinen Glow
