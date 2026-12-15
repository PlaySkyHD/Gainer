# Tasks

## 1. Skill

- [x] 1.1 `.agents/skills/code-review/SKILL.md` Schritt 6: nach dem Satz zu `review-<issue>-prior.md` die Schreibweise (Datei-Schreibwerkzeug oder gequoteter Heredoc `<<'EOF'`, dessen Abschlusswort keine Inhaltszeile allein bildet, SHAs als Text) samt Grund ergänzen.
- [x] 1.2 Schritt 4: im Satz zum Anhängen der Ergänzungen an den Brief „(Schreibweise wie die Prior-Datei in Schritt 6)“ ergänzen.

## 2. Prüfungen

- [x] 2.1 Verhalten nachstellen: `cat <<EOF` mit einer Backtick-Zeile ersetzt den Befehl, `cat <<'EOF'` gibt die Zeile unverändert aus; eine Inhaltszeile `EOF` beendet auch den gequoteten Heredoc, und die Folgezeile läuft als Befehl.
- [x] 2.2 `git grep -n "gequoteten Heredoc"` und `git grep -n "Schreibweise wie die Prior-Datei"` auf `.agents/skills/code-review/SKILL.md` treffen Schritt 6 beziehungsweise Schritt 4.
- [x] 2.3 `openspec validate code-review-prior-file-quoted-heredoc --strict` mit der gepinnten CLI, `python3 scripts/check_skill_layers.py`, `python3 -m unittest tests.skills.test_review_brief` und `scripts/lint.sh` grün.
