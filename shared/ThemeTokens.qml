import QtQuick
import org.kde.kirigami as Kirigami

QtObject {
    id: theme

    // "plasma2000" (default) or "system"
    property string mode: "plasma2000"
    property int fontScalePct: 100
    readonly property bool isClassic: mode !== "system"
    readonly property real scale: Math.max(0.85, Math.min(1.5, fontScalePct / 100.0))

    // Standard Plasma2000 stackable desktop column width (matches AI Quota Monitor & Winamp)
    readonly property int standardWidth: 410

    // Predictable 1:1 Win2000 type scale (matching ai-quota-monitor: 13px title, 12px primary, 11px secondary)
    function fs(px) {
        return Math.max(10, Math.round(px * scale));
    }
    function sz(px) {
        return Math.max(1, Math.round(px * scale));
    }

    // Exact Plasma2000 / Windows 2000 Professional tokens
    readonly property color face: isClassic ? "#D4D0C8" : Kirigami.Theme.backgroundColor
    readonly property color faceAlt: isClassic ? "#DCD8D0" : Kirigami.Theme.alternateBackgroundColor
    readonly property color faceHover: isClassic ? "#E2DFD8" : Kirigami.Theme.hoverColor
    readonly property color facePressed: isClassic ? "#C2BEB6" : Qt.darker(Kirigami.Theme.backgroundColor, 1.12)

    readonly property color bevelHighlight: isClassic ? "#FFFFFF" : Qt.lighter(Kirigami.Theme.backgroundColor, 1.25)
    readonly property color bevelLight: isClassic ? "#ECE9E2" : Qt.lighter(Kirigami.Theme.backgroundColor, 1.12)
    readonly property color bevelShadow: isClassic ? "#808080" : Qt.darker(Kirigami.Theme.backgroundColor, 1.35)
    readonly property color bevelDark: isClassic ? "#404040" : Qt.darker(Kirigami.Theme.backgroundColor, 1.7)

    readonly property color viewBg: isClassic ? "#FFFFFF" : Kirigami.Theme.alternateBackgroundColor
    readonly property color viewAlt: isClassic ? "#F4F3EF" : Kirigami.Theme.backgroundColor
    readonly property color stickyBg: isClassic ? "#FFFFE1" : Kirigami.Theme.alternateBackgroundColor

    readonly property color text: isClassic ? "#000000" : Kirigami.Theme.textColor
    readonly property color textMuted: isClassic ? "#595750" : Kirigami.Theme.disabledTextColor
    readonly property color textDisabled: isClassic ? "#808080" : Kirigami.Theme.disabledTextColor

    readonly property color titleStart: isClassic ? "#0A246A" : Kirigami.Theme.highlightColor
    readonly property color titleEnd: isClassic ? "#A6CAF0" : Qt.lighter(Kirigami.Theme.highlightColor, 1.25)
    readonly property color titleText: isClassic ? "#FFFFFF" : Kirigami.Theme.highlightedTextColor

    readonly property color accent: isClassic ? "#0A246A" : Kirigami.Theme.highlightColor
    readonly property color accentSoft: isClassic ? "#3A6EA5" : Kirigami.Theme.hoverColor

    readonly property color okColor: isClassic ? "#007A00" : Kirigami.Theme.positiveTextColor
    readonly property color warnColor: isClassic ? "#995C00" : Kirigami.Theme.neutralTextColor
    readonly property color critColor: isClassic ? "#B80000" : Kirigami.Theme.negativeTextColor

    // Authentic Win2000 Task Manager oscilloscope / LCD colors (green-on-black standard)
    readonly property color graphBg: isClassic ? "#000000" : Qt.darker(Kirigami.Theme.backgroundColor, 1.18)
    readonly property color graphGrid: isClassic ? "#004800" : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.12)
    readonly property color graphLineOk: isClassic ? "#00E600" : Kirigami.Theme.positiveTextColor
    readonly property color graphLineIdle: isClassic ? "#72B872" : Kirigami.Theme.disabledTextColor
    readonly property color graphLineWarn: isClassic ? "#FFAA00" : Kirigami.Theme.neutralTextColor
    readonly property color graphLineCrit: isClassic ? "#FF3333" : Kirigami.Theme.negativeTextColor

    readonly property string uiFont: isClassic ? "Liberation Sans" : Kirigami.Theme.defaultFont.family
    readonly property string monoFont: isClassic ? "Liberation Mono" : "monospace"
    readonly property int radius: isClassic ? 0 : 4

    function severityColor(sev) {
        if (sev === "crit") return critColor;
        if (sev === "warn") return warnColor;
        return okColor;
    }

    function meterFillColor(sev) {
        if (sev === "crit") return critColor;
        if (sev === "warn") return warnColor;
        return accent;
    }
}
