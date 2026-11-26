#!/bin/zsh
# Packages the widgets for a GitHub Release + Docky Widget Store submission.
#
# Produces in ./dist:
#   <Name>.dockywidget.zip             release assets
#   <identifier>.png                    512x512 store previews
#   SHA256SUMS
#   widgets.json                        entries to add to josejuanqm/docky-widgets
set -euo pipefail
cd "${0:A:h}"

REPO=${REPO:-VectorFlight/docky-system-widgets}   # GitHub repo that hosts the release assets
AUTHOR=VectorFlight
VERSION=$(sed -n 's/^VERSION=\([^ ]*\).*/\1/p' build.sh)
TAG="v$VERSION"
DIST=dist

./build.sh
rm -rf "$DIST"
mkdir -p "$DIST"

# Store previews (also verifies each bundle loads and conforms, like Docky does).
PREVIEW=$(mktemp -d)/preview
swiftc -swift-version 5 Shared/DockyWidgetPlugin.swift Tools/main.swift -o "$PREVIEW"
"$PREVIEW" --store "$DIST" build/*.dockywidget

entries=()
for bundle in build/*.dockywidget; do
  name=${${bundle:t}%.dockywidget}
  # Unversioned name, so releases/latest/download/<zip> always resolves
  # (install.sh relies on it); the tag in downloadURL pins the store entry.
  zip="$name.dockywidget.zip"
  ditto -c -k --keepParent "$bundle" "$DIST/$zip"
  sha=$(shasum -a 256 "$DIST/$zip" | cut -d' ' -f1)
  echo "$sha  $zip" >> "$DIST/SHA256SUMS"

  case $name in
    CPUBarWidget) id=io.github.vectorflight.CPUBar; title="CPU Bar"; symbol=cpu
                  desc="Overall CPU load as a single bar, green to red." ;;
    RAMBarWidget) id=io.github.vectorflight.RAMBar; title="RAM Bar"; symbol=memorychip
                  desc="Memory used (as Activity Monitor counts it) as a single bar." ;;
  esac
  entries+=("$(cat <<JSON
  {
    "identifier": "$id",
    "title": "$title",
    "author": "$AUTHOR",
    "version": "$VERSION",
    "downloadURL": "https://github.com/$REPO/releases/download/$TAG/$zip",
    "sha256": "$sha",
    "previewURL": "https://github.com/$REPO/releases/download/$TAG/$id.png",
    "description": "$desc",
    "systemImageName": "$symbol"
  }
JSON
)")
done

{ echo "["; print -r -- "${(pj:,\n:)entries}"; echo "]"; } > "$DIST/widgets.json"
python3 -m json.tool "$DIST/widgets.json" >/dev/null   # fail if the manifest isn't valid JSON

echo
echo "Packaged $TAG into $DIST/:"
ls -1 "$DIST"
