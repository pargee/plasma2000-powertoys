# Plasma2000 PowerToys

A collection of classic **Windows 2000 / [Plasma2000](https://github.com/pargee/plasma2000)** native desk-accessory widgets for **KDE Plasma 6**, built from a shared set of lightweight QML primitives (`shared/`) with selective installation so you only install what you want.

![Plasma2000 PowerToys Desktop Widgets](screenshots/powertoys.png)

![Plasma2000 PowerToys in Windows 2000 Taskbar Tray](screenshots/tray.png)

## Included PowerToys

| Widget | Plugin ID | Description |
|---|---|---|
| **`sysmon`** ([shot](screenshots/sysmon.png)) | `org.plasma2000.sysmon` | Windows 2000 Task Manager (**Performance** + **Processes** tabs) — dual CPU & GPU (NVIDIA/AMD) oscilloscope graphs, RAM & VRAM segmented meters, live top-process CPU/RAM table with safe `End` task, load average, and blinking twin-monitor LAN throughput |
| **`notes`** ([shot](screenshots/notes.png)) | `org.plasma2000.notes` | Win2000 Notepad / Post-It Sticky Yellow (`#FFFFE1`) scratchpad with 3 tabs (`Scratch`, `Todo`, `Snippets`) autosaved to plain `.md` files (`~/.local/share/plasma2000-notes/`), rendering Markdown (headings, bullets, inline code, and clickable `☐`/`☑` checkboxes) automatically when unfocused |
| **`ports`** ([shot](screenshots/ports.png)) | `org.plasma2000.ports` | Win2000 Services / Netstat list of active local dev TCP ports (`:3000`, `:5173`, `:8080`, etc.) with live filter, 1-click **Open**, and safe user-PID **Stop** |
| **`weather`** ([shot](screenshots/weather.png)) | `org.plasma2000.weather` | Retro Weather Station & taskbar tray thermometer powered by **Open-Meteo** (zero API key) with 24h temperature sparkline, toggleable **5-day / 10-day** forecast with live status-bar hover details (condition, precip, wind), and inline **quick-peek city search** without changing your default location |
| **`timer`** ([shot](screenshots/timer.png)) | `org.plasma2000.timer` | Sunken phosphor LCD **Pomodoro**, **Countdown**, and **Stopwatch** (with laps) that plays your Plasma2000 workstation chime and fires KDE notifications |
| **`clipbook`** ([shot](screenshots/clipbook.png)) | `org.plasma2000.clipbook` | Windows 2000 **ClipBook Viewer** powered natively by KDE Klipper — instant search, **All / Pinned (`★`)** tabs, image thumbnails, sensitive-data warning banner, and 1-click copy from your taskbar (`Meta+V`) |

### Shared Standards Across Every PowerToy
- **Native Icon-Theme Recreations:** Uses standard XDG icon names (`Kirigami.Icon` at crisp `16×16`/`22×22`/`32×32`, `smooth: false`) so widgets automatically inherit classic pixel icons from your active icon theme (`Plasma2000` → `ClassicOS2000` / `Redmond97` / `SE98`).
- **Stackable `410px` Desktop Column Width** (lines up edge-to-edge with [plasma2000-ai-quota](https://github.com/pargee/plasma2000-ai-quota) and [plasma2000-winamp](https://github.com/pargee/plasma2000-winamp)).
- **Themeable:** Exact `plasma2000-light.json` Win2000 chrome by default, plus a **Follow System Plasma Theme** mode in every widget's settings.
- **HiDPI / 4K Ready:** Configurable **Text scale (`85%`–`150%`)** in every widget.
- **Desktop + Panel Form Factors:** Automatically adapts between full desktop utility and compact taskbar indicator + popup.

## Prerequisites

- KDE Plasma 6 (`kpackagetool6`, `plasma5support`)
- Python 3 (standard library only — zero pip packages required)
- Optional: `nvidia-smi` (NVIDIA GPU telemetry), `ss` (dev ports), `pw-play`/`paplay` + `notify-send` (timer alerts)

## Install & Usage

```bash
git clone https://github.com/pargee/plasma2000-powertoys.git
cd plasma2000-powertoys

# Install all 6 PowerToys
./install.sh

# Or install only the ones you want
./install.sh --only sysmon,notes,timer,clipbook

# Check installation status
./install.sh --list

# Uninstall all or a subset
./install.sh --uninstall --only weather
```

### Add to Your Desktop or Taskbar (Plasma 6)

1. Right-click an empty spot on your desktop (or taskbar) → **Enter Edit Mode**
2. Click **Add or Manage Widgets…**
3. Search **Plasma2000** and drag any installed PowerToy onto your desktop or panel
4. Right-click a widget → **Configure…** to customize theme mode, text scale, keyboard shortcuts (e.g. `Meta+V` for **ClipBook Viewer**), and widget-specific options

> **Tip — Taskbar vs. Desktop:** Every PowerToy works in both modalities, so you don't need to crowd your desktop. Put **ClipBook** (live count + `Meta+V`), **Sysmon** (dual green CPU/GPU tray bars + blinking LAN glyph), **Weather** (`49°F` + pixel icon), **Timer** (live phosphor countdown), and **Ports** (icon + listening count) right on your taskbar for always-visible 1-click popups, and reserve your desktop for just 1–2 glanceable widgets like **Notepad** or **AI Quota Monitor**.

## Architecture

```text
plasma2000-powertoys/
├── install.sh           # Selective staging & kpackagetool6 installer (--only / --uninstall)
├── shared/              # Canonical shared QML primitives bundled into each widget on install
│   ├── ThemeTokens.qml
│   ├── BevelBox.qml
│   ├── SegmentedMeter.qml
│   ├── SparklineGraph.qml
│   ├── WinButton.qml
│   └── WinTitleBar.qml
└── widgets/
    ├── sysmon/
    ├── notes/
    ├── ports/
    ├── weather/
    ├── timer/
    └── clipbook/
```

## Support

Like this project? [Toss me a tip over at Ko-fi](https://ko-fi.com/pargee) — any support is appreciated! ☕

## License

Licensed under **GPL-3.0-or-later** — see [LICENSE](LICENSE) for details.
