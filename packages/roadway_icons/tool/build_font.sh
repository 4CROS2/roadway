#!/usr/bin/env bash
# Regenerates fonts/RoadwayIcons.ttf and lib/src/roadway_icons.g.dart.
#
#   tool/build_font.sh            # build; fetches missing base SVGs
#   tool/build_font.sh --fetch    # also re-fetch every base SVG listed in
#                                 # icons.txt (stock/<Name>) from npm
#
# Needs python3 (fontTools and skia-pathops are installed into a throwaway
# venv) and, when fetching, npm. Override the venv location with
# ROADWAY_ICONS_VENV. Base art license: see LICENSE.
set -euo pipefail

BASE_PACKAGE="@hugeicons/core-free-icons@4.5.1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SVG_DIR="$ROOT/tool/svg"
VENV="${ROADWAY_ICONS_VENV:-${TMPDIR:-/tmp}/roadway_icons_venv}"

if [[ ! -x "$VENV/bin/python" ]]; then
  python3 -m venv "$VENV"
fi
"$VENV/bin/python" -c 'import fontTools, pathops' 2>/dev/null \
  || "$VENV/bin/pip" install --quiet --disable-pip-version-check \
    'fonttools>=4.50' 'skia-pathops>=0.8'

need_fetch=false
[[ "${1:-}" == "--fetch" ]] && need_fetch=true
while read -r dart src _; do
  [[ -z "${dart:-}" || "$dart" == \#* ]] && continue
  [[ "$src" == stock/* ]] || continue
  [[ -f "$SVG_DIR/${src#stock/}.svg" ]] || need_fetch=true
done < "$ROOT/tool/icons.txt"

if $need_fetch; then
  work="$(mktemp -d)"
  trap 'rm -rf "$work"' EXIT
  for attempt in 1 2 3; do
    (cd "$work" && npm pack "$BASE_PACKAGE" --silent >/dev/null) && break
    echo "npm pack failed (attempt $attempt), retrying..." >&2
    sleep 3
  done
  tar xzf "$work"/*.tgz -C "$work"
  "$VENV/bin/python" -I "$ROOT/tool/build_font.py" "$ROOT" --import "$work/package"
fi

"$VENV/bin/python" -I "$ROOT/tool/build_font.py" "$ROOT"

if command -v fvm >/dev/null; then
  (cd "$ROOT" && fvm dart format lib/src/roadway_icons.g.dart >/dev/null)
else
  (cd "$ROOT" && dart format lib/src/roadway_icons.g.dart >/dev/null)
fi
echo "Done. Run 'flutter test' in $ROOT to refresh checks."
