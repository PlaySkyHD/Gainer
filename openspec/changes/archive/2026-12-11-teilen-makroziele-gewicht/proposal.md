# Proposal

## Why

Die geteilte Seite eines Tages zeigt das Tagesziel mit Kalorien und Makros, auch wenn der Nutzer „Körpergewicht“ nicht einschaltet. Die Makroziele eines berechneten Ziels hängen vom Körpergewicht W ab: Das Fettziel ist max(0,8 · W; 0,25 · niedrigeres Tagesziel / 9), im Gewichtszweig folgt W = Fett / 0,8 auf etwa 0,6 kg genau, und das Kohlenhydratziel ⌊(kcal − 4 · Eiweiß − 9 · Fett) / 4⌋ liefert das Fett auch ohne Fettziel. Woche und Monat zeigen dieselben Werte als Ziele je Tag und als mittleres Ziel. Wer die Seite sieht, kann so das ausgeblendete Gewicht zurückrechnen (#931, Rechnung in `openspec/changes/archive/2026-12-10-teilen-energie-gewicht/design.md`). Die Teilen-Seiten sind noch in keinem Release; die Lücke soll vor v0.6.0 geschlossen sein.

## What Changes

- Ohne „Körpergewicht“ enthalten Momentaufnahme und Seite eines Tages bei einem Ziel, das nicht sicher von Hand gesetzt ist, nur das kcal-Ziel. Eiweiß-, Kohlenhydrat- und Fettziel fehlen und damit alles, was daraus folgt („Eiweiß erreicht“ und „unter Ziel“). Ein von Hand gesetztes Ziel behält seine Makroziele; es enthält keinen Gewichtsterm.
- Woche und Monat: Ziele je Tag folgen derselben Regel. Hat ein Tag des Zeitraums ein solches Ziel, nennen das mittlere Ziel und „Kurz erklärt“ nur das kcal-Ziel. In „Makros je Tag“ entfällt der Strich am Ziel an Tagen ohne sichtbares Makroziel.
- Gegessene Kalorien und Makros bleiben, ebenso das kcal-Ziel.
- Der Fuß der Seite und die Zusammenfassung von `create_share_link` nennen „Makroziele“ unter „Ausgeblendet“, wenn deshalb Makroziele fehlen. Die Karte „Makros“ eines Tages sagt dann, warum. Die Beschreibung des MCP-Tools nennt die Regel.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `sharing`: Makroziele eines berechneten Ziels erscheinen nur mit Körpergewicht, bei Tag, Woche und Monat; Hinweis in Fuß und Karte.
- `ai-connector`: Die Zusammenfassung von `create_share_link` nennt ausgeblendete Makroziele; die Tool-Beschreibung nennt die Regel.

## Impact

- Server: `src/Gainer.Core/Sharing` (Regel `SharedMacros.VisibleTarget`, Kennzeichen in der Momentaufnahme, mittleres Ziel von Woche und Monat), `src/Gainer.Api/Sharing` (Ziel des Tages und der Tage eines Zeitraums, Fuß, Karte „Makros“, „Makros je Tag“), `src/Gainer.Api/Mcp/GainerShareTools.cs` (Zusammenfassung, Tool-Beschreibung).
- App, Datenschutzseite und Edge-Smoke bleiben unverändert (Begründung in design.md).
- Kein Sync-Protokoll, keine Migration, keine Änderung der REST-Verträge. Bestehende Links gibt es in keinem Release.
