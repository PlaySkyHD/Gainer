# Design

## Context

`IDE0028` steht in `.editorconfig` auf `warning`; `TreatWarningsAsErrors` und `EnforceCodeStyleInBuild` machen den Befund zum Buildfehler. SDK 10.0.103 meldet ihn für `new MultipartFormDataContent()` mit folgenden `Add`-Aufrufen, 10.0.402 und 10.0.405 melden diese Stellen nicht.

## Goals / Non-Goals

**Goals:**

- `main` baut mit der Untergrenze aus `global.json` und mit dem SDK der CI.
- Niemand muss sein SDK aktualisieren.

**Non-Goals:**

- Änderungen an SDK-Auswahl, Analyzer-Regeln oder CI.

## Decisions

- **Sammlungsinitialisierer an den neun Fundstellen.** Die Form steht in derselben Datei schon viermal, und alle drei geprüften SDKs nehmen sie an.
- **Untergrenze nicht anheben.** 10.0.405 oder 10.0.402 zwänge Rechner mit 10.0.103 zum Update, obwohl neun Stellen in einer Testdatei genügen.
- **`IDE0028` nicht abschwächen.** Die Prüfung ginge für den ganzen Code verloren.
- **Kein eigener CI-Job mit 10.0.103.** Ein zusätzlicher voller Build je PR wäre für einen bisher einmaligen Fall zu teuer.

## Risks / Trade-offs

- [Die CI baut nur mit dem neueren SDK; ein neuer Befund, den nur 10.0.103 meldet, fällt erst lokal auf] → `backend.instructions.md` gibt den Weg zur Behebung vor.
