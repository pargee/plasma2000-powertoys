#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ALL_WIDGETS=(sysmon notes ports weather timer clipbook)
ICON_DIR="${HOME}/.local/share/icons/hicolor/scalable/apps"

usage() {
    cat <<EOF
Usage: ./install.sh [OPTIONS]

Install or uninstall Plasma2000 PowerToys KDE Plasma 6 widgets.

Options:
  --only <list>     Comma-separated subset of widgets to install/uninstall
                    Available: ${ALL_WIDGETS[*]}
  --list            List available widgets and installed status
  --restart-shell   Restart plasma-plasmashell.service after install
  --uninstall       Remove selected (or all) PowerToys widgets
  -h, --help        Show this help

Examples:
  ./install.sh                          # Install all 6 PowerToys
  ./install.sh --only sysmon,notes      # Install only System Monitor & Notepad
  ./install.sh --uninstall --only timer # Remove only Timer
EOF
}

SELECTED=()
RESTART=0
UNINSTALL=0
LIST_ONLY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --only)
            shift
            IFS=',' read -r -a SELECTED <<< "${1:-}"
            ;;
        --only=*)
            IFS=',' read -r -a SELECTED <<< "${1#--only=}"
            ;;
        --list) LIST_ONLY=1 ;;
        --restart-shell) RESTART=1 ;;
        --uninstall) UNINSTALL=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
    esac
    shift
done

if [[ ${#SELECTED[@]} -eq 0 ]]; then
    SELECTED=("${ALL_WIDGETS[@]}")
fi

if [[ "$LIST_ONLY" -eq 1 ]]; then
    echo "Available Plasma2000 PowerToys:"
    for w in "${ALL_WIDGETS[@]}"; do
        pid="org.plasma2000.${w}"
        if kpackagetool6 --type Plasma/Applet --show "$pid" >/dev/null 2>&1; then
            state="[installed]"
        else
            state="[not installed]"
        fi
        printf "  %-10s %-24s %s\n" "$w" "$pid" "$state"
    done
    exit 0
fi

# Validate selection
for w in "${SELECTED[@]}"; do
    if [[ ! -d "${SCRIPT_DIR}/widgets/${w}" ]]; then
        echo "Unknown widget: '${w}'. Available: ${ALL_WIDGETS[*]}" >&2
        exit 1
    fi
done

if [[ "$UNINSTALL" -eq 1 ]]; then
    for w in "${SELECTED[@]}"; do
        pid="org.plasma2000.${w}"
        if kpackagetool6 --type Plasma/Applet --show "$pid" >/dev/null 2>&1; then
            kpackagetool6 --type Plasma/Applet --remove "$pid"
        else
            rm -rf "${HOME}/.local/share/plasma/plasmoids/${pid}"
        fi
        rm -f "${ICON_DIR}/plasma2000-${w}.svg"
        echo "Removed ${pid}"
    done
    exit 0
fi

STAGE_ROOT="$(mktemp -d)"
trap 'rm -rf "$STAGE_ROOT"' EXIT

for w in "${SELECTED[@]}"; do
    pid="org.plasma2000.${w}"
    src="${SCRIPT_DIR}/widgets/${w}"
    stage="${STAGE_ROOT}/${w}"

    cp -r "$src" "$stage"
    # Bundle canonical shared Plasma2000 QML primitives into each self-contained plasmoid
    cp "${SCRIPT_DIR}"/shared/*.qml "${stage}/contents/ui/"

    if [[ -d "${stage}/contents/scripts" ]]; then
        chmod +x "${stage}"/contents/scripts/*.py 2>/dev/null || true
    fi

    # Clean up any legacy custom SVG so widgets inherit native icon-theme recreations
    rm -f "${ICON_DIR}/plasma2000-${w}.svg"

    if kpackagetool6 --type Plasma/Applet --show "$pid" >/dev/null 2>&1; then
        echo "Upgrading ${pid}..."
        kpackagetool6 --type Plasma/Applet --upgrade "$stage"
    else
        echo "Installing ${pid}..."
        kpackagetool6 --type Plasma/Applet --install "$stage"
    fi
done

if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true
fi
if command -v kbuildsycoca6 >/dev/null 2>&1; then
    kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
fi

echo "Done! Installed: ${SELECTED[*]}"

if [[ "$RESTART" -eq 1 ]]; then
    echo "Restarting plasmashell..."
    systemctl --user restart plasma-plasmashell.service
fi
