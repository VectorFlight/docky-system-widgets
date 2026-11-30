#!/bin/zsh
# Builds CPUBarWidget.dockywidget and RAMBarWidget.dockywidget into ./build
# as universal (arm64 + x86_64), ad-hoc signed bundles for Docky 0.9.7+.
set -euo pipefail
cd "${0:A:h}"

OUT=build
MIN_MACOS=14.0
VERSION=1.1.0   # keep in sync with `version` in each widget class
rm -rf "$OUT"
mkdir -p "$OUT"

build_widget() {
  local name=$1 principal=$2 bundle_id=$3
  local bundle="$OUT/$name.dockywidget"
  mkdir -p "$bundle/Contents/MacOS"

  cat > "$bundle/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key>         <string>$bundle_id</string>
  <key>CFBundleName</key>               <string>$name</string>
  <key>CFBundleExecutable</key>         <string>$name</string>
  <key>CFBundlePackageType</key>        <string>BNDL</string>
  <key>CFBundleShortVersionString</key> <string>$VERSION</string>
  <key>CFBundleVersion</key>            <string>1</string>
  <key>LSMinimumSystemVersion</key>     <string>$MIN_MACOS</string>
  <key>NSPrincipalClass</key>           <string>$principal</string>
</dict>
</plist>
PLIST

  local slices=()
  for arch in arm64 x86_64; do
    swiftc -swift-version 5 -O -emit-library \
      -module-name "$name" -target "$arch-apple-macos$MIN_MACOS" \
      -o "$OUT/$name-$arch" Shared/*.swift "$name"/*.swift
    slices+=("$OUT/$name-$arch")
  done
  lipo -create "${slices[@]}" -output "$bundle/Contents/MacOS/$name"
  rm -f "${slices[@]}"

  codesign --force --sign - "$bundle"
  echo "built $bundle"
}

build_widget CPUBarWidget VFCPUBarWidget io.github.vectorflight.CPUBar
build_widget RAMBarWidget VFRAMBarWidget io.github.vectorflight.RAMBar
