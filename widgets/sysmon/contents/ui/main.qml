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

    property real cpuPct: 0
    property var cpuTempC: null
    property string loadAvg: "0.00"
    property real memPct: 0
    property real memUsedGb: 0
    property real memTotalGb: 0
    property bool gpuAvail: false
    property string gpuName: ""
    property real gpuPct: 0
    property real vramPct: 0
    property real vramUsedGb: 0
    property real vramTotalGb: 0
    property var gpuTempC: null
    property var gpuPowerW: null
    property string netRxText: "0 B/s"
    property string netTxText: "0 B/s"
    property bool netRxActive: false
    property bool netTxActive: false

    property var cpuHistory: []
    property var gpuHistory: []
    property int procCount: 0
    property var processes: []
    property string activeTab: "perf"   // "perf" | "procs"
    property string procSortBy: "cpu"   // "cpu" | "mem"

    readonly property var sortedProcesses: {
        var list = (processes || []).slice(0);
        if (procSortBy === "mem") {
            list.sort(function(a, b) { return (b.memMb - a.memMb) || (b.cpuPct - a.cpuPct); });
        } else {
            list.sort(function(a, b) { return (b.cpuPct - a.cpuPct) || (b.memMb - a.memMb); });
        }
        return list.slice(0, 18);
    }

    function endProcess(pid) {
        if (!pid || pid <= 1) return;
        var cmd = "timeout -k 2 5 python3 '" + scriptPath.replace(/'/g, "'\\''") + "' kill " + pid;
        if (actionSource.connectedSources.indexOf(cmd) === -1) actionSource.connectSource(cmd);
        recheckTimer.restart();
    }

    readonly property string scriptPath: {
        var u = Qt.resolvedUrl("../scripts/sysmon_probe.py").toString();
        return u.indexOf("file://") === 0 ? u.slice(7) : u;
    }

    function pushPoint(arr, val) {
        var next = arr.slice(-39);
        next.push(val);
        return next;
    }

    readonly property string pollCommand: "timeout -k 2 10 python3 '" + scriptPath.replace(/'/g, "'\\''") + "'"

    function poll() {
        // Plasma keeps a QML property for every distinct executable source, even after disconnect.
        if (execSource.connectedSources.length > 0) return;
        execSource.connectSource(pollCommand);
    }

    Plasma5Support.DataSource {
        id: execSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName);
            var out = (data["stdout"] || "").trim();
            if (!out) return;
            try {
                var d = JSON.parse(out);
                root.cpuPct = d.cpuPct || 0;
                root.cpuTempC = d.cpuTempC;
                root.loadAvg = d.loadAvg || "0.00";
                root.cpuHistory = root.pushPoint(root.cpuHistory, root.cpuPct);
                if (d.mem) {
                    root.memPct = d.mem.pct || 0;
                    root.memUsedGb = d.mem.usedGb || 0;
                    root.memTotalGb = d.mem.totalGb || 0;
                }
                if (d.gpu) {
                    root.gpuAvail = d.gpu.available === true;
                    root.gpuName = d.gpu.name || "";
                    root.gpuPct = d.gpu.pct || 0;
                    root.vramPct = d.gpu.vramPct || 0;
                    root.vramUsedGb = d.gpu.vramUsedGb || 0;
                    root.vramTotalGb = d.gpu.vramTotalGb || 0;
                    root.gpuTempC = d.gpu.tempC;
                    root.gpuPowerW = d.gpu.powerW;
                    root.gpuHistory = root.pushPoint(root.gpuHistory, root.gpuPct);
                }
                if (d.net) {
                    root.netRxText = d.net.rxText || "0 B/s";
                    root.netTxText = d.net.txText || "0 B/s";
                    root.netRxActive = d.net.rxActive === true;
                    root.netTxActive = d.net.txActive === true;
                }
                if (typeof d.procCount === "number") {
                    root.procCount = d.procCount;
                }
                if (Array.isArray(d.procs)) {
                    root.processes = d.procs;
                }
                root.toolTipMainText = "System Monitor — CPU " + Math.round(root.cpuPct) + "%";
                root.toolTipSubText = "RAM " + root.memUsedGb.toFixed(1) + "/" + root.memTotalGb.toFixed(1) + " GB"
                    + (root.gpuAvail ? (" · GPU " + Math.round(root.gpuPct) + "%") : "")
                    + " · Net ↓" + root.netRxText + " ↑" + root.netTxText;
            } catch (e) {}
        }
    }

    Plasma5Support.DataSource {
        id: actionSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) { disconnectSource(sourceName); }
    }

    Timer {
        id: recheckTimer
        interval: 600
        repeat: false
        onTriggered: root.poll()
    }

    Timer {
        interval: Math.max(1000, Plasmoid.configuration.pollIntervalMs || 2000)
        running: true
        repeat: true
        onTriggered: root.poll()
    }

    Component.onCompleted: poll()

    // Taskbar compact view: Classic Win2000 Task Manager green CPU/GPU tray meters + blinking twin-monitor LAN icon
    compactRepresentation: Item {
        Layout.fillHeight: true
        Layout.minimumWidth: cRow.implicitWidth + 12
        Layout.preferredWidth: cRow.implicitWidth + 12
        Layout.maximumWidth: cRow.implicitWidth + 12

        BevelBox {
            visible: sMouse.containsMouse || sMouse.pressed || root.expanded
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            theme: themeTokens
            style: (sMouse.pressed || root.expanded) ? "sunken1" : "raised1"
            fillColor: (sMouse.pressed || root.expanded)
                ? themeTokens.facePressed
                : themeTokens.faceHover
        }

        RowLayout {
            id: cRow
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: (sMouse.pressed || root.expanded) ? 1 : 0
            anchors.verticalCenterOffset: (sMouse.pressed || root.expanded) ? 1 : 0
            spacing: 4

            BevelBox {
                id: trayMeterBox
                theme: themeTokens
                style: "sunken1"
                fillColor: themeTokens.graphBg
                readonly property bool showGpuBar: Plasmoid.configuration.showGpu !== false && root.gpuAvail
                Layout.preferredWidth: showGpuBar ? 22 : 16
                Layout.preferredHeight: 18

                Row {
                    anchors.fill: parent
                    anchors.margins: 2
                    spacing: 2

                    Item {
                        width: trayMeterBox.showGpuBar ? 8 : parent.width
                        height: parent.height
                        Rectangle { anchors.fill: parent; color: themeTokens.graphGrid }
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            height: Math.max(1, Math.round(parent.height * Math.min(100, root.cpuPct) / 100.0))
                            color: root.cpuPct >= 85 ? themeTokens.graphLineCrit : themeTokens.graphLineOk
                        }
                    }

                    Item {
                        visible: trayMeterBox.showGpuBar
                        width: 8
                        height: parent.height
                        Rectangle { anchors.fill: parent; color: themeTokens.graphGrid }
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            height: Math.max(1, Math.round(parent.height * Math.min(100, root.gpuPct) / 100.0))
                            color: root.gpuPct >= 90 ? themeTokens.graphLineCrit : themeTokens.graphLineOk
                        }
                    }
                }
            }

            // Classic blinking twin-monitor Win2000 LAN tray glyph
            Item {
                visible: Plasmoid.configuration.showNetwork !== false
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                Rectangle { x: 1; y: 1; width: 9; height: 7; color: "#404040"; border.width: 1; border.color: "#FFFFFF"
                    Rectangle { anchors.fill: parent; anchors.margins: 2; color: root.netTxActive ? "#00E600" : "#1A3348" }
                }
                Rectangle { x: 6; y: 7; width: 9; height: 7; color: "#404040"; border.width: 1; border.color: "#FFFFFF"
                    Rectangle { anchors.fill: parent; anchors.margins: 2; color: root.netRxActive ? "#00E600" : "#1A3348" }
                }
            }
        }

        MouseArea {
            id: sMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        id: full
        implicitWidth: themeTokens.standardWidth
        implicitHeight: themeTokens.sz(354)
        Layout.minimumWidth: 340
        Layout.preferredWidth: themeTokens.standardWidth
        Layout.minimumHeight: themeTokens.sz(300)
        Layout.preferredHeight: themeTokens.sz(354)

        BevelBox {
            anchors.fill: parent
            theme: themeTokens
            style: "raised2"
            fillColor: themeTokens.face
        }

        ColumnLayout {
            id: mainCol
            anchors.fill: parent
            anchors.margins: 5
            spacing: 5

            WinTitleBar {
                theme: themeTokens
                title: "Windows 2000 System Monitor"
                iconName: "utilities-system-monitor"
            }

            // Classic Win2000 Task Manager tab row (Performance | Processes)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: themeTokens.sz(22)
                Layout.preferredHeight: themeTokens.sz(22)
                Layout.maximumHeight: themeTokens.sz(22)
                spacing: 3

                WinButton {
                    theme: themeTokens
                    text: "Performance"
                    active: root.activeTab === "perf"
                    implicitWidth: themeTokens.sz(88)
                    implicitHeight: themeTokens.sz(21)
                    fontSize: themeTokens.fs(11)
                    onClicked: root.activeTab = "perf"
                }

                WinButton {
                    theme: themeTokens
                    text: root.procCount > 0 ? ("Processes (" + root.procCount + ")") : "Processes"
                    active: root.activeTab === "procs"
                    implicitWidth: Math.max(themeTokens.sz(90), themeTokens.sz(106))
                    implicitHeight: themeTokens.sz(21)
                    fontSize: themeTokens.fs(11)
                    onClicked: root.activeTab = "procs"
                }

                Item { Layout.fillWidth: true }

                RowLayout {
                    visible: root.activeTab === "procs"
                    spacing: 3
                    Text {
                        text: "Sort:"
                        font.family: themeTokens.uiFont
                        font.pixelSize: themeTokens.fs(11)
                        color: themeTokens.textMuted
                    }
                    WinButton {
                        theme: themeTokens
                        text: "CPU"
                        active: root.procSortBy === "cpu"
                        implicitWidth: themeTokens.sz(40)
                        implicitHeight: themeTokens.sz(20)
                        fontSize: themeTokens.fs(10)
                        onClicked: root.procSortBy = "cpu"
                    }
                    WinButton {
                        theme: themeTokens
                        text: "Mem"
                        active: root.procSortBy === "mem"
                        implicitWidth: themeTokens.sz(40)
                        implicitHeight: themeTokens.sz(20)
                        fontSize: themeTokens.fs(10)
                        onClicked: root.procSortBy = "mem"
                    }
                }
            }

            // TAB 1: Performance (Oscilloscope Graphs + RAM/VRAM Meters)
            ColumnLayout {
                visible: root.activeTab === "perf"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                // CPU + GPU Dual Win2000 Task Manager Oscilloscope Graphs
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // CPU Card
                    BevelBox {
                        Layout.fillWidth: true
                        implicitHeight: cpuCol.implicitHeight + 12
                        theme: themeTokens
                        style: "etched"

                        ColumnLayout {
                            id: cpuCol
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "CPU"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(12); color: themeTokens.text }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: Math.round(root.cpuPct) + "%" + (root.cpuTempC !== null ? (" · " + root.cpuTempC + "°C") : "")
                                    font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(12)
                                    color: root.cpuPct >= 88 ? themeTokens.critColor : themeTokens.text
                                }
                            }

                            SparklineGraph {
                                Layout.fillWidth: true
                                Layout.preferredHeight: themeTokens.sz(48)
                                theme: themeTokens
                                points: root.cpuHistory
                                lineColor: root.cpuPct >= 88 ? themeTokens.graphLineCrit : themeTokens.graphLineOk
                            }
                        }
                    }

                    // GPU Card
                    BevelBox {
                        visible: Plasmoid.configuration.showGpu !== false && root.gpuAvail
                        Layout.fillWidth: true
                        implicitHeight: gpuCol.implicitHeight + 12
                        theme: themeTokens
                        style: "etched"

                        ColumnLayout {
                            id: gpuCol
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "GPU"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(12); color: themeTokens.text }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: Math.round(root.gpuPct) + "%" + (root.gpuTempC !== null ? (" · " + root.gpuTempC + "°C") : "")
                                    font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(12)
                                    color: root.gpuPct >= 90 ? themeTokens.critColor : themeTokens.text
                                }
                            }

                            SparklineGraph {
                                Layout.fillWidth: true
                                Layout.preferredHeight: themeTokens.sz(48)
                                theme: themeTokens
                                points: root.gpuHistory
                                lineColor: root.gpuPct >= 90 ? themeTokens.graphLineCrit : themeTokens.graphLineOk
                            }
                        }
                    }
                }

                // Memory & VRAM Segmented Meters
                BevelBox {
                    Layout.fillWidth: true
                    implicitHeight: memCol.implicitHeight + 12
                    theme: themeTokens
                    style: "etched"

                    ColumnLayout {
                        id: memCol
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Physical Memory (RAM)"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(12); color: themeTokens.text }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.memUsedGb.toFixed(1) + " / " + root.memTotalGb.toFixed(1) + " GB (" + Math.round(root.memPct) + "%)"
                                font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                            }
                        }
                        SegmentedMeter {
                            Layout.fillWidth: true
                            theme: themeTokens
                            valuePct: root.memPct
                            severity: root.memPct >= 88 ? "crit" : (root.memPct >= 75 ? "warn" : "ok")
                        }

                        RowLayout {
                            visible: Plasmoid.configuration.showGpu !== false && root.gpuAvail
                            Layout.fillWidth: true
                            Text { text: "VRAM (" + root.gpuName + ")"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(12); color: themeTokens.text; elide: Text.ElideRight; Layout.fillWidth: true }
                            Text {
                                text: root.vramUsedGb.toFixed(1) + " / " + root.vramTotalGb.toFixed(1) + " GB" + (root.gpuPowerW !== null ? (" · " + root.gpuPowerW + "W") : "")
                                font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                            }
                        }
                        SegmentedMeter {
                            visible: Plasmoid.configuration.showGpu !== false && root.gpuAvail
                            Layout.fillWidth: true
                            theme: themeTokens
                            valuePct: root.vramPct
                            severity: root.vramPct >= 90 ? "crit" : (root.vramPct >= 75 ? "warn" : "ok")
                        }
                    }
                }

                // Compact Top Processes preview (click "All →" to open full sortable Processes tab)
                BevelBox {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: themeTokens.sz(88)
                    theme: themeTokens
                    style: "etched"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Top Active Processes"
                                font.family: themeTokens.uiFont
                                font.pixelSize: themeTokens.fs(11)
                                color: themeTokens.text
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "All " + root.procCount + " →"
                                font.family: themeTokens.uiFont
                                font.pixelSize: themeTokens.fs(11)
                                color: topLinkMouse.containsMouse ? themeTokens.accent : themeTokens.textMuted
                                MouseArea {
                                    id: topLinkMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.activeTab = "procs"
                                }
                            }
                        }

                        Repeater {
                            model: root.sortedProcesses.slice(0, 4)
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: modelData.name
                                    font.family: themeTokens.uiFont
                                    font.pixelSize: themeTokens.fs(11)
                                    color: themeTokens.text
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 60
                                }
                                Text {
                                    text: modelData.cpuPct.toFixed(1) + "%"
                                    font.family: themeTokens.monoFont
                                    font.pixelSize: themeTokens.fs(11)
                                    horizontalAlignment: Text.AlignRight
                                    color: modelData.cpuPct >= 25 ? themeTokens.critColor
                                        : (modelData.cpuPct >= 10 ? themeTokens.warnColor : themeTokens.text)
                                    Layout.minimumWidth: themeTokens.sz(44)
                                    Layout.preferredWidth: themeTokens.sz(44)
                                    Layout.maximumWidth: themeTokens.sz(44)
                                }
                                Text {
                                    text: modelData.memText
                                    font.family: themeTokens.monoFont
                                    font.pixelSize: themeTokens.fs(11)
                                    horizontalAlignment: Text.AlignRight
                                    color: themeTokens.textMuted
                                    Layout.minimumWidth: themeTokens.sz(54)
                                    Layout.preferredWidth: themeTokens.sz(54)
                                    Layout.maximumWidth: themeTokens.sz(54)
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }

            // TAB 2: Processes (Classic Win2000 Task Manager Process List)
            BevelBox {
                visible: root.activeTab === "procs"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 140
                theme: themeTokens
                style: "sunken2"
                fillColor: themeTokens.viewBg

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 2
                    spacing: 0

                    // Raised Win2000 column header bar
                    BevelBox {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumHeight: themeTokens.sz(20)
                        Layout.preferredHeight: themeTokens.sz(20)
                        Layout.maximumHeight: themeTokens.sz(20)
                        theme: themeTokens
                        style: "raised1"
                        fillColor: themeTokens.face

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6; anchors.rightMargin: 6
                            spacing: 6

                            Text {
                                text: "Image Name"
                                font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.text
                                Layout.fillWidth: true; Layout.minimumWidth: 60
                            }
                            Text {
                                text: root.procSortBy === "cpu" ? "CPU ▾" : "CPU"
                                font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11)
                                color: root.procSortBy === "cpu" ? themeTokens.accent : themeTokens.text
                                horizontalAlignment: Text.AlignRight
                                Layout.minimumWidth: themeTokens.sz(48); Layout.preferredWidth: themeTokens.sz(48); Layout.maximumWidth: themeTokens.sz(48)
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.procSortBy = "cpu" }
                            }
                            Text {
                                text: root.procSortBy === "mem" ? "Mem ▾" : "Mem"
                                font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11)
                                color: root.procSortBy === "mem" ? themeTokens.accent : themeTokens.text
                                horizontalAlignment: Text.AlignRight
                                Layout.minimumWidth: themeTokens.sz(58); Layout.preferredWidth: themeTokens.sz(58); Layout.maximumWidth: themeTokens.sz(58)
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.procSortBy = "mem" }
                            }
                            Text {
                                text: "Task"
                                font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                                horizontalAlignment: Text.AlignRight
                                Layout.minimumWidth: themeTokens.sz(38); Layout.preferredWidth: themeTokens.sz(38); Layout.maximumWidth: themeTokens.sz(38)
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ListView {
                            id: procList
                            anchors.fill: parent
                            clip: true
                            model: root.sortedProcesses
                            boundsBehavior: Flickable.StopAtBounds
                            QQC2.ScrollBar.vertical: QQC2.ScrollBar { id: prBar; policy: QQC2.ScrollBar.AsNeeded }

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: procList.width - (prBar.visible ? prBar.width : 0)
                                height: themeTokens.sz(22)
                                color: pHover.containsMouse ? themeTokens.accent : (index % 2 === 1 ? themeTokens.viewAlt : "transparent")

                                MouseArea {
                                    id: pHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.NoButton
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6; anchors.rightMargin: 5
                                    spacing: 6

                                    Text {
                                        text: modelData.name + " (" + modelData.pid + ")"
                                        font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11)
                                        color: pHover.containsMouse ? "#FFFFFF" : themeTokens.text
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true; Layout.minimumWidth: 60
                                    }

                                    Text {
                                        text: modelData.cpuPct.toFixed(1) + "%"
                                        font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11)
                                        horizontalAlignment: Text.AlignRight
                                        color: pHover.containsMouse
                                            ? "#FFFFFF"
                                            : (modelData.cpuPct >= 25 ? themeTokens.critColor
                                               : (modelData.cpuPct >= 10 ? themeTokens.warnColor : themeTokens.text))
                                        Layout.minimumWidth: themeTokens.sz(48); Layout.preferredWidth: themeTokens.sz(48); Layout.maximumWidth: themeTokens.sz(48)
                                    }

                                    Text {
                                        text: modelData.memText
                                        font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11)
                                        horizontalAlignment: Text.AlignRight
                                        color: pHover.containsMouse ? "#DCE7F5" : themeTokens.textMuted
                                        Layout.minimumWidth: themeTokens.sz(58); Layout.preferredWidth: themeTokens.sz(58); Layout.maximumWidth: themeTokens.sz(58)
                                    }

                                    Item {
                                        Layout.minimumWidth: themeTokens.sz(38); Layout.preferredWidth: themeTokens.sz(38); Layout.maximumWidth: themeTokens.sz(38)
                                        Layout.fillHeight: true

                                        WinButton {
                                            visible: modelData.userOwned && modelData.pid > 1
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.right: parent.right
                                            theme: themeTokens
                                            text: "End"
                                            implicitWidth: themeTokens.sz(36)
                                            implicitHeight: themeTokens.sz(17)
                                            fontSize: themeTokens.fs(10)
                                            onClicked: root.endProcess(modelData.pid)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Win2000 Sunken Status Bar (Load Avg + Blinking Twin-Monitor LAN Throughput)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: themeTokens.sz(22)
                Layout.preferredHeight: themeTokens.sz(22)
                Layout.maximumHeight: themeTokens.sz(22)
                spacing: 3

                BevelBox {
                    Layout.preferredWidth: loadLbl.implicitWidth + 12
                    Layout.fillHeight: true
                    theme: themeTokens
                    style: "sunken1"
                    Text {
                        id: loadLbl
                        anchors.centerIn: parent
                        text: "Load " + root.loadAvg
                        font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                    }
                }

                BevelBox {
                    visible: Plasmoid.configuration.showNetwork !== false
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    theme: themeTokens
                    style: "sunken1"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6; anchors.rightMargin: 6
                        spacing: 6

                        // Blinking Win2000 Twin-Monitor LAN glyph
                        Item {
                            Layout.preferredWidth: 16; Layout.preferredHeight: 14
                            Rectangle { x: 0; y: 0; width: 9; height: 7; color: "#404040"; border.width: 1; border.color: "#808080"
                                Rectangle { anchors.fill: parent; anchors.margins: 1; color: root.netTxActive ? "#00E600" : "#1E3A5F" }
                            }
                            Rectangle { x: 6; y: 6; width: 9; height: 7; color: "#404040"; border.width: 1; border.color: "#808080"
                                Rectangle { anchors.fill: parent; anchors.margins: 1; color: root.netRxActive ? "#00E600" : "#1E3A5F" }
                            }
                        }

                        Text {
                            text: "↓ " + root.netRxText + "   ↑ " + root.netTxText
                            font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.text
                            elide: Text.ElideRight; Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }
}
