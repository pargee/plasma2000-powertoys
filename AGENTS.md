# Plasma2000 PowerToys Contributor & Agent Guide

This repository contains lightweight, classic Windows 2000 KDE Plasma 6 plasmoids under `widgets/<name>/` sharing common QML primitives in `shared/` (`ThemeTokens`, `BevelBox`, `SegmentedMeter`, `SparklineGraph`, `WinButton`, `WinTitleBar`).

## Adding or Editing a Widget

- **Layout:** Place new widgets in `widgets/<name>/` with `metadata.json`, `contents/config/`, `contents/ui/main.qml`, and optional `contents/scripts/`. Register new widgets in `ALL_WIDGETS` inside `install.sh` (which copies `shared/` into each packaged widget).
- **Icons:** Use standard XDG icon names in `metadata.json` (`"Icon"`) and `Kirigami.Icon` (`smooth: false`, `animated: false` at `16`, `22`, or `32` px) so widgets inherit classic pixel icons from the active icon theme.
- **Win2000 visual defaults:** Default desktop width `410px` (min `340px`), `13px` bold titlebar (`26px` height), `12px` regular body/values, `11px` regular buttons/headers/status bars (`10px` floor), and `Layout.fillHeight: false` with explicit heights on chrome bars. Support both desktop (`fullRepresentation`) and panel (`compactRepresentation` + popup) form factors.

## Plasma 6 Runtime & `plasmashell` Hygiene

Every widget runs inside the long-lived `plasmashell` process. Follow these rules strictly so the taskbar stays responsive across long uptime and suspend/resume cycles:

- **Stable `Plasma5Support.DataSource` (`executable`) source names:** Never append monotonic counters (`#seq=`, `#s=`, `#p=`, `#home=`, etc.) or unique per-call suffixes to `connectSource(cmd)`. `DataSource` registers every distinct `sourceName` in a `QQmlPropertyMap` whose property table never shrinks—even after `disconnectSource()`. Reconnecting the same command string after `disconnectSource()` re-executes it cleanly.
- Use `NoteStore.qml` to stage Notepad drafts in the private runtime directory. Keep note text out of command names and wait for a matching save acknowledgement before switching sheets.
- **In-flight guard on every `connectSource()`:** Always check `connectedSources.length > 0` or `connectedSources.indexOf(cmd) === -1` before calling `connectSource(cmd)` so slow probes or suspend/resume timer bursts cannot spawn overlapping child processes.
- **Bounded `timeout` on every Python probe/action:** Wrap blocking `python3` commands with `timeout -k 2 <sec>` (e.g., `timeout -k 2 10` for local probes, `timeout -k 2 20` for network probes) so a stalled child process can never permanently hold the in-flight guard.
- **Gate non-polling timers:** Countdown, animation, or visual feedback `Timer`s must only run while actively needed (`running: root.running`, etc.).

## Verification Before Committing

Run the same checks as GitHub Actions. CI installs Qt 6 through
`PySide6-Essentials` and requires `qmllint`. Locally, use the Qt 6 tools
from your distribution or set `QMLLINT` to the path of your Qt 6 executable.

```bash
python3 -m unittest discover -s tests -v
python3 scripts/verify.py
```
