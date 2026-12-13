# Design

## Entscheidungen

- **Ein Change für #933 und #928:** Beide ändern denselben Datenschutz-Punkt (Satz anhängen, Punkt direkt danach) und dieselbe Spec; getrennte PRs würden nur Konflikte erzeugen. #933 führt.
- **Pointer statt Prüfskript (#933):** Die Requirements in `ios-app` lassen sich nicht automatisch dem Seitentext zuordnen, ohne Wortlaut-Tests einzuführen, die `testing.instructions.md` ausschließt. Ein konkreter Fundort mit `git grep` genügt (Kategorie Navigation).
- **Edge-Smoke nicht genannt:** Seit #938/#939 prüft der Smoke nur Status, Content-Type, CSP, kein `<script` und die Platzhalterzahl. Ein Verweis darauf würde in Textänderungen falschen Scope erzeugen.
- **Beispiel nach Stand #930 (#928):** Der Vorschlag aus dem Issue nannte nur den Rückschluss; seit #930 erscheint geschätzte Energie nur zusammen mit dem Körpergewicht. Das Beispiel nennt diesen Ausgang.
