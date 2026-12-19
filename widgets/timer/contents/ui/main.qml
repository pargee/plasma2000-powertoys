import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: themeTokens.isClassic
        ? PlasmaCore.Types.NoBackground
        : PlasmaCore.Types.DefaultBackground

    preferredRepresentation: (Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                              || Plasmoid.formFactor === PlasmaCore.Types.Vertical)
        ? compactRepresentation
        : fullRepresentation

    ThemeTokens {
        id: themeTokens
        mode: Plasmoid.configuration.themeMode || "plasma2000"
        fontScalePct: Plasmoid.configuration.fontScalePct || 100
    }

    // "pomodoro" | "countdown" | "stopwatch"
    property string mode: "pomodoro"
    // "focus" | "short" | "long"
    property string pomoPhase: "focus"
    property int completedSessions: 0

    property int totalSeconds: (Plasmoid.configuration.focusMinutes || 25) * 60
    property int remainingSeconds: totalSeconds
    property int elapsedSeconds: 0
    property bool running: false
    property bool finished: false
    property var laps: []

    function fmtTime(sec) {
        var s = Math.max(0, Math.floor(sec));
        var h = Math.floor(s / 3600);
        var m = Math.floor((s % 3600) / 60);
        var r = s % 60;
        var mm = (m < 10 ? "0" : "") + m;
        var rr = (r < 10 ? "0" : "") + r;
        return h > 0 ? (h + ":" + mm + ":" + rr) : (mm + ":" + rr);
    }

    readonly property string displayText: mode === "stopwatch" ? fmtTime(elapsedSeconds) : fmtTime(remainingSeconds)
    readonly property real progressPct: {
        if (mode === "stopwatch") return ((elapsedSeconds % 60) / 60.0) * 100.0;
        if (totalSeconds <= 0) return 0;
        return Math.max(0, Math.min(100, ((totalSeconds - remainingSeconds) / totalSeconds) * 100.0));
    }

    function setPomoPhase(phase) {
        running = false;
        finished = false;
        pomoPhase = phase;
        var mins = phase === "short"
            ? (Plasmoid.configuration.shortBreakMinutes || 5)
            : (phase === "long" ? (Plasmoid.configuration.longBreakMinutes || 15) : (Plasmoid.configuration.focusMinutes || 25));
        totalSeconds = mins * 60;
        remainingSeconds = totalSeconds;
    }

    function setCountdownMinutes(mins) {
        running = false;
        finished = false;
        totalSeconds = Math.max(60, mins * 60);
        remainingSeconds = totalSeconds;
    }

    function adjustMinutes(delta) {
        if (mode === "stopwatch") return;
        running = false;
        finished = false;
        totalSeconds = Math.max(60, totalSeconds + delta * 60);
        remainingSeconds = totalSeconds;
    }

    function resetTimer() {
        running = false;
        finished = false;
        if (mode === "stopwatch") {
            elapsedSeconds = 0;
            laps = [];
        } else {
            remainingSeconds = totalSeconds;
        }
    }

    function recordLap() {
        if (mode !== "stopwatch") return;
        var next = laps.slice();
        next.unshift("#" + (next.length + 1) + "  " + fmtTime(elapsedSeconds));
        laps = next.slice(0, 20);
    }

    function triggerAlert(label) {
        var cmds = [];
        if (Plasmoid.configuration.playChime !== false) {
            cmds.push("for f in \"$HOME/.local/share/sounds/Plasma2000/stereo/completion-success.oga\" \"$HOME/.local/share/sounds/Plasma2000/stereo/bell.oga\"; do [ -f \"$f\" ] && (pw-play \"$f\" || paplay \"$f\") && break; done");
        }
        if (Plasmoid.configuration.sendNotification !== false) {
            var msg = label.replace(/'/g, "'\\''");
            cmds.push("notify-send -i clock 'Plasma2000 Timer' '" + msg + "'");
        }
        if (cmds.length > 0) {
            var cmd = "(" + cmds.join("; ") + ") >/dev/null 2>&1 &";
            if (alertSource.connectedSources.indexOf(cmd) === -1) alertSource.connectSource(cmd);
        }
    }

    Timer {
        interval: 1000
        running: root.running
        repeat: true
        onTriggered: {
            if (root.mode === "stopwatch") {
                root.elapsedSeconds += 1;
                return;
            }
            if (root.remainingSeconds > 1) {
                root.remainingSeconds -= 1;
            } else {
                root.remainingSeconds = 0;
                root.running = false;
                root.finished = true;
                if (root.mode === "pomodoro") {
                    if (root.pomoPhase === "focus") {
                        root.completedSessions += 1;
                        root.triggerAlert("Focus session #" + root.completedSessions + " complete! Time for a break.");
                    } else {
                        root.triggerAlert("Break finished — ready to focus!");
                    }
                } else {
                    root.triggerAlert("Countdown timer finished!");
                }
            }
        }
    }

    Plasma5Support.DataSource {
        id: alertSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) { disconnectSource(sourceName); }
    }

    Component.onCompleted: {
        toolTipMainText = "Plasma2000 Timer";
        toolTipSubText = "Pomodoro, Countdown & Stopwatch";
    }

    // Compact Taskbar Sunken LCD Pill
    compactRepresentation: Item {
        Layout.fillHeight: true
        Layout.minimumWidth: lcdPill.implicitWidth + 10
        Layout.preferredWidth: lcdPill.implicitWidth + 10
        Layout.maximumWidth: lcdPill.implicitWidth + 10

        BevelBox {
            visible: tMouse.containsMouse || tMouse.pressed || root.expanded
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            theme: themeTokens
            style: (tMouse.pressed || root.expanded) ? "sunken1" : "raised1"
            fillColor: (tMouse.pressed || root.expanded)
                ? themeTokens.facePressed
                : themeTokens.faceHover
        }

        BevelBox {
            id: lcdPill
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: (tMouse.pressed || root.expanded) ? 1 : 0
            anchors.verticalCenterOffset: (tMouse.pressed || root.expanded) ? 1 : 0
            implicitWidth: tTxt.implicitWidth + 12
            implicitHeight: 18
            theme: themeTokens
            style: "sunken1"
            fillColor: themeTokens.graphBg

            Text {
                id: tTxt
                anchors.centerIn: parent
                text: (root.running ? "▶ " : "") + root.displayText
                font.family: themeTokens.monoFont
                font.pixelSize: 11
                font.bold: true
                color: root.finished
                    ? themeTokens.graphLineCrit
                    : (root.running ? themeTokens.graphLineOk : themeTokens.graphLineIdle)
            }
        }

        MouseArea {
            id: tMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(ev) {
                if (ev.button === Qt.MiddleButton) root.running = !root.running;
                else root.expanded = !root.expanded;
            }
        }
    }

    fullRepresentation: Item {
        implicitWidth: themeTokens.standardWidth
        implicitHeight: tCol.implicitHeight + 12
        Layout.minimumWidth: 340
        Layout.preferredWidth: themeTokens.standardWidth
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight

        BevelBox {
            anchors.fill: parent
            theme: themeTokens
            style: "raised2"
            fillColor: themeTokens.face
        }

        ColumnLayout {
            id: tCol
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            anchors.margins: 5
            spacing: 6

            WinTitleBar {
                theme: themeTokens
                title: "Workstation Timer"
                iconName: "clock"
                actionText: root.mode === "pomodoro" ? ("#" + root.completedSessions + " done") : ""
                actionEnabled: false
            }

            // Mode Tabs (Pomodoro | Countdown | Stopwatch)
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: [
                        { id: "pomodoro", label: "Pomodoro" },
                        { id: "countdown", label: "Countdown" },
                        { id: "stopwatch", label: "Stopwatch" }
                    ]
                    delegate: WinButton {
                        required property var modelData
                        Layout.fillWidth: true
                        theme: themeTokens
                        text: modelData.label
                        active: root.mode === modelData.id
                        onClicked: {
                            root.running = false;
                            root.finished = false;
                            root.mode = modelData.id;
                            if (modelData.id === "pomodoro") root.setPomoPhase(root.pomoPhase);
                            else if (modelData.id === "countdown") root.setCountdownMinutes(10);
                        }
                    }
                }
            }

            // Sunken Pitch-Black Win2000 LCD Display
            BevelBox {
                Layout.fillWidth: true
                Layout.preferredHeight: themeTokens.sz(62)
                theme: themeTokens
                style: "sunken2"
                fillColor: themeTokens.graphBg

                // Faint unlit ghost segments
                Text {
                    visible: themeTokens.isClassic
                    anchors.centerIn: parent
                    text: "88:88"
                    font.family: themeTokens.monoFont
                    font.pixelSize: themeTokens.fs(34)
                    font.bold: true
                    color: "#0A220A"
                }

                Text {
                    anchors.centerIn: parent
                    text: root.displayText
                    font.family: themeTokens.monoFont
                    font.pixelSize: themeTokens.fs(34)
                    font.bold: true
                    color: root.finished
                        ? themeTokens.graphLineCrit
                        : (root.running ? themeTokens.graphLineOk : themeTokens.graphLineIdle)
                }
            }

            // Segmented Win2000 Progress Bar
            SegmentedMeter {
                Layout.fillWidth: true
                theme: themeTokens
                valuePct: root.progressPct
                severity: root.finished ? "crit" : (root.mode === "pomodoro" && root.pomoPhase !== "focus" ? "warn" : "ok")
            }

            // Pomodoro Phase Presets
            RowLayout {
                visible: root.mode === "pomodoro"
                Layout.fillWidth: true
                spacing: 4

                WinButton { Layout.fillWidth: true; theme: themeTokens; text: "Focus " + (Plasmoid.configuration.focusMinutes || 25) + "m"; active: root.pomoPhase === "focus"; onClicked: root.setPomoPhase("focus") }
                WinButton { Layout.fillWidth: true; theme: themeTokens; text: "Short " + (Plasmoid.configuration.shortBreakMinutes || 5) + "m"; active: root.pomoPhase === "short"; onClicked: root.setPomoPhase("short") }
                WinButton { Layout.fillWidth: true; theme: themeTokens; text: "Long " + (Plasmoid.configuration.longBreakMinutes || 15) + "m"; active: root.pomoPhase === "long"; onClicked: root.setPomoPhase("long") }
            }

            // Countdown Quick Presets + +/- 1m
            RowLayout {
                visible: root.mode === "countdown"
                Layout.fillWidth: true
                spacing: 3

                Repeater {
                    model: [5, 10, 15, 30, 60]
                    delegate: WinButton {
                        required property int modelData
                        Layout.fillWidth: true
                        theme: themeTokens
                        text: modelData + "m"
                        implicitWidth: 38
                        onClicked: root.setCountdownMinutes(modelData)
                    }
                }
                WinButton { theme: themeTokens; text: "-1m"; implicitWidth: 42; onClicked: root.adjustMinutes(-1) }
                WinButton { theme: themeTokens; text: "+1m"; implicitWidth: 42; onClicked: root.adjustMinutes(1) }
            }

            // Primary Controls Row (Start/Pause, Reset, Lap)
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                WinButton {
                    Layout.fillWidth: true
                    theme: themeTokens
                    text: root.running ? "Pause" : (root.finished ? "Restart" : "Start")
                    implicitHeight: themeTokens.sz(25)
                    onClicked: {
                        if (root.finished) {
                            root.resetTimer();
                            root.running = true;
                        } else {
                            root.running = !root.running;
                        }
                    }
                }

                WinButton {
                    visible: root.mode === "stopwatch"
                    theme: themeTokens
                    text: "Lap"
                    implicitWidth: themeTokens.sz(64)
                    implicitHeight: themeTokens.sz(26)
                    enabledControl: root.running
                    onClicked: root.recordLap()
                }

                WinButton {
                    theme: themeTokens
                    text: "Reset"
                    implicitWidth: themeTokens.sz(72)
                    implicitHeight: themeTokens.sz(26)
                    onClicked: root.resetTimer()
                }
            }

            // Stopwatch Lap Log
            BevelBox {
                visible: root.mode === "stopwatch" && (root.laps || []).length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: themeTokens.sz(72)
                theme: themeTokens
                style: "sunken1"
                fillColor: themeTokens.viewBg

                ListView {
                    anchors.fill: parent
                    anchors.margins: 3
                    clip: true
                    model: root.laps
                    delegate: Text {
                        required property string modelData
                        text: modelData
                        font.family: themeTokens.monoFont
                        font.pixelSize: themeTokens.fs(10)
                        color: themeTokens.text
                    }
                }
            }
        }
    }
}
