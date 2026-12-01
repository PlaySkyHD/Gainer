# Übersicht der MCP-Skills

`build.py` erzeugt aus `src/Gainer.Api/Mcp/Skills/` eine durchsuchbare Übersicht: Skill-Karte, Zeilen je Datei, Frontmatter, Gliederung und eine Leseansicht mit dem vollen Markdown jeder Datei.

```bash
python3 -I scripts/skills-overview/build.py --base origin/main
python3 -m http.server 8000 --bind 0.0.0.0 -d /tmp/gainer-skills-overview
```

Das Skript schreibt nur nach `<Temp-Verzeichnis>/gainer-skills-overview` (der Pfad steht in der letzten Zeile der Ausgabe): `index.html` und `skills-content.json`. Ein frei wählbares Ausgabeverzeichnis gibt es bewusst nicht, und `--base` nimmt nur einfache Branch-, Tag- oder Commit-Namen an (Sonar-Regeln gegen Pfad- und Argument-Injection). Die Ausgabe gehört nicht ins Repo. Die Leseansicht lädt `skills-content.json` per `fetch`, deshalb über einen Webserver öffnen, nicht über `file://`. „neu“ und „geändert“ beziehen sich auf `--base` (Standard `main`).

Veröffentlichte Fassung: https://claude.ai/artifact/U2wQY6YXDU6VyEWgceLCe4. Zum Aktualisieren `build.py` laufen lassen und `index.html` mit `skills-content.json` als zusätzlicher Datei unter derselben URL veröffentlichen (Artifact-Tool mit `url`, das Artifact vorher einmal lesen).

Für einen neuen Skill in `build.py` einen Eintrag in `GROUP` und `PURPOSE` ergänzen. Fehlt er, bleibt „Wofür“ leer und der Skill steht unter „Weitere“.

Die Seite lädt zur Laufzeit marked 12.0.2 (MIT) und DOMPurify 3.1.6 (Apache-2.0 oder MPL-2.0) von cdnjs sowie Schriften von Google Fonts. Die Skripte tragen SRI-Hashes (`integrity`); bei einem Versionswechsel den Hash neu setzen, etwa aus `https://api.cdnjs.com/libraries/<name>/<version>?fields=sri`. Nichts davon wird gebündelt oder mit der App ausgeliefert, deshalb stehen sie nicht in `THIRD_PARTY_NOTICES.md`.
