# Proposal

## Why

Der Review-Brief verlangt, jede Datei der Dateiliste am Head ganz zu lesen (#873). Bei großen Hauptspecs, an die ein Archiv nur einen Abschnitt anhängt, und bei großen Code- und Testdateien mit wenigen Hunks liest der Reviewer wirtschaftlich nur einen Teil und meldet eine Lücke. Der Aufrufer entscheidet dann jede Runde neu, ob sie den Merge blockiert (Belege: PR #870, #875, #936; dort schrieb der Agent den Umfang von Hand in den Brief, ab Schwelle 1.500 Zeilen meldete der Reviewer vollständige Abdeckung).

## What Changes

- `review_brief.py` vermerkt für Hauptspecs (`openspec/specs/<capability>/spec.md`) einen Spec-Umfang und für Textdateien mit mindestens `LARGE_FILE_LINES = 1500` Zeilen am Head einen Hunk-Umfang. Gelöschte Dateien behalten ihren Vermerk mit Vorrang; Binärdateien (NUL-Byte) erhalten keinen Größenvermerk. Zeilenzahl und Binärstatus liest das Skript über die Blob-SHAs aus `git diff --raw` per `git cat-file --batch` über stdin.
- Der Lesesatz im Review-Scope und im Delta-Scope der Merge-Nachprüfung nennt den Umfang der Einträge mit Vermerk; Delta-Einträge tragen denselben Vermerk. Das Berichtsformat lässt „im Spec-Umfang gelesen“ und „im Hunk-Umfang gelesen“ als vollständige Abdeckung zu.
- `code-review/SKILL.md` und `pr-delivery/references/merge-gate.md`: ausgewiesener Spec- oder Hunk-Umfang gilt als vollständige Abdeckung.
- Tests in `tests/skills/test_review_brief.py`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Leseumfang im Review-Brief“; geändert „Review-Brief per Skript“ (Verweis auf den Leseumfang).

## Impact

- Betroffen: `.agents/skills/code-review/scripts/review_brief.py`, `.agents/skills/code-review/SKILL.md`, `.agents/skills/pr-delivery/references/merge-gate.md`, `tests/skills/test_review_brief.py`. Keine Produktfunktion, keine APIs oder Datenmodelle.
- Security: git erhält nur geprüfte SHAs; Blobs werden über stdin per SHA gelesen, keine Pfade als git-Argument (Sonar S8705). Kein Netz, kein `gh`.
- Breaking Changes: keine. Kleine Dateien bleiben ganz zu lesen.
- Non-Goals: Sonderregeln für generierte Migrationen, Befundformat und Kostenzahl (#868), Übernahme von Abdeckung über Main-Merges (#877, bereits gemergt).
