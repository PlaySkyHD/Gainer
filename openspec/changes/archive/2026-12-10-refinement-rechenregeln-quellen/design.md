## Context

Siehe proposal.md, Abschnitt Why. Belege auf `origin/main` 590c0ccf am 2026-12-10:

- `refinement-readiness.md`, Abschnitt „Designphase im Refinement“ (Z. 11–28), enthält keinen Punkt zu fachlichen Quellen oder zum Erwartungswert von Rechenregeln. `git grep -n -i -E 'Studie|Review mit Jahr|fachliche Quelle|Versatz' origin/main -- .agents` findet nichts.
- Paketprüfung Punkt 3 „Randfälle und Rundung“ (Z. 36) verlangt, jede Formel für Zweige und Grenzwerte durchzurechnen. Das betrifft einzelne Fälle, nicht den Mittelwert über viele Tage, und gilt nur für gemeinsam refinete Issues.
- #819 hält unter „Kritik am vorigen Entwurf (Median, nur Bonus)“ den Fehler fest: `E[max(0, X − Basis)] > 0`, bei σ = 200 kcal `0,399 · σ · 0,75 ≈ 60 kcal` pro Tag. Nachgerechnet: `E[max(0, X − μ)] = σ/√(2π) ≈ 0,3989 · 200 = 79,8 kcal`, mal 0,75 ergibt 59,8 kcal.
- Die im Vorschlag genannten Regelkreise bestehen: `tdee-observed-v1` in `openspec/specs/nutrition-targets/spec.md`, Anforderung „Beobachteter Gesamtumsatz“, und die Anforderung „Auslöser Rate verfehlt“ in derselben Spec.

## Goals / Non-Goals

Goals: Ein Refinement, das Messwerte in Ziele, Budgets oder Empfehlungen übersetzt, belegt jede Regel und Konstante und erkennt einen Dauerversatz vor dem Entwurf.

Non-Goals: keine Prüfung per Skript, ob ein Issue Quellen nennt; das bleibt Sorgfalt im Refinement. Kein neuer Prüfpunkt im Delivery-Preflight.

## Decisions

- **Eigener Punkt direkt nach „Gewählte Lösung mit Begründung …“.** So steht es im Issue. Der Punkt zur gewählten Lösung verlangt Begründung und Alternativen; Quelle und Versatzprüfung einer Rechenregel sind die fachliche Begründung dieser Lösung. Verworfen: ein Zusatz in Paketprüfung Punkt 3, weil die Paketprüfung nur gemeinsam refinete Issues betrifft und #819 auch allein den Fehler gehabt hätte. Verworfen: Verlängerung des Punkts „Gewählte Lösung …“, der schon die Regel zum Sync-Zähler (#838) trägt.
- **Wortlaut aus dem Issue unverändert.** Er nennt die drei bekannten Auslöser (einseitige Begrenzung, Median bei additiven Größen, bestehende Regelkreise) und erlaubt einen gewollten Versatz, wenn Größe und Begründung festgehalten sind. So bleibt ein bewusstes Sicherheitspolster möglich.
- **Spec-Anforderung als Quelle zulässig.** Übernimmt eine Regel eine Konstante aus einer bestehenden Spec (etwa die Energiedichte aus `tdee-observed-v1`), ist deren Herkunft dort schon entschieden. Eine zweite Studie zu verlangen, würde nur Arbeit doppeln.
- **ADDED statt MODIFIED.** Die Pflicht ist neu und bekommt nach `implement-issue` Schritt 2 eine eigene Anforderung, statt „Designphase und belegte Refinement-Bereitschaft“ zu verlängern.
- **Eigene Testdatei.** #839 und #871 ändern danach dieselbe Readiness-Datei; ein eigener Test hält Konflikte klein, wie bei #846 und #848. Der Test prüft Wortlaut, Stelle zwischen den Nachbarpunkten und dass die genannten Spec-Bezüge auf `main` bestehen, damit eine Umbenennung in `nutrition-targets` auffällt.

## Risks / Trade-offs

- [Refinements kleiner Rechenänderungen werden länger] → Die Regel gilt nur für Regeln, die Messwerte in Ziele, Budgets oder Empfehlungen übersetzen; die Designphase bleibt proportional zur Änderung (Z. 13). Ein Verweis auf die bestehende Spec-Anforderung genügt als Quelle.
- [Die Beispiele `tdee-observed-v1` und „Auslöser Rate verfehlt“ veralten] → Der Test schlägt fehl, wenn eines davon aus `nutrition-targets` verschwindet.
