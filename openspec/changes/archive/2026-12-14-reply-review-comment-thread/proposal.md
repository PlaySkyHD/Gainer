# Proposal

## Why

`leaving-pr-comments/SKILL.md` sagt nur „Resolve a review thread only after its response was posted successfully.“ Kein Werkzeug bindet die Antwort und das Auflösen an denselben Thread. In PR #906 antwortete ein Agent auf Kommentar 4873518409 und löste danach per `resolveReviewThread` den einzigen noch offenen Thread, ohne dessen Kommentare zu lesen. Der Thread gehörte zu einem neuen, unbeantworteten Befund, der damit als gelöst markiert war. Dieselbe Handkette aus `gh api` und `gh api graphql` baute der Agent dreimal von Hand. Issue #909.

## What Changes

- Neues Skript `.agents/skills/leaving-pr-comments/scripts/reply_review_comment.py`: `--repo --pr --comment-id --body-file [--resolve]`. Es prüft die Eingaben und den Pfad der Body-Datei vor jedem API-Aufruf, postet die Antwort über `POST repos/<repo>/pulls/<n>/comments/<id>/replies` und löst mit `--resolve` nur den Review-Thread, dessen Kommentare genau diese ID enthalten (Suche paginiert über `reviewThreads`). Scheitert die Antwort oder gibt es keinen bzw. mehr als einen passenden Thread, löst es nichts und endet mit Exit 1. Ausgabe als JSON `{reply_url, thread_id, resolved}`.
- `leaving-pr-comments/SKILL.md`: `direct_scripts` nennt das Skript; der Satz zum Auflösen wird durch den Skriptaufruf ersetzt; die Herkunftszeile nennt das Skript als Gainer-Änderung.
- Test `tests/skills/test_reply_review_comment.py` über `main(argv)` mit ersetztem `request`/`graphql`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: ADDED „Antwort und Auflösen eines Review-Threads per Skript“.

## Impact

- Betroffen: `.agents/skills/leaving-pr-comments/` (SKILL.md, neues Skript), `tests/skills/`, Hauptspec `agent-workflows`. Keine Produktfunktion, keine App- oder Backend-API, keine Daten.
- Nutzt den vorhandenen Transport `scripts/github_api.py` (`request`, `graphql`, `diagnostic`). Der Body bleibt unverändert; die Attribution nach dem Skill steht in der Body-Datei.
- GitHub akzeptiert für `/replies` nur die ID eines Top-Level-Kommentars (OpenAPI-Beschreibung, Operation `pulls/create-reply-for-review-comment`); der Skilltext sagt das.
- Verworfen: nur Prosa („Thread erst per GraphQL suchen“), weil genau diese Handkette scheiterte; Auflösen über Datei und Zeile, weil mehrdeutig.
