# Design

## Context

`scripts/testflight_refresh.py distribute` (Job `distribute` in `testflight-refresh.yml`) wartet per `asc.wait_for_build` auf `VALID`, setzt den festen What-to-Test-Text und führt bei gesetzter Variable `find_group`, `add_to_group` und `submit_for_review` aus. `release.yml` lädt über `mobile.yml` hoch und setzt What to Test im Job `testflight-notes`. `mobile.yml` lädt im Job `signed-ipa` hoch, sowohl bei `workflow_dispatch` als auch bei `workflow_call` aus `release.yml` und `testflight-refresh.yml`; bei `workflow_call` ist `github.event_name` das Event des Aufrufers.

## Goals / Non-Goals

**Goals:** Jeder Upload aus Release oder manuellem Dispatch erreicht die externe Gruppe, mit derselben Logik und denselben Fehlerregeln wie die Erneuerung.

**Non-Goals:** Änderung von `decide`, `testflight-refresh.yml` oder des What-to-Test-Texts; Retry-Logik über die vorhandene des API-Clients hinaus.

## Decisions

- **Neues Unterkommando `assign` statt Flag an `distribute`.** `distribute` setzt immer den Erneuerungstext; ein eigenes Kommando hält diesen Pfad unverändert und macht im Workflow sichtbar, dass What to Test nicht angefasst wird. Der Gruppenteil (Variable lesen, Gruppe suchen, zuweisen, einreichen, Notice ohne Variable, Summary-Zeilen) wandert in eine gemeinsame Funktion `assign_external_group`, die beide Kommandos nutzen. Kein zweiter API-Client, keine neue Abhängigkeit.
- **Build-Nummer im Format von `mobile.yml`.** Release und manueller Upload nutzen ohne Override `run_number.run_attempt` (z. B. `57.1`); `assign` akzeptiert deshalb die CFBundleVersion, die `signed-ipa` prüft (Hauptkomponente 1–9999, bis zu zwei weitere Komponenten 0–99). `distribute` behält seine strengere Prüfung (nur Hauptkomponente), weil `decide` immer eine einfache Zahl liefert.
- **Eigener Job statt Schritt in `testflight-notes`.** `testflight-notes` wird ohne App-Notes übersprungen; die Zuweisung soll aber immer laufen. `needs: [validate, ios, testflight-notes]` mit `always() && needs.ios.result == 'success'` ordnet sie nach dem Notes-Text, ohne von dessen Ergebnis abzuhängen. `publish` hängt wie bei `testflight-notes` nicht von ihm ab.
- **Input `distribute_external` mit getrennten Defaults.** Dispatch `true` (manuelle Uploads gehen standardmäßig an externe Tester), Call `false`, damit `release.yml` und `testflight-refresh.yml` ohne Änderung nicht doppelt zuweisen; sie haben ihre eigenen Jobs. Die Job-Bedingung verlangt zusätzlich `github.event_name == 'workflow_dispatch'`, `upload_testflight`, `main` und Erfolg von `signed-ipa`.
- **Verworfen:** Altersmessung am Gruppen-Build (A) und Handschritt (C), siehe Issue #652.

## Risks / Trade-offs

- [Upload erfolgt, Zuweisung schlägt fehl] → Lauf ist rot; RUNBOOK nennt den Handweg (Build in App Store Connect der Gruppe hinzufügen oder Job neu starten).
- [Jeder manuelle Upload geht zur Beta-Prüfung] → per `distribute_external=false` abschaltbar.
- [Workflow-Aufrufer dispatcht selbst (`release.yml`)] → `github.event_name` ist dann `workflow_dispatch`; der Call-Default `false` verhindert den Job trotzdem.

## Migration Plan

Keine Migration. Wirkung beim nächsten Release oder manuellen Upload des Betreibers. Rückweg: Revert des PRs; bis dahin `distribute_external=false` für manuelle Uploads.
