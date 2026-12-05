# Design

## Context

`SectionParser` liefert für den Kommentar aus PR #692 bereits einen Verification-Block mit Elternbadge `Dependencies 0/51 checked`, Text `Rules No rules evaluated` und zwei Kindern: `Dependencies` (Badge `0/51 checked`, Body-Badges `Not checked`, Textzeilen wie ``⬜ `analyzer@13.3.0` Not checked`` und `46 more dependencies`) und `Functional validation`. `verification_reason()` prüft heute alle Badges und Textzeilen gegen globale Allowlisten und lehnt deshalb ab.

## Goals / Non-Goals

**Goals:** Neutrale, nicht geprüfte Dependencies kontextgebunden als harmlos erkennen; alle bisherigen Fälle unverändert klassifizieren.

**Non-Goals:** Geprüfte Dependencies bewerten, globale Allowlist für `Not checked` oder `0/N`, Änderungen an `gitar_reason`/`harmless_reason`, Parser oder Watch-Zeitsteuerung.

## Decisions

- **Dependencies-Kinder vorab abtrennen.** `verification_reason()` trennt direkte Kinder mit Titel `Dependencies` ab und prüft sie mit einem eigenen Helfer `dependency_total()`. Er liefert die Gesamtzahl `N` nur, wenn das Kind keine eigenen Kinder hat, seine Summary nur aus Titel und genau einem Badge `0/<N> checked` besteht, seine Body-Badges ausschließlich `Not checked` sind und jede Textzeile per `fullmatch` eine Paketzeile oder `<M> more dependencies` ist. Sonst `None` → Handlung. Die übrigen Kinder und der Eigentext laufen durch die bestehende Prüfung (`VERIFICATION_PARTS`, `VERIFICATION_LINES`, `NEUTRAL_VERIFICATION`). Damit greifen die neuen Muster nur innerhalb des Dependencies-Teils; Paketzeilen anderswo scheitern an `VERIFICATION_LINES`.
- **Elternbadge.** Badges im Verification-Summary der Form `Dependencies 0/<N> checked` werden nur akzeptiert, wenn es genau einen Dependencies-Teil gibt und alle Zähler dieselbe Gesamtzahl tragen. Ohne Dependencies-Teil bleibt das Badge unbekannt → Handlung. Andere Elternbadges laufen wie bisher gegen `NEUTRAL_VERIFICATION`.
- **Muster.** Zähler `0/<N> checked` und `Dependencies 0/<N> checked`, Paketzeile ``⬜ `<paket>@<version>` Not checked``, Rest `<M> more dependencies`, jeweils per `fullmatch`. Ziffern als `\d` mit `re.ASCII` (Sonar `python:S6353`), damit nur ASCII-Ziffern passen. Die Paketzeile fängt den Inhalt zwischen den Backticks ohne Leerzeichen und Backticks; ein Helfer trennt ihn am letzten `@` und verlangt nicht leeres Paket und Version. So darf der Paketname `@` enthalten (Scoped Packages), ohne benachbarte überlappende Quantoren im Muster.
- **Gesamtentscheidung unverändert.** Ein neutraler Verification-Abschnitt liefert weiterhin `""`; nur eine CI-/Review-Begründung macht den Kommentar zu Info. Spinner, Autor, Inline-Pfad und unbekannte Abschnitte bleiben über `gitar_reason`/`harmless_reason` abgesichert.
- **Komplexität.** Kleine Helfer statt verschachtelter Bedingungen, damit S3776 (Python, Schwelle 15) eingehalten bleibt; keine rekursiven Comprehensions.

## Risks / Trade-offs

- Gitar kann das Format erneut ändern; dann bleibt der Kommentar konservativ Handlung, was der bisherige Vertrag ist.
- Info bedeutet nur „kein Handlungsbedarf aus diesem Kommentar“, keinen Prüf- oder Sicherheitsnachweis für Dependencies.
