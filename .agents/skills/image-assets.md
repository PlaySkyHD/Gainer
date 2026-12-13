# Bilder auf `pr-assets` hochladen

Gemeinsamer Weg für Bilder in PR-Beschreibungen und Issue-Bodys. GitHub hat keine API, um Bilder dort hochzuladen. Bilder landen deshalb auf dem Branch `pr-assets`. Er enthält nur Bilder, wird nie gemergt und startet keine CI.

## Öffentlichkeit

Das Repo ist öffentlich, und ein hochgeladenes Bild bleibt öffentlich, auch nachdem es gelöscht wurde. Nur Test- oder Fixture-Daten verwenden, nie ein echtes Konto. Jedes Bild vor dem Upload ansehen und auf echte Fitnessdaten, Namen, E-Mail-Adressen, Tokens und Benachrichtigungen prüfen.

## Ordner

Jeder Upload legt seine Bilder in einen Ordner auf `pr-assets`:

- Für einen PR: der Branchname des PRs, also `git branch --show-current` im Worktree des PRs.
- Für ein Issue: `issue-<nummer>`, etwa `issue-832`.

## Upload

Aus einem beliebigen Worktree des Repos ausführen. `folder` und `shots` am Blockanfang setzen. Der Block nutzt einen eigenen Index über `GIT_INDEX_FILE` und ändert weder Checkout noch Index:

```bash
set -euo pipefail
folder=<ordner>
shots=(/abs/path/before.png /abs/path/after.png)
tmp=$(mktemp -d); export GIT_INDEX_FILE="$tmp/index"
parent=$(git ls-remote origin refs/heads/pr-assets | cut -f1)
if [[ -n $parent ]]; then git fetch -q origin pr-assets; git read-tree "$parent"; fi
for f in "${shots[@]}"; do
  git update-index --add --cacheinfo "100644,$(git hash-object -w "$f"),$folder/$(basename "$f")"
done
commit=$(git commit-tree "$(git write-tree)" ${parent:+-p "$parent"} -m "chore: images for $folder")
unset GIT_INDEX_FILE; rm -rf "$tmp"
git push origin "$commit:refs/heads/pr-assets"
echo "https://raw.githubusercontent.com/PlaySkyHD/Gainer/$commit/$folder/"
```

Wird der Push abgelehnt, weil jemand vorher gepusht hat, den Block erneut ausführen.

## Einbinden

An die ausgegebene URL den Dateinamen anhängen. Die URL ist auf den Commit gepinnt; spätere Uploads ändern sie nicht. Beispiel mit vorher und nachher:

```markdown
| Before | After |
| --- | --- |
| <img src="https://raw.githubusercontent.com/PlaySkyHD/Gainer/<commit>/<ordner>/before.png" width="300"> | <img src="https://raw.githubusercontent.com/PlaySkyHD/Gainer/<commit>/<ordner>/after.png" width="300"> |
```

Ein einzelnes Bild genügt als `<img src="…/<commit>/<ordner>/<datei>.png" width="300">`.
