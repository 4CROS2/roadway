#!/usr/bin/env bash
# Regenerates fonts/RoadwayIcons.ttf and lib/src/roadway_icons.g.dart.
#
#   tool/build_font.sh            # build from the SVGs in tool/svg/
#   tool/build_font.sh --fetch    # also (re)copy SVGs listed in icons.txt
#                                 # from @phosphor-icons/core (npm)
#
# Needs python3 (fontTools is installed into a throwaway venv) and, with
# --fetch, npm. Override the venv location with ROADWAY_ICONS_VENV.
set -euo pipefail

PHOSPHOR_VERSION="2.1.1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SVG_DIR="$ROOT/tool/svg"
VENV="${ROADWAY_ICONS_VENV:-${TMPDIR:-/tmp}/roadway_icons_venv}"

need_fetch=false
[[ "${1:-}" == "--fetch" ]] && need_fetch=true
while read -r dart src; do
  [[ -z "${dart:-}" || "$dart" == \#* ]] && continue
  [[ -f "$SVG_DIR/$src-duotone.svg" ]] || need_fetch=true
done < "$ROOT/tool/icons.txt"

if $need_fetch; then
  work="$(mktemp -d)"
  trap 'rm -rf "$work"' EXIT
  for attempt in 1 2 3; do
    (cd "$work" && npm pack "@phosphor-icons/core@$PHOSPHOR_VERSION" --silent >/dev/null) && break
    echo "npm pack failed (attempt $attempt), retrying..." >&2
    sleep 3
  done
  tar xzf "$work"/phosphor-icons-core-*.tgz -C "$work"
  mkdir -p "$SVG_DIR"
  while read -r dart src; do
    [[ -z "${dart:-}" || "$dart" == \#* ]] && continue
    cp "$work/package/assets/duotone/$src-duotone.svg" "$SVG_DIR/"
  done < "$ROOT/tool/icons.txt"
fi

if [[ ! -x "$VENV/bin/python" ]]; then
  python3 -m venv "$VENV"
fi
"$VENV/bin/python" -c 'import fontTools' 2>/dev/null \
  || "$VENV/bin/pip" install --quiet --disable-pip-version-check 'fonttools>=4.50'

"$VENV/bin/python" -I "$ROOT/tool/build_font.py" "$ROOT"

if command -v fvm >/dev/null; then
  (cd "$ROOT" && fvm dart format lib/src/roadway_icons.g.dart >/dev/null)
else
  (cd "$ROOT" && dart format lib/src/roadway_icons.g.dart >/dev/null)
fi
echo "Done. Run 'flutter test' in $ROOT to refresh checks."
