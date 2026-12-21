## 1. Statusfeld schließt getippten Satz ab

- [x] 1.1 Roter Widget-Test in `test/ui/training/set_input_focus_test.dart`: Kg und Wdh. eintippen, im Feld bleiben, Statusfeld tippen → Satz erfasst, Tastatur zu, eine Rückmeldung; Prüfung: Lauf ohne Fix rot
- [x] 1.2 `set_row.dart`: Statusaktionen als `SetStatusActions` (ersetzt `onLabelTap`/`onReopen`, S107-Bestand 23 → 22) mit neuer Aktion `complete`, Vorrang Vorwert > Abhaken > Wieder öffnen (Platzhalter im leeren Feld geht vor, etwa optionales Zusatzgewicht), VoiceOver „Satz n, abhaken“; Prüfung: Test aus 1.1 und Semantik-Test sowie Test „optionales Zusatzgewicht“ grün
- [x] 1.3 `workout_block_card.dart`: `complete` bei ausstehendem vollständigem Satz, Handler über `_settledSet` und `settleSet`; Prüfung: Tests aus 1.1 und Doppeltipp-Test grün
- [x] 1.4 Betroffene Flutter-Tests, `flutter analyze`, `dart format`, Lints und kognitive Komplexität grün
- [x] 1.5 `tools/openspec/openspec.sh validate haken-schliesst-getippten-satz-ab --strict` grün
