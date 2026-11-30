# VectorFlight Docky Widgets

System monitor widgets for [Docky](https://getdocky.com) on macOS, drawn as bars.

| Widget | Identifier | Shows |
|---|---|---|
| **CPU Bar** | `io.github.vectorflight.CPUBar` | Overall CPU load across all cores. Updates every second. |
| **RAM Bar** | `io.github.vectorflight.RAMBar` | Memory used, counted the way Activity Monitor does (app + wired + compressed). Updates every 2 seconds. |

Each widget fits in 1 tile (icon + vertical bar) or 2 tiles (icon + percentage + horizontal bar). The fill goes green → amber → red, and hovering shows the details. Click a widget to open Activity Monitor on its tab (CPU or Memory).

If Activity Monitor is already open, the widget can change its tab only when Docky has Accessibility access (System Settings → Privacy & Security → Accessibility). Without it, Activity Monitor comes to the front on the tab it already shows.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/VectorFlight/docky-system-widgets/main/install.sh | zsh
```

This downloads the latest release and checks it against the release's `SHA256SUMS`. It then installs both widgets into `~/Library/Application Support/Docky/Widgets/` and restarts Docky. Afterwards, add **CPU Bar** and **RAM Bar** from Docky's widget palette. Run the same command again to update.

### Install from a link

Docky 0.9.8+ can install a widget from a `docky://install-widget` link. First turn on **Docky Settings → Widgets → Allow installing widgets from links**. Then open one link for each widget:

```bash
open "docky://install-widget?url=https%3A%2F%2Fgithub.com%2FVectorFlight%2Fdocky-system-widgets%2Freleases%2Flatest%2Fdownload%2FCPUBarWidget.dockywidget.zip"
open "docky://install-widget?url=https%3A%2F%2Fgithub.com%2FVectorFlight%2Fdocky-system-widgets%2Freleases%2Flatest%2Fdownload%2FRAMBarWidget.dockywidget.zip"
```

Docky asks you to confirm each install, then asks to restart. This method does not check the download against `SHA256SUMS`.

### Install by hand

To install by hand instead, download the `.dockywidget.zip` files from [Releases](https://github.com/VectorFlight/docky-system-widgets/releases/latest), unzip them, and use **Docky Settings → Widgets → Install from File**.

Requires macOS 14+ and Docky 0.9.7+.

## Build

```bash
./build.sh      # → build/*.dockywidget (universal, ad-hoc signed)
./package.sh    # → dist/: release zips, SHA256SUMS, 512px store previews, widgets.json entries
```

You only need the Xcode Command Line Tools, not a full Xcode project. `REPO=Owner/name ./package.sh` changes the download URLs written into `dist/widgets.json`.

## Layout

```
Shared/DockyWidgetPlugin.swift   Copy of Docky's @objc plugin protocol
Shared/BarMeterView.swift        Bar + icon drawing, sampling timer, click
Shared/ActivityMonitor.swift     Opens Activity Monitor on a given tab
CPUBarWidget/                    CPU load source + plugin class
RAMBarWidget/                    Memory source + plugin class
Tools/main.swift                 Test host: loads bundles like Docky, renders PNG previews
```

## Releasing

1. Bump `VERSION` in `build.sh` and `version` in both widget classes.
2. Run `./package.sh`.
3. Create a GitHub release tagged `v<version>` and attach the zips and PNGs from `dist/`.
4. To list the widgets in Docky's Widget Store, open a PR adding the `dist/widgets.json` entries to [josejuanqm/docky-widgets](https://github.com/josejuanqm/docky-widgets). Store review expects bundles signed with a Developer ID certificate.
