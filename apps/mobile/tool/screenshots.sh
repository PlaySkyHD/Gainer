#!/usr/bin/env bash
# Nimmt Screenshots vieler App-Zustände mit Beispieldaten auf, in Hell und
# Dunkel, mit den gebündelten App-Schriften Geist und Geist Mono und Inter als
# Ersatz für SF Pro in Systemoberflächen. Für Design-Reviews anhand von
# Bildern; die Szenarien stehen in test/screenshots/screenshot_scenarios.dart.
#
# Nutzung (aus apps/mobile):
#   tool/screenshots.sh                         # alle Szenarien, hell + dunkel
#   tool/screenshots.sh --filter 'nutrition|goal' --theme dark
#   tool/screenshots.sh --out /tmp/shots --scale 3 --text-scale 1.4
#   tool/screenshots.sh --high-contrast        # „Kontrast erhöhen“ (iOS)
#   tool/screenshots.sh --world mitternacht    # Farbwelt: signal (Graphit), mitternacht, iris
# Ergebnis: <out>/<theme>/<id>.png, Übersichtsbögen <out>/contact-*.png und
# <out>/index.md mit Beschreibung und Fehlern. Standard-Ausgabe:
# ../../artifacts/mobile/screenshots (nicht versioniert).
set -euo pipefail

self="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)/$(basename -- "$0")"
CDPATH='' cd -- "$(dirname -- "$0")/.."

out="../../artifacts/mobile/screenshots"
filter='.*'
themes='light,dark'
scale=2
text_scale=1
high_contrast=0
world=signal
while [[ $# -gt 0 ]]; do
  case "$1" in
    --out) out="$2"; shift 2 ;;
    --filter) filter="$2"; shift 2 ;;
    --theme) themes="$2"; [[ "$themes" == both ]] && themes='light,dark'; shift 2 ;;
    --scale) scale="$2"; shift 2 ;;
    --text-scale) text_scale="$2"; shift 2 ;;
    --high-contrast) high_contrast=1; shift ;;
    --world) world="$2"; shift 2 ;;
    -h|--help) sed -n '2,15p' "$self"; exit 0 ;;
    *) echo "Unbekannte Option: $1" >&2; exit 64 ;;
  esac
done

fonts="${GAINER_SCREENSHOT_FONTS:-$HOME/.cache/gainer-ui-fonts}"
if [[ ! -f "$fonts/Inter-SemiBold.ttf" ]]; then
  echo "Lade Inter 4.1 (OFL, Ersatz für SF Pro) nach $fonts …" >&2
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/inter.zip" \
    https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip
  mkdir -p "$fonts"
  for weight in Regular Medium SemiBold Bold; do
    unzip -o -j -q "$tmp/inter.zip" \
      "extras/ttf/Inter-$weight.ttf" "extras/ttf/InterDisplay-$weight.ttf" \
      -d "$fonts"
  done
fi

# Ids aus GainerColorWorlds.all; eine neue Welt braucht die Freigabe des
# Besitzers und steht dann auch hier.
case "$world" in
  signal|mitternacht|iris) ;;
  *) echo "Unbekannte Farbwelt: $world (bekannt: signal, mitternacht, iris)" >&2; exit 64 ;;
esac

mkdir -p "$out"
out="$(CDPATH='' cd -- "$out" && pwd)"
# Ein gefilterter Lauf ersetzt nur seine eigenen Bilder.
if [[ "$filter" == '.*' ]]; then
  rm -rf "$out/light" "$out/dark"
fi
rm -f "$out"/contact-*.png "$out/index.md"

GAINER_SCREENSHOT_OUT="$out" \
GAINER_SCREENSHOT_FONTS="$fonts" \
GAINER_SCREENSHOT_FILTER="$filter" \
GAINER_SCREENSHOT_THEMES="$themes" \
GAINER_SCREENSHOT_SCALE="$scale" \
GAINER_SCREENSHOT_TEXT_SCALE="$text_scale" \
GAINER_SCREENSHOT_HIGH_CONTRAST="$high_contrast" \
GAINER_SCREENSHOT_WORLD="$world" \
  flutter test --reporter failures-only test/screenshots/app_screenshots_test.dart

echo "Screenshots: $out"
find "$out" -name '*.png' | sort | sed "s|^$out/|  |"
if grep -q '## Fehlgeschlagen' "$out/index.md" 2>/dev/null; then
  sed -n '/## Fehlgeschlagen/,$p' "$out/index.md"
fi
