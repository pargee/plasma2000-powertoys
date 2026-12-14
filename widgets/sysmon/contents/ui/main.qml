import QtQuick
import QtQuick.Layouts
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
    property int _seq: 0

    readonly property string scriptPath: {
        var u = Qt.resolvedUrl("../scripts/sysmon_probe.py").toString();
        return u.indexOf("file://") === 0 ? u.slice(7) : u;
    }

    function pushPoint(arr, val) {
        var next = arr.slice(-39);
        next.push(val);
        return next;
    }

    function poll() {
        _seq += 1;
        execSource.connectSource("python3 '" + scriptPath.replace(/'/g, "'\\''") + "' #s=" + _seq);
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
                root.toolTipMainText = "System Monitor — CPU " + Math.round(root.cpuPct) + "%";
                root.toolTipSubText = "RAM " + root.memUsedGb.toFixed(1) + "/" + root.memTotalGb.toFixed(1) + " GB"
                    + (root.gpuAvail ? (" · GPU " + Math.round(root.gpuPct) + "%") : "")
                    + " · Net ↓" + root.netRxText + " ↑" + root.netTxText;
            } catch (e) {}
        }
    }

    Timer {
        interval: Math.max(1000, Plasmoid.configuration.pollIntervalMs || 2000)
        running: true
        repeat: true
        onTriggered: root.poll()
    }

    Component.onCompleted: poll()

    // Taskbar compact view: Classic Win2000 Task Manager green CPU tray meter + blinking twin-monitor LAN icon
    compactRepresentation: Item {
        Layout.fillHeight: true
        Layout.minimumWidth: cRow.implicitWidth + 8
        Layout.preferredWidth: cRow.implicitWidth + 8
        Layout.maximumWidth: cRow.implicitWidth + 8

        RowLayout {
            id: cRow
            anchors.centerIn: parent
            spacing: 4

            BevelBox {
                theme: themeTokens
                style: "sunken1"
                fillColor: themeTokens.graphBg
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    anchors.margins: 2
                    height: Math.max(1, Math.round((parent.height - 4) * Math.min(100, root.cpuPct) / 100.0))
                    color: root.cpuPct >= 85 ? themeTokens.graphLineCrit : themeTokens.graphLineOk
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
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        id: full
        implicitWidth: themeTokens.standardWidth
        implicitHeight: mainCol.implicitHeight + 12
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
            id: mainCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 5
            spacing: 6

            WinTitleBar {
                theme: themeTokens
                title: "Windows 2000 System Monitor"
                iconName: "utilities-system-monitor"
            }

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
