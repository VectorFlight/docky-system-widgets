#!/bin/zsh
# Installs (or updates) VectorFlight's CPU Bar and RAM Bar widgets for Docky.
#
#   curl -fsSL https://raw.githubusercontent.com/VectorFlight/docky-system-widgets/main/install.sh | zsh
#
# Downloads the latest release, verifies each zip against the release's
# SHA256SUMS, installs the bundles into Docky's Widgets folder, and restarts
# Docky so it picks them up.
set -euo pipefail

REPO="VectorFlight/docky-system-widgets"
WIDGETS=(CPUBarWidget RAMBarWidget)
DEST="${DOCKY_WIDGETS_DIR:-$HOME/Library/Application Support/Docky/Widgets}"
BASE="https://github.com/$REPO/releases/latest/download"

say()  { print -r -- "==> $*"; }
fail() { print -r -- "error: $*" >&2; exit 1; }

[[ "$(uname)" == Darwin ]] || fail "Docky widgets only run on macOS."
[[ -d /Applications/Docky.app || -d "$HOME/Applications/Docky.app" ]] \
  || say "Docky.app not found in /Applications; installing the widgets anyway."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

say "Downloading the latest release from github.com/$REPO"
curl -fsSL "$BASE/SHA256SUMS" -o "$tmp/SHA256SUMS" || fail "couldn't download SHA256SUMS"
for w in $WIDGETS; do
  curl -fsSL "$BASE/$w.dockywidget.zip" -o "$tmp/$w.dockywidget.zip" || fail "couldn't download $w"
done

say "Verifying checksums"
(cd "$tmp" && shasum -a 256 -c SHA256SUMS >/dev/null) || fail "checksum mismatch; nothing was installed"

mkdir -p "$DEST"
for w in $WIDGETS; do
  ditto -x -k "$tmp/$w.dockywidget.zip" "$tmp/$w"
  [[ -d "$tmp/$w/$w.dockywidget" ]] || fail "$w.dockywidget missing from its zip"
  rm -rf "$DEST/$w.dockywidget"
  ditto "$tmp/$w/$w.dockywidget" "$DEST/$w.dockywidget"
  xattr -cr "$DEST/$w.dockywidget"   # drop quarantine so Docky can load it
  say "Installed $w.dockywidget"
done

# Docky only discovers widgets at launch.
if [[ -z "${DOCKY_NO_RESTART:-}" ]]; then
  if pgrep -x Docky >/dev/null; then
    say "Restarting Docky"
    osascript -e 'quit app "Docky"' >/dev/null 2>&1 || true
    for _ in {1..20}; do pgrep -x Docky >/dev/null || break; sleep 0.25; done
  fi
  open -a Docky 2>/dev/null || say "Start Docky to load the widgets."
fi

say "Done. Add \"CPU Bar\" and \"RAM Bar\" from Docky's widget palette."
