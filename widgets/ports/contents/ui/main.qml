import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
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

    property var ports: []
    property bool showAll: Plasmoid.configuration.showAllPorts === true
    property string filterText: ""

    readonly property var filteredPorts: {
        var q = filterText.trim().toLowerCase();
        var list = ports || [];
        if (!q) return list;
        var out = [];
        for (var i = 0; i < list.length; i++) {
            var p = list[i];
            if (String(p.port).indexOf(q) !== -1 || (p.process || "").toLowerCase().indexOf(q) !== -1) {
                out.push(p);
            }
        }
        return out;
    }

    readonly property string scriptPath: {
        var u = Qt.resolvedUrl("../scripts/ports_probe.py").toString();
        return u.indexOf("file://") === 0 ? u.slice(7) : u;
    }

    function shellQuote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    // Keep one executable source per mode. Plasma retains every distinct command as a QML property.
    readonly property string probeCommand: "timeout -k 2 10 python3 " + shellQuote(scriptPath) + (showAll ? " --all" : "")

    function refresh() {
        if (probeSource.connectedSources.length > 0) return;
        probeSource.connectSource(probeCommand);
    }

    function openUrl(url) {
        var cmd = "nohup xdg-open " + shellQuote(url) + " >/dev/null 2>&1 &";
        if (actionSource.connectedSources.indexOf(cmd) === -1) actionSource.connectSource(cmd);
    }

    function stopPid(pid) {
        if (!pid || pid <= 1) return;
        var cmd = "timeout -k 2 5 python3 " + shellQuote(scriptPath) + " stop " + pid;
        if (actionSource.connectedSources.indexOf(cmd) === -1) actionSource.connectSource(cmd);
        recheckTimer.restart();
    }

    Timer {
        id: recheckTimer
        interval: 600
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        interval: Math.max(2, Plasmoid.configuration.pollIntervalSec || 5) * 1000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Plasma5Support.DataSource {
        id: probeSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName);
            if (sourceName !== root.probeCommand) {
                // The user changed modes while the probe was running.
                Qt.callLater(root.refresh);
                return;
            }
            var out = (data["stdout"] || "").trim();
            if (!out) return;
            try {
                var parsed = JSON.parse(out);
                root.ports = parsed.ports || [];
                root.toolTipMainText = "Dev Ports (" + root.ports.length + " listening)";
                root.toolTipSubText = root.ports.slice(0, 4).map(function(x) { return ":" + x.port + " " + x.process; }).join("\n") || "No active local dev ports";
            } catch (e) {}
        }
    }

    Plasma5Support.DataSource {
        id: actionSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) { disconnectSource(sourceName); }
    }

    Component.onCompleted: refresh()

    compactRepresentation: Item {
        Layout.fillHeight: true
        Layout.minimumWidth: pRow.implicitWidth + 12
        Layout.preferredWidth: pRow.implicitWidth + 12
        Layout.maximumWidth: pRow.implicitWidth + 12

        BevelBox {
            visible: pMouse.containsMouse || pMouse.pressed || root.expanded
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            theme: themeTokens
            style: (pMouse.pressed || root.expanded) ? "sunken1" : "raised1"
            fillColor: (pMouse.pressed || root.expanded)
                ? themeTokens.facePressed
                : themeTokens.faceHover
        }

        RowLayout {
            id: pRow
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: (pMouse.pressed || root.expanded) ? 1 : 0
            anchors.verticalCenterOffset: (pMouse.pressed || root.expanded) ? 1 : 0
            spacing: 4

            Kirigami.Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: "network-wired"
                smooth: false
                animated: false
            }

            Text {
                text: ":" + (root.ports || []).length
                font.family: themeTokens.monoFont
                font.pixelSize: 11
                color: (root.ports || []).length > 0 ? themeTokens.text : themeTokens.textMuted
            }
        }

        MouseArea {
            id: pMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        implicitWidth: themeTokens.standardWidth
        implicitHeight: themeTokens.sz(260)
        Layout.minimumWidth: 340
        Layout.preferredWidth: themeTokens.standardWidth
        Layout.minimumHeight: 180
        Layout.preferredHeight: themeTokens.sz(260)

        BevelBox {
            anchors.fill: parent
            theme: themeTokens
            style: "raised2"
            fillColor: themeTokens.face
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 5
            spacing: 5

            WinTitleBar {
                theme: themeTokens
                title: "Local Dev Ports & Services"
                iconName: "network-wired"
                actionText: "Refresh"
                onActionClicked: root.refresh()
            }

            // Filter + Dev/All toggle row
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: themeTokens.sz(23)
                Layout.preferredHeight: themeTokens.sz(23)
                Layout.maximumHeight: themeTokens.sz(23)
                spacing: 4

                BevelBox {
                    Layout.fillWidth: true
                    Layout.preferredHeight: themeTokens.sz(21)
                    theme: themeTokens
                    style: "sunken1"
                    fillColor: themeTokens.viewBg

                    TextInput {
                        id: fltInput
                        anchors.fill: parent
                        anchors.leftMargin: 5; anchors.rightMargin: 5
                        verticalAlignment: TextInput.AlignVCenter
                        color: themeTokens.text
                        font.family: themeTokens.monoFont
                        font.pixelSize: themeTokens.fs(11)
                        clip: true
                        onTextChanged: root.filterText = text

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Filter by port or process..."
                            font.family: fltInput.font.family; font.pixelSize: fltInput.font.pixelSize
                            color: themeTokens.textDisabled
                            visible: fltInput.text.length === 0
                        }
                    }
                }

                WinButton {
                    theme: themeTokens
                    text: root.showAll ? "All TCP" : "Dev Only"
                    active: root.showAll
                    implicitHeight: themeTokens.sz(21)
                    onClicked: {
                        root.showAll = !root.showAll;
                        root.refresh();
                    }
                }
            }

            // Classic Win2000 ListView table (sunken white sheet with raised column header)
            BevelBox {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 110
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
                        Layout.preferredHeight: themeTokens.sz(20)
                        theme: themeTokens
                        style: "raised1"
                        fillColor: themeTokens.face

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6; anchors.rightMargin: 6
                            spacing: 6
                            Text { text: "Port"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.text; Layout.minimumWidth: themeTokens.sz(52); Layout.preferredWidth: themeTokens.sz(52); Layout.maximumWidth: themeTokens.sz(52) }
                            Text { text: "Process"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.text; Layout.fillWidth: true; Layout.minimumWidth: 40 }
                            Text { text: "Bind"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted; Layout.minimumWidth: themeTokens.sz(68); Layout.preferredWidth: themeTokens.sz(68); Layout.maximumWidth: themeTokens.sz(68) }
                            Text { text: "Actions"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.text; Layout.minimumWidth: themeTokens.sz(88); Layout.preferredWidth: themeTokens.sz(88); Layout.maximumWidth: themeTokens.sz(88); horizontalAlignment: Text.AlignRight }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors.centerIn: parent
                            visible: root.filteredPorts.length === 0
                            text: "No matching listening TCP ports"
                            font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                        }

                        ListView {
                            id: portList
                            anchors.fill: parent
                            clip: true
                            model: root.filteredPorts
                            boundsBehavior: Flickable.StopAtBounds
                            QQC2.ScrollBar.vertical: QQC2.ScrollBar { id: pBar; policy: QQC2.ScrollBar.AsNeeded }

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: portList.width - (pBar.visible ? pBar.width : 0)
                                height: themeTokens.sz(24)
                                color: rowHover.containsMouse ? themeTokens.accent : (index % 2 === 1 ? themeTokens.viewAlt : "transparent")

                                MouseArea {
                                    id: rowHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.NoButton
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6; anchors.rightMargin: 5
                                    spacing: 6

                                    Text {
                                        text: ":" + modelData.port
                                        font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(12)
                                        color: rowHover.containsMouse ? "#FFFFFF" : themeTokens.text
                                        Layout.minimumWidth: themeTokens.sz(52)
                                        Layout.preferredWidth: themeTokens.sz(52)
                                        Layout.maximumWidth: themeTokens.sz(52)
                                    }

                                    Text {
                                        text: modelData.process + (modelData.pid > 0 ? (" (" + modelData.pid + ")") : "")
                                        font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(12)
                                        color: rowHover.containsMouse ? "#FFFFFF" : themeTokens.text
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 40
                                    }

                                    Text {
                                        text: modelData.bind
                                        font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11)
                                        color: rowHover.containsMouse ? "#DCE7F5" : themeTokens.textMuted
                                        Layout.minimumWidth: themeTokens.sz(68)
                                        Layout.preferredWidth: themeTokens.sz(68)
                                        Layout.maximumWidth: themeTokens.sz(68)
                                        elide: Text.ElideRight
                                    }

                                    RowLayout {
                                        Layout.minimumWidth: themeTokens.sz(88)
                                        Layout.preferredWidth: themeTokens.sz(88)
                                        Layout.maximumWidth: themeTokens.sz(88)
                                        spacing: 3
                                        Item { Layout.fillWidth: true }

                                        WinButton {
                                            theme: themeTokens
                                            text: "Open"
                                            implicitWidth: themeTokens.sz(44)
                                            implicitHeight: themeTokens.sz(19)
                                            fontSize: themeTokens.fs(10)
                                            onClicked: root.openUrl(modelData.url)
                                        }

                                        WinButton {
                                            visible: modelData.userOwned && modelData.pid > 0
                                            theme: themeTokens
                                            text: "Stop"
                                            implicitWidth: themeTokens.sz(40)
                                            implicitHeight: themeTokens.sz(19)
                                            fontSize: themeTokens.fs(10)
                                            onClicked: root.stopPid(modelData.pid)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Sunken Win2000 Status Bar
            BevelBox {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: themeTokens.sz(22)
                Layout.preferredHeight: themeTokens.sz(22)
                Layout.maximumHeight: themeTokens.sz(22)
                theme: themeTokens
                style: "sunken1"
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left; anchors.leftMargin: 6
                    text: root.filteredPorts.length + " listening " + (root.showAll ? "TCP ports" : "dev ports") + " (Stop sends SIGTERM to user PIDs)"
                    font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                }
            }
        }
    }
}
