# Barrierefreiheit

Gainer soll für alle Nutzer bedienbar sein, auch mit VoiceOver, großer Schrift oder eingeschränkter Motorik.

## Unser Anspruch

Wir orientieren uns an den [Apple Human Interface Guidelines zur Barrierefreiheit](https://developer.apple.com/design/human-interface-guidelines/accessibility) und, wo sinnvoll, an den [WCAG 2.2](https://www.w3.org/TR/WCAG22/) auf Stufe AA.

## Unterstützte Umgebungen

- iOS-App (Flutter) auf iPhone mit aktueller iOS-Version
- Apple-Watch-App (watchOS 10 oder neuer) als Begleiter der iPhone-App
- Geteilte Seiten (`/s/<token>`) in aktuellen Browsern, nur lesend
- VoiceOver
- dynamische Schriftgröße (wir testen bis zur doppelten Textgröße)
- Hell- und Dunkelmodus

## Darstellung

- **Erscheinungsbild:** Unter „Mehr › Darstellung“ wählst du „Automatisch“ (folgt iOS), „Hell“ oder „Dunkel“. Die Wahl wirkt sofort, ohne Neustart und ohne Verlust von Eingaben, und gilt auch für Tastatur, Teilen-Sheet und Systemdialoge. Sie bleibt nur auf dem Gerät, auch nach dem Abmelden.
- **VoiceOver:** Die Seite liest erst die Überschrift „Erscheinungsbild“, dann jede Wahl als ein Element mit Gruppennamen („Erscheinungsbild, Automatisch, ausgewählt“). Ab der 1,5-fachen Textgröße stehen die drei Wahlen als Zeilen mit Häkchen untereinander.
- **Farbwelt:** Darunter wählst du „Graphit“ (Limette, Standard), „Mitternacht“ (Mint auf Mitternachtsblau mit Tiefe, wie das App-Symbol) oder „Iris“ (Lavendel). Graphit und Iris teilen die warmen Flächen; Iris ist überall flach, Graphit zeigt im Dunkeln zusätzlich Akzenttext in Limette und getönte erledigte Sätze, hell ist es flach. Mitternacht hat eigene blaue Flächen. Bedeutungs-, Status- und Makrofarben (Warnung, Fehler, „Zu niedrig“, Protein, Kohlenhydrate, Fett) sind in allen Welten gleich, und jede Welt besteht dieselben Kontrast- und Farbfehlsichtigkeitsprüfungen (Protan, Deutan, Tritan). Die Wahl wirkt sofort ohne Neustart und bleibt nur auf dem Gerät; ein früher gewähltes „Mint“ öffnet als Mitternacht.
- **Farbwelt mit VoiceOver:** Jedes Panel ist ein Element mit Name und Beschreibung („Mitternacht, Mint auf Blau wie das App-Symbol“) und „ausgewählt“ in einer exklusiven Gruppe. Die Vorschau (Dunkel und Hell nebeneinander mit Signaltaste, kleinem Kalorienbogen, den drei Makrofarben und erledigtem Haken) ist rein visuell und wird nicht vorgelesen; die gewählte Welt erkennt man auch ohne Farbe an der Kante in Textfarbe und am Häkchen. Ab der 1,3-fachen Textgröße steht die Vorschau über dem Text.
- **Kontrast und Textgröße** stellt nur iOS ein („Kontrast erhöhen“, Textgröße); die App folgt beidem und hat dafür keinen eigenen Schalter. Die Vorschau zeigt mit „Kontrast erhöhen“ die kontrastreichen Farben. Mit „Kontrast erhöhen“ entfallen in Mitternacht Glow und Verläufe, hell auch der farbige Akzenttext; Graphit dunkel behält den Limette-Akzenttext (7:1) und tönt erledigte Sätze nicht mehr.

## Was wir umsetzen

- **VoiceOver:** Bedienelemente haben Beschriftungen und Rollen. Kennzahlen werden als Einheit aus Beschriftung und Wert gelesen („Wiederholungen, 1.234“). Wischgesten und langes Drücken haben gleichwertige VoiceOver-Aktionen, etwa „Archivieren“, „Aktionen“, „Nach oben“ und „Nach unten“.
- **Ansagen:** Erfolg und Fehler beim Speichern werden angesagt, nicht nur angezeigt.
- **Große Schrift:** Zeilen mit Beschriftung, Eingabe und Einheit stapeln sich bei großer Schrift, statt überzulaufen; Zeilen mit Wert zeigen den Wert dann unter dem Titel. Kopfzeilen von Sheets wachsen wie iOS-Navigationsleisten nur begrenzt mit. Die Schnellwahl beim Zieldatum („In 8 Wochen“) und Segment-Beschriftungen wachsen mit der Textgröße und brechen nur zwischen Wörtern um; passt bei vergrößerter Schrift ein Wort nicht in sein Segment, stehen die Segmente untereinander, jedes mit eigener Trefferfläche. Widget-Tests prüfen das bei doppelter Textgröße.
- **Datum, Uhrzeit und Dauer:** Statt Drehrädern gibt es eigene Auswahlen (Monatskalender, Stunden- und Minutenraster, Minus/Plus). VoiceOver liest jeden Tag mit Wochentag und Monat („Dienstag, 1. Dezember 2026, heute“), meldet die Auswahl und gesperrte Tage. Der Kalender und die Uhrzeit wachsen mit der Textgröße bis etwa zum 1,35- bzw. 1,6-Fachen; größere Stufen skalieren die Anzeige in die verfügbare Breite.
- **Trefferflächen:** Tippbare Elemente sind mindestens 44 × 44 pt groß.
- **Pull-down-Menüs** liegen auf deckender Fläche: Einträge, Überschriften und Gruppenabstände sind lückenlos gefüllt, damit keine farbige Taste darunter durchscheint; Titel erreichen mindestens 4,5:1.
- **Zahlen:** Werte sind beschriftet und deutsch formatiert, damit sie auch vorgelesen verständlich sind.
- **Übungszeichnungen:** VoiceOver liest die Zeichnung in der Übungsansicht mit dem Namen der Übung; die Ausführung beschreibt die Anleitung als Text. Die Animation lässt sich anhalten und bleibt bei „Bewegung reduzieren“ in der ersten Position stehen. Das kleine Standbild in der Übungsauswahl ist rein visuell und wird nicht vorgelesen.
- **Haptik und Töne** ergänzen visuelle Rückmeldungen, ersetzen sie aber nicht.

## Design „Graphit“

- **Farbe trägt nie allein Information.** Die Signalfarbe (je nach Farbwelt Limette, Mint oder Lavendel) ist nur Fläche (die eine Hauptaktion, laufender Fortschritt), nie Text oder Symbol. Aktionen erkennt man an der Form: Taste mit Fläche, Symbol im Aktionsrahmen, Chevron oder Werkzeugtaste. Warnungen tragen ein Dreieck, Fehler ein Achteck, immer mit Text; beides wird angesagt, Fehler genau einmal.
- **Makrofarben** (Protein blau, Kohlenhydrate gelb, Fett pink) stehen nur in Ernährungsansichten und nie allein: Jeder Balken hat Namen, feste Reihenfolge Protein · Kohlenhydrate · Fett und Wert, über dem Ziel zusätzlich Warnfarbe, Kerbe, Warnsymbol und „… g über Ziel“.
- **Akzenttext** (in Graphit dunkel Limette, in Mitternacht Mint, hell ein dunkles Grün, in Graphit hell und Iris Textfarbe): Kicker über der Jetzt-Karte, Symbol des gewählten Tabs, laufende Werte und Verweise mit Chevron. Er ist nie das einzige Zeichen einer Aktion und erreicht wie jeder Text mindestens 4,5:1 (mit „Kontrast erhöhen“ 7:1).
- **Auswahl mit Rahmen:** Gewählter Tab, Chip, Segment, Kalendertag, Zeit- und Dauerwahl stehen auf einer Fläche mit 1,5-pt-Rahmen (mindestens 3:1 gegen Fläche und Untergrund), Chips zusätzlich mit Häkchen. Eingeschaltete Schalter bleiben Umkehrung. VoiceOver meldet „ausgewählt“ in einer exklusiven Gruppe, Schalter „ein“ oder „aus“.
- **Abschnittstitel** stehen in normaler Schreibung in Geist und sind für VoiceOver eigene Überschriften. Ein Wert daneben („380 kcal“) und eine Aktion im Kopf („+“) sind eigene Elemente und verschmelzen nicht mit der Überschrift.
- **Kennungen** (kleine Versalien in Geist Mono wie „GEWICHT“ oder „SATZ 3 VON 3“, als Panelkopf und Kicker) liest VoiceOver in normaler Schreibung, nie buchstabenweise. Ein Test prüft, dass keine Versalien im Semantikbaum stehen.
- **Anzeigen** (große Zahlen in Geist Mono) lesen Zahl und Einheit als ein Element („82,4 Kilogramm“, „Volumen, 120 Kilogramm“). Sie wachsen bis zum 1,3-Fachen, Beschriftungen daneben voll; Kennzahlen stapeln sich ab 1,3.
- **Große Titel** brechen bei großer Schrift an Leerzeichen und Bindestrichen um, statt zu schrumpfen. Beim Scrollen blendet der große Titel aus und der kompakte ein, statt angeschnitten unter den Kopftasten zu stehen.
- **Kontrast:** Text mindestens 4,5:1, Zeiger, Steuerkonturen und Kanten mit „Kontrast erhöhen“ mindestens 3:1. Tests prüfen alle Paletten, auch das Anzeigefenster.
- **Anzeigefenster:** Pausenleiste, Pausentimer, minimiertes Training und Bestätigungen sind in Hell und Dunkel dunkel, mit denselben Kontrastgrenzen.
- **Große Schrift im Training:** Die Pausenleiste wächst bis 1,5, die Restzeit bis 1,3. Ab 1,3 steht „Als Nächstes“ als eine Zeile ohne Gewicht und Wiederholungen; passen die Tasten nicht in eine Reihe, stehen „−15 s“ und „+15 s“ in einer eigenen Reihe darunter. Der Aufwärmhinweis steht ab 1,3 einzeilig und wird gekürzt (erst die wiederholte Einheit, dann das Wort „Aufwärmen“); VoiceOver liest ihn vollständig. Satzzeilen sind bei 1,5 gekappt und stapeln nicht, Sheet-Köpfe wachsen bis 1,3. „Fertig“ der Zusammenfassung steht fest unten und ist ohne Scrollen erreichbar. Bei doppelter Textgröße läuft auf 320 pt nichts über (Tests mit Geist und Geist Mono).

## Rein visuelle Elemente

- **Kalorienbogen** (Übersicht, Essen, Kalender-Tag): unten offener Bogen mit den übrigen Kilokalorien in der Mitte. Die Grafik ist für VoiceOver ausgeblendet; gelesen werden „1.264 von 2.400 Kilokalorien“ und die Leitzahl „1.136 Kilokalorien übrig“. Über dem Ziel zeigt er Warnfarbe, Kerbe, Warnsymbol und „über Ziel“. Ab der 1,3-fachen Textgröße steht stattdessen die gerade Skala.
- **Makrobalken** sind farbig mit Farbmarke vor dem Namen; die Farbmarke ist für VoiceOver ausgeblendet, gelesen wird „Protein, 105 / 165 g, noch 60 g“. Wasser bleibt einfarbig. Ab Textgröße 1,15 stehen die Makros als Zeilen.
- **Waagen-Skala im Check-in:** wiederholt nur den Feldwert, zeigt keine Differenz und ist für VoiceOver ausgeblendet. Das Feld liest „Gewicht in Kilogramm“ mit dem letzten Wert als Hinweis. Bei „Bewegung reduzieren“ springt der Zeiger.
- **Segmentskala** (Pausenleiste, Timer, Mobilitätstimer): ausgeblendet; VoiceOver liest „Pausentimer 1:24, Timer öffnen“ bzw. „Pausenzeit 1:24“. Beim Ablauf kommen Ansage und Kennung „Pause vorbei“.
- **Satzstatus:** erledigt ist ein gefülltes Quadrat mit Haken („Satz 2, erfasst“), in Graphit dunkel und Mitternacht dunkel zusätzlich eine getönte Zeile (Graphit dunkel mit „Kontrast erhöhen“, hell und Iris ohne Tönung). Der aktuelle Satz hat einen Haken mit Rahmen in Textfarbe und seine Nummer in einem gerahmten Feld; offene Haken sind Rahmen (mindestens 3:1).
- **Kalendermarken** unterscheiden sich durch die Form (Kraft Kreis, Cardio Raute, Check-in Quadrat, geplant Ring, verpasst Kreuz); nur „verpasst“ ist farbig. Jeder Tag nennt seine Marken.
- **Gewichtsalter:** 2–6 Tage mit Warndreieck, ab 7 Tagen mit Fehler-Achteck, immer mit „vor N Tagen“.
- **Diagramme:** Linien in Textfarbe, der letzte Wert als Quadrat, Zielbereiche als Band mit gestrichelten Rändern. Eine zweite Reihe ist gestrichelt (Ruhepuls neben HRV), die Legende zeigt die Linienform. Der aktuelle Balken steht in Textfarbe, frühere mindestens 3:1; Tage ohne Eintrag bleiben sichtbar.
- **Nebenskala im Kalorienrechner** (Formel und Verlauf): gelesen als „Anteil Verlauf 69 %“; Formel und Verlauf sind eigene Elemente.
- **Cardio-Zonenstatus:** Symbol und Wort (Haken „Im Zielbereich“, ↑ „Zu hoch“, ↓ „Zu niedrig“), VoiceOver liest Puls und Wort („150 bpm, Zu hoch“), auch in der Live Activity. Im Cardio-Live stehen außerhalb der Zone zusätzlich Pulszahl und Panelkante in Warnfarbe; Symbol und Wort bleiben.
- **Zonenbalken im Cardio-Live:** Unter dem Puls zeigt ein Balken das Zielband mit seinen Grenzen und einen Zeiger am aktuellen Puls (am Rand mit Pfeil, wenn der Puls weit außerhalb liegt). Er ist für VoiceOver ausgeblendet und wiederholt nur, was Pulszahl und Zonenstatus sagen; ohne Puls gibt es keinen Zeiger.
- **Glow und Verlauf** (nur Farbwelt Mitternacht, dunkel): der Hellpunkt auf der Jetzt-Karte bzw. dem laufenden Pausenfenster und der Verlauf auf Kalorienbogen und Pausenbalken sind rein dekorativ, statisch und tragen keine Information. Text darauf hält dieselben Kontrastgrenzen.
- **Wochenrückschau** (Karte „Deine Woche“, Sheet): Kacheln und Tagesstreifen Montag bis Sonntag. Die Karte ist eine Taste und liest die Zusammenfassung in Sätzen und die Trainingstage („Training am Montag und Mittwoch“); Kacheln und Streifen sind dort ausgeblendet. Im Sheet ist jede Tagesspalte eine Taste mit allen Werten des Tages und „ausgewählt“. Zielstatus unterscheidet die Form (gefüllt getroffen, Rahmen verfehlt, grau ohne Ziel, blasser Rand nicht erfasst), Schritte und Cardio stehen als Stufen der Akzentfarbe mit der Zahl im Tagesdetail. Über Textgröße 1,5 stehen die Kacheln untereinander und die Zeilennamen über dem Streifen; auf schmalen Geräten (unter 390 pt) stehen die Zeilennamen im Sheet immer über dem Streifen, damit jede Tagesspalte 44 pt breit bleibt.
- **Fortschrittsfotos** (Seite, Vollbild, Vergleich): VoiceOver nennt Perspektive und Datum („Vorne, Samstag, 12. Dezember“), nie den Bildinhalt; eine leere Kachel liest „kein Foto“. Zoomen geht nur mit zwei Fingern.
- **Ziel-Fortschritt** (Übersicht, Check-in): ein Element für VoiceOver, etwa „Körperziel: noch 4,4 Kilogramm bis 78 Kilogramm, 26 Prozent geschafft, auf Kurs“. Die Bewertung steht als Symbol und Wort, nie nur als Farbe.

## Einzelne Bereiche

- **Check-in:** Die Datums-Chips melden „ausgewählt“, „Anderer Tag“ zusätzlich auf- oder zugeklappt. Die Ausreißer-Rückfrage hat ein Warnsymbol, wird sofort angesagt und bei erneutem „Sichern“ mit Warn-Haptik wiederholt. Die Kacheln lesen Wert und Herkunft als ein Element („Schritte, 8.460, aus Apple Health“); Schlaf ist aufklappbar mit dem Hinweis „Uhrzeiten bearbeiten“. „Verbrauch (beobachtet)“ liest VoiceOver als ein Element mit Herkunft.
- **Essen:** Mahlzeitköpfe sind Überschriften mit den Kilokalorien der Mahlzeit; das „+“ im Kopf liest „Zu Frühstück hinzufügen“. „+160 kcal je Tag ab heute“ wird als „plus 160 Kilokalorien je Tag ab heute“ gelesen. Nach schnellem Hinzufügen („+“ in „Zuletzt verwendet“ oder bei einem gespeicherten Gericht, „Wie gestern · Übernehmen“, Modus „Mehrere hinzufügen“) bietet die Bestätigung „Rückgängig“ an: eine Taste mit mindestens 44 pt Trefferfläche, mindestens 5 Sekunden sichtbar und angesagt („… Rückgängig möglich.“).
- **Training:** Die Auswahl im Übungspicker ist ein Quadrat in Umkehrung und wird als „ausgewählt“ gelesen. Jede Übungskarte hat neben „Satz hinzufügen“ die Aktion „Übungsnotiz“, der aktuelle Satz die Zeilenaktion „Notiz zum Satz“; eine vorhandene Notiz liest VoiceOver als „Notiz zur Übung: …“. Die Satznummer ist eine Taste mit Menü-Zeichen (Pfeil nach unten) und öffnet das Satzmenü als Pull-down; VoiceOver liest „Satzmenü“ mit dem Hinweis „Satz 2: Art, Notiz, Duplizieren, Entfernen“, bei einer Satznotiz ergänzt um „; mit Notiz“. In der Pausenleiste lesen die Tasten „15 Sekunden weniger“ und „15 Sekunden mehr“.
- **Cardio:** Fehler (Bluetooth, Sensor, HRV-Messung, Vorlage, Phase, Zielbereich) tragen das Achteck und werden angesagt, „Live-Aktivitäten sind aus“ das Warndreieck. Die Aufwärmzeit hat Werkzeugtasten mit 44 × 44 pt.
- **Mehr:** Die Initialen im Konto-Panel sind für VoiceOver ausgeblendet; gelesen werden E-Mail-Adresse, Kontoart und „Öffnet Persönliche Daten“. Fehlende Pflichtangaben zeigen Warndreieck und „Angaben fehlen“, in „Persönliche Daten“ steht „Fehlt“ mit Chevron. Der Lizenztext der Schriften bricht bei großer Schrift frei um und hat VoiceOver-Überschriften.

## Live Activity, Widget und Startbild

- Die Live Activity (Training und Cardio) ist in Hell und Dunkel ein dunkles Anzeigefenster: Text 15,25:1, Sekundärtext 7,67:1. Zeiten stehen in SF Mono, die Ansagen sind unverändert. Die Satzquadrate sind für VoiceOver ausgeblendet, die Position steht als Text („Satz 2 von 4“).
- Das Home-Widget zeigt sein Symbol in Textfarbe. Satzquadrate, Pausenbalken und der Ring der Dynamic Island stehen in Limette (Farbwelt Graphit), auf dem dunklen Fenster mit 14,09:1. Das Startbild hat die Seitenfarbe der Standard-Farbwelt Graphit, im Dunkelmodus gibt es keinen weißen Blitz.

## Apple Watch

- Die Watch-App nutzt SwiftUI-Systemschriften, die mit der Textgröße der Uhr wachsen; nur die große Pulszahl hat eine feste Größe. VoiceOver liest den Puls als ein Element („Puls 128 Schläge pro Minute“), die Zone steht als Text („Zone 3“), nicht nur als Farbe.
- „Satz erledigt“ und „Beenden“ sind Standard-Schaltflächen. Kann die Uhr einen Satz nicht abhaken (iPhone-App ohne Kronen-Eingabe), steht stattdessen „Werte am iPhone eintragen“; ist das iPhone nicht erreichbar, sagt die Uhr das.
- Gewicht und Wiederholungen stellt die Digital Crown ein, mit fühlbaren Rasten. Das Feld mit der Krone ist grün umrandet, Antippen wechselt es. VoiceOver liest jedes Feld als einstellbares Element („Wiederholungen, 8“, „Gewicht, 82,5 Kilogramm“); die Anpassen-Gesten ändern den Wert um eine Stufe, ein Hinweis an der Grenze („Höchstens 10000 kg“) wird angesagt. In Bedienungshilfen-Größen stehen die Felder untereinander, und die Krone scrollt, bis ein Feld angetippt wird; erneutes Antippen gibt sie dem Scrollen zurück. Abgedunkelt ändert die Krone nichts.

## Geteilte Seiten im Browser

- Die Seite eines Teilen-Links ist serverseitig erzeugtes HTML mit `lang="de"`, Überschriften und Tabellen für die Sätze. Sie folgt Hell- und Dunkelmodus des Systems und schaltet bei reduzierter Bewegung Übergänge ab. Ohne JavaScript bleibt alles lesbar; nur das Hervorheben in der Muskelkarte entfällt.
- Diagramme (Muskelkarte, Kalorienverlauf, Pulsverlauf, Puls um den Satz) sind Grafiken mit `role="img"` und einer Beschreibung, die Screenreader vorlesen; die Muskelkarte nennt dabei jeden Muskel mit seinen Sätzen. Die Pulswerte je Satz stehen zusätzlich als Text in der Satztabelle, Spitzenpuls und Erholung je Übung in einer Liste. Die Stufen der Karte stehen auch als Text (Legende in Sätzen, „Stufe …“ in der Muskelliste).
- Eine geteilte Cardio-Einheit zeigt Streckenlinie, Höhenprofil und Pulsverlauf als Grafiken mit `role="img"` und Beschreibung. Die Streckenlinie zeigt das Tempo nur über die Farbe; Tempo, Anstieg und Puls je Kilometer stehen zusätzlich als Text in der Splits-Tabelle, Anstieg und Abstieg unter dem Höhenprofil.
- Die Muskelliste ist per Tastatur erreichbar. Fokus, Zeigen oder Tippen hebt den Muskel in der Karte hervor, und eine Live-Region liest ihn mit seinen Sätzen vor.

Die verbindlichen Anforderungen stehen in den fachlichen Specs unter [`openspec/specs`](openspec/specs).

## Bekannte Einschränkungen

- Die App gibt es nur für iOS; Android wird nicht unterstützt. Im Web gibt es nur die geteilten Nur-Lese-Seiten.
- Diagramme (zum Beispiel Verläufe und Herzfrequenz) sind visuell; VoiceOver liest Zusammenfassungen, nicht jeden Datenpunkt.
- Widgets und Live Activity haben noch keine eigenen Farben für „Kontrast erhöhen“; der Sekundärtext im hellen Home-Widget erreicht dann 6,84:1 statt 7:1. Die Dynamic Island zeigt als Ausnahme einen kleinen Ring statt einer Skala.
- Widgets und Live Activity folgen der Farbwelt nicht und zeigen immer „Graphit“ (Limette); die Seite „Darstellung“ sagt das in ihrer Fußnote.
- „Transparenz reduzieren“ wird nicht ausgewertet; Glow und Verläufe entfallen nur mit „Kontrast erhöhen“.
- Das Startbild zeigt die Seitenfarbe der Farbwelt Graphit; in Mitternacht wechselt die Farbe beim Start.
- Die Muskelkarte ist eine Grafik. VoiceOver liest eine Beschreibung und bietet jeden markierten Muskel als eigene Aktion an.
- Die Streckenkarte einer Outdoor-Einheit ist visuell, die Tempo-Färbung der Linie ebenso. VoiceOver liest Distanz, Tempo, Splits, Höhe und Bestzeiten als Text, den Verlauf der Strecke selbst nicht.
- Fortschrittsfotos und ihr Vergleich sind visuell. Gainer beschreibt und bewertet die Bilder nicht.
- Barcode- und Etiketten-Scan setzen das Ausrichten der Kamera voraus. Lebensmittel lassen sich alternativ per Suche, Diktat oder manuell erfassen.
- Die App ist nur auf Deutsch verfügbar.

## Barrieren melden

Wenn dich etwas an der Nutzung hindert, öffne ein [Issue mit der Vorlage „Barriere melden“](https://github.com/PlaySkyHD/Gainer/issues/new?template=accessibility.yml). Beschreibe den Bildschirm, die verwendete Hilfstechnik (zum Beispiel VoiceOver oder Textgröße) und was passiert ist. Barrieren behandeln wir wie Fehler.
