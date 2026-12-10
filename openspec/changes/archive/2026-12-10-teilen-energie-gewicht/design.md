# Design

## Context

Siehe proposal.md, „Why“. Die Energie einer Einheit kommt mit Wert und Methode aus #820 in die Momentaufnahme: als `SharedEnergy` beim Training (auch im Trainingsteil eines Tages) und bei Cardio, als `EnergyKcal`/`EnergyMethod` je Einheit der Woche. Die Seite formatiert nur, was die Momentaufnahme enthält; ausgeblendete Inhalte dürfen dort nicht stehen (Anforderung „Momentaufnahme“). Bei Cardio speichert Gainer `IncludeBodyWeight` immer als `false`. Welche Methoden geschätzt sind, sagt `UnitEnergyMethods.IsEstimate` (`power`, `heartRate`, `speed`, `met`).

Der Fuß der Seite und die Zusammenfassung von `create_share_link` vor der Bestätigung bauen „Enthalten“ und „Ausgeblendet“ mit denselben Methoden `SharePage.Contents` bzw. `SharePage.CardioContents`.

## Goals / Non-Goals

**Goals:**
- Eine Regel an einer Stelle: Die Momentaufnahme enthält keine geschätzte Energie ohne Körpergewicht.
- Seite, Zusammenfassung und App-Sheet sagen dasselbe.

**Non-Goals:**
- Keine Änderung an der Energieschätzung, an MCP-Lesetools oder an der App außerhalb des Teilens.
- Keine Änderung an Makrozielen (siehe „Prüfung weiterer Werte“).

## Decisions

### Regel im Core beim Bau der Momentaufnahme

`SharedEnergy.Visible(kcal, method, withBodyWeight)` liefert die Energie oder null; `SharedEnergy.IsHidden(...)` sagt, ob eine vorhandene Schätzung deshalb fehlt. `ShareWorkoutSnapshots.Build`, `ShareCardioSnapshots.Session` und `SharePeriods.Units` nutzen beide mit `include.BodyWeight`. Bei Cardio ist das immer `false`, also fehlt jede Schätzung.

Verworfen: die Regel erst in der Seite anwenden. Dann stünde der ausgeblendete Wert in der gespeicherten Momentaufnahme, was die Spec verbietet.

### Kennzeichen `EnergyHidden` je Training, Einheit und Cardio-Einheit

Fuß und Woche müssen wissen, dass eine Schätzung fehlt. Die Momentaufnahme trägt dafür `EnergyHidden` (bool) an `SharedWorkout`, `SharedUnit` und `SharedCardioSession`. Das verrät nur, dass eine Schätzung existierte, nicht ihren Wert; der Fuß nennt das ohnehin.

Verworfen: ein Kennzeichen nur auf oberster Ebene. Die Zelle in „Einheiten“ braucht es je Einheit. Verworfen: die Zelle wie fehlende Energie mit „keine Angabe“ füllen; das behauptet, es gäbe keinen Wert.

### Fuß und Zusammenfassung

`SharePage.Contents` und `SharePage.CardioContents` bekommen den Parameter `estimatedEnergyHidden`. „geschätzte Energie“ steht direkt nach „Körpergewicht“ (bei Cardio nach „Notizen“), weil es daraus folgt. `SharePage.EstimatedEnergyHidden(snapshot)` wertet die Kennzeichen aus; der Fuß und `GainerShareTools.Summary` rufen es auf. Die Zusammenfassung liest dafür die Vorschau-Momentaufnahme bei jeder Art, nicht nur bei Cardio. „Energie“ unter „Enthalten“ bleibt bei Training und Tag fest wie bisher: Die Liste nennt die Arten von Inhalten, gemessene Energie gehört weiter dazu.

### Summen

Keine Seite zeigt heute eine Summe der Energie von Einheiten: „Aktive Energie“ des Tages kommt aus Apple Health (gemessen), Woche und Monat summieren keine Einheiten-Energie (`git grep -n -i energ` in `src/Gainer.Api/Sharing` und `src/Gainer.Core/Sharing`). Die Spec hält die Regel für künftige Summen fest; Code braucht es dafür nicht.

### App

Das Sheet von Training und Tag nennt in der festen Zeile „Energie“ und bekommt unter dem Schalter „Körpergewicht“ den Untertitel „Ohne Körpergewicht fehlt auch geschätzte Energie.“ (`GainerListRow.subtitle`). Woche und Monat nennen keine Energie im Sheet und bleiben unverändert. Das Cardio-Sheet hat keinen Schalter „Körpergewicht“; `cardioShareContents` nennt „Energie“ nur noch bei gemessener oder eingetragener Energie (`UnitEnergyMethod.isEstimate`), weil die Seite eine Schätzung nie zeigt. Die Liste „Geteilte Links“ nennt feste Inhalte je Art und bleibt.

### MCP

Die Zusammenfassung folgt dem Fuß. Die Tool-Beschreibung von `create_share_link` sagt: Energie einer Einheit erscheint als Schätzung nur mit `includeBodyWeight`, bei Cardio nur gemessen oder eingetragen. Die ausgelieferten Skills (`git grep -n -i -E 'share|energ' -- src/Gainer.Api/Mcp`) nennen beim Teilen keine Energie; die Zeile in `fitness-data-principles` bleibt richtig und unverändert.

