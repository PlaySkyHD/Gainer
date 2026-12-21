## Why

Seit #816 gilt ein eingetippter Satz erst als erfasst, wenn das Feld den Fokus verliert. Bleibt der Cursor nach Kg und Wdh. im Feld, hat das Statusfeld rechts keine Aktion: Es gibt keinen Vorwert mehr zu übernehmen, und der Satz zählt noch nicht als erfasst. Ein Tipp aufs Kästchen bewirkt nichts; der Nutzer muss in die nächste Zeile wechseln, damit Haken und Pausenvorwahl erscheinen (#1137).

## What Changes

- Das Statusfeld eines Satzes, den eine laufende Eingabe vollständig gemacht hat, ist tippbar. Der Tipp verlässt das Feld und erfasst den Satz über denselben Abschluss wie ein Feldwechsel: genau einmal Haptik, Ansage, Haken, Tönung und Pausenvorwahl bzw. Autostart.
- VoiceOver liest dort „Satz n, abhaken“ als Taste.
- Leere oder unvollständige Zeilen (Vorwert übernehmen oder nur Anzeige) und erfasste Sätze (wieder öffnen) bleiben unverändert. Würde ein angezeigter Platzhalter ein leeres Feld füllen (etwa optionales Zusatzgewicht), übernimmt der Tipp weiterhin den Vorwert.

Non-Goals: Tipp außerhalb beendet die Eingabe allgemein; Erfassen schon während des Tippens.

Keine Änderung an Daten, Sync, Backend, MCP, Uhr oder Datenschutz.

## Capabilities

### New Capabilities

### Modified Capabilities
- `training-session`: Statusfeld schließt einen getippten, vollständigen Satz ab.

## Impact

`apps/mobile/lib/ui/features/training/set_row.dart`, `apps/mobile/lib/ui/features/training/workout_block_card.dart`, Tests in `apps/mobile/test/ui/training/set_input_focus_test.dart`, Aufrufer in `set_row_draft_test.dart` und `color_world_specimen_test.dart`, S107-Bestand in `tools/dart-complexity/parameter_baseline.dart`.