### Datenschutz

`deploy/Caddyfile`, Abschnitt „Geteilte Seiten“: Der Satz „Ist die Energie aus Dauer und Körpergewicht geschätzt, lässt sich daraus dein Körpergewicht ungefähr zurückrechnen, auch wenn du „Körpergewicht“ nicht einschaltest.“ wird zu „Geschätzte Energie erscheint nur zusammen mit dem Körpergewicht.“ Der Absatz zur Cardio-Einheit nennt „gemessene oder eingetragene Energie mit ihrer Herkunft“. Der Edge-Smoke prüft den neuen Satz und bricht ab, wenn „ungefähr zurückrechnen“ noch vorkommt. Die Anforderungen „Datenschutzseite nennt Puls und Energie geteilter Trainings“ und „Datenschutzseite nennt geteilte Cardio-Einheiten“ der Spec `ios-app` ziehen diesen Text nach. Privacy Manifeste sind nicht betroffen: Erhebung, Zwecke und Empfänger der App ändern sich nicht, die Seite zeigt nur weniger.

## Prüfung weiterer Werte

Werte, die eine Seite ohne Körpergewicht zeigt, gerechnet mit den Formeln auf `origin/main`:

| Wert | Rechnung | Ergebnis |
|---|---|---|
| Geschätzte Energie Krafttraining (`met`) | ohne Profil Netto = h · (3,5 · W − 1 · W) = 2,5 · W · h; 60 min, 200 kcal → W = 80 kg, auf etwa 1 kg genau (Dauer und kcal gerundet) | verrät W, wird ausgeblendet |
| Geschätzte Energie Cardio (`speed`, `power`) | VO2 je kg mal W, minus Grundumsatz je Stunde; Distanz und Zeit stehen auf der Seite | verrät W, wird ausgeblendet |
| Geschätzte Energie Cardio (`heartRate`) | Keytel 2005 mit 0,1988 kJ/min je kg (Männer) bzw. −0,1263 (Frauen), braucht Puls, Alter, Geschlecht | ungenauer, als Schätzung trotzdem ausgeblendet (Entscheidung) |
| Aktivitätsausgleich | A(X) − Mittel von A über 28 Tage, A gemessen aus Apple Health, begrenzt auf −250 bis +1.000 kcal | kein Gewichtsterm, bleibt |
| Kalorienziel (berechnet) | Mifflin 10 · W + 6,25 · H − 5 · A ± s, mal Aktivität, plus Sport und Ziel; H, A, Geschlecht und Faktor unbekannt; ±10 cm Größe allein verschieben das Ziel so stark wie ±6,25 kg | nicht auf wenige kg, bleibt |
| Eiweißziel (berechnet) | P = f · W mit f zwischen 1,6 und 2,2 (Standard 2,0); 160 g → 73 bis 100 kg | ohne bekanntes f nicht auf wenige kg; mit angenommenem Standard genau → Folge-Issue |
| Fettziel (berechnet) | F = max(0,8 · W; 0,25 · niedrigeres Tagesziel / 9); liegt F · 36 über dem gezeigten kcal-Ziel ohne Aktivitätsausgleich, greift der Gewichtszweig und W = F / 0,8 ± 0,6 kg; das Kohlenhydratziel = ⌊(kcal − 4P − 9F) / 4⌋ liefert F auch ohne Fettziel | verrät W in einem erkennbaren Teil der Fälle → Folge-Issue |
| Eiweiß je kg, Richtwert je Mahlzeit, Zusammensetzung des Ziels | stehen nur mit Körpergewicht in der Momentaufnahme | bereits geregelt |
| Körperfett in „Kurz erklärt“ | Abweichung / 7.700 kcal je kg | kein Gewichtsterm, bleibt |

Die Makroziele sind ein unklarer Fall: Wer das Fettziel ausblendet, muss auch das Kohlenhydratziel ausblenden, und das betrifft „Makros mit Ziel“ beim Tag, „Makros je Tag“ und „Kurz erklärt“ der Woche und „Ernährung im Schnitt“ des Monats, die die Spec heute ohne Körpergewicht zeigt. Diese Produktentscheidung gehört in ein Folge-Issue (im PR verlinkt) und hält diesen Change nicht auf.

## Risks / Trade-offs

- [Eine geteilte Woche verliert die Energie geschätzter Einheiten] → „ausgeblendet“ in der Zelle und im Fuß erklärt es; mit Körpergewicht erscheint sie wie bisher.
- [Künftige Felder mit Energie umgehen die Regel] → Die Regel steht als eigene Anforderung in `sharing`; neue Felder nutzen `SharedEnergy.Visible`.
- [Makroziele verraten das Gewicht weiter] → Folge-Issue, siehe oben.

## Migration Plan

Keine. Teilen-Links sind in keinem Release; bestehende Momentaufnahmen aus Testumgebungen behalten ihren Stand (Momentaufnahmen ändern sich nach dem Erstellen nicht).
