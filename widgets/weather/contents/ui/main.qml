import QtQuick
import QtQuick.Layouts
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

    property bool loaded: false
    property bool loading: false
    property string location: "Locating..."
    property string updatedLocal: ""
    property int temp: 0
    property int feelsLike: 0
    property int humidity: 0
    property int wind: 0
    property string degSym: "°F"
    property string windSym: "mph"
    property string condition: "—"
    property string iconKind: "sun"
    property var hourly: []
    property real hourlyMin: 0
    property real hourlyMax: 100
    property var forecast: []
    property string lastError: ""
    property int _seq: 0

    readonly property string scriptPath: {
        var u = Qt.resolvedUrl("../scripts/weather_probe.py").toString();
        return u.indexOf("file://") === 0 ? u.slice(7) : u;
    }

    function shellQuote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    function xdgIcon(k) {
        if (k === "sun") return "weather-clear";
        if (k === "moon") return "weather-clear-night";
        if (k === "partly") return "weather-few-clouds";
        if (k === "cloud") return "weather-overcast";
        if (k === "fog") return "weather-fog";
        if (k === "rain") return "weather-showers";
        if (k === "snow") return "weather-snow";
        if (k === "storm") return "weather-storm";
        return "weather-few-clouds";
    }

    function refresh() {
        loading = true;
        _seq += 1;
        var city = Plasmoid.configuration.city || "";
        var units = Plasmoid.configuration.units || "imperial";
        execSource.connectSource("python3 " + shellQuote(scriptPath) + " --city " + shellQuote(city) + " --units " + shellQuote(units) + " #w=" + _seq);
    }

    Plasma5Support.DataSource {
        id: execSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName);
            root.loading = false;
            var out = (data["stdout"] || "").trim();
            if (!out) return;
            try {
                var d = JSON.parse(out);
                if (!d.ok) {
                    root.lastError = d.error || "Weather unavailable";
                    return;
                }
                root.loaded = true;
                root.lastError = "";
                root.location = d.location || "Local";
                root.updatedLocal = d.updatedLocal || "";
                root.temp = d.temp || 0;
                root.feelsLike = d.feelsLike || 0;
                root.humidity = d.humidity || 0;
                root.wind = d.wind || 0;
                root.degSym = d.degSym || "°F";
                root.windSym = d.windSym || "mph";
                root.condition = d.condition || "";
                root.iconKind = d.icon || "sun";
                root.hourly = d.hourly || [];
                root.hourlyMin = d.hourlyMin !== undefined ? d.hourlyMin : 0;
                root.hourlyMax = d.hourlyMax !== undefined ? d.hourlyMax : 100;
                root.forecast = d.forecast || [];
                root.toolTipMainText = root.location + " — " + root.temp + root.degSym;
                root.toolTipSubText = root.condition + " · Feels " + root.feelsLike + root.degSym + " · Wind " + root.wind + " " + root.windSym;
            } catch (e) {}
        }
    }

    Timer {
        interval: Math.max(5, Plasmoid.configuration.pollIntervalMin || 20) * 60000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Connections {
        target: Plasmoid.configuration
        function onCityChanged() { root.refresh(); }
        function onUnitsChanged() { root.refresh(); }
    }

    Component.onCompleted: refresh()

    // Classic late-90s taskbar tray thermometer + temperature readout
    compactRepresentation: Item {
        Layout.fillHeight: true
        Layout.minimumWidth: wRow.implicitWidth + 12
        Layout.preferredWidth: wRow.implicitWidth + 12
        Layout.maximumWidth: wRow.implicitWidth + 12

        BevelBox {
            visible: wMouse.containsMouse || wMouse.pressed || root.expanded
            anchors.fill: parent
            anchors.topMargin: 2; anchors.bottomMargin: 2
            theme: themeTokens
            style: (wMouse.pressed || root.expanded) ? "sunken1" : "raised1"
            fillColor: (wMouse.pressed || root.expanded)
                ? themeTokens.facePressed
                : themeTokens.faceHover
        }

        RowLayout {
            id: wRow
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: (wMouse.pressed || root.expanded) ? 1 : 0
            anchors.verticalCenterOffset: (wMouse.pressed || root.expanded) ? 1 : 0
            spacing: 4
            Kirigami.Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: root.xdgIcon(root.iconKind)
                smooth: false
                animated: false
            }
            Text {
                text: root.loaded ? (root.temp + root.degSym) : "…"
                font.family: themeTokens.monoFont; font.pixelSize: 11; color: themeTokens.text
            }
        }

        MouseArea {
            id: wMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        implicitWidth: themeTokens.standardWidth
        implicitHeight: wCol.implicitHeight + 12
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
            id: wCol
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            anchors.margins: 5
            spacing: 6

            WinTitleBar {
                theme: themeTokens
                title: "Weather Station — " + root.location
                iconName: root.xdgIcon(root.iconKind)
                actionText: root.loading ? "..." : "Refresh"
                actionEnabled: !root.loading
                onActionClicked: root.refresh()
            }

            // Current Conditions Box
            BevelBox {
                Layout.fillWidth: true
                implicitHeight: curRow.implicitHeight + 12
                theme: themeTokens
                style: "etched"

                RowLayout {
                    id: curRow
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 10

                    // Classic sunken icon badge using native icon-theme recreation
                    BevelBox {
                        Layout.preferredWidth: themeTokens.sz(50)
                        Layout.preferredHeight: themeTokens.sz(50)
                        theme: themeTokens
                        style: "sunken2"
                        fillColor: themeTokens.isClassic ? "#3A6EA5" : themeTokens.viewBg

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 32
                            height: 32
                            source: root.xdgIcon(root.iconKind)
                            smooth: false
                            animated: false
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            spacing: 8
                            Text {
                                text: root.loaded ? (root.temp + root.degSym) : "—"
                                font.family: themeTokens.monoFont
                                font.pixelSize: themeTokens.fs(24)
                                color: themeTokens.text
                            }
                            Text {
                                text: root.condition
                                font.family: themeTokens.uiFont
                                font.pixelSize: themeTokens.fs(13)
                                color: themeTokens.text
                            }
                        }

                        Text {
                            text: root.loaded
                                ? ("Feels " + root.feelsLike + root.degSym + " · Humidity " + root.humidity + "% · Wind " + root.wind + " " + root.windSym)
                                : (root.lastError || "Fetching Open-Meteo telemetry...")
                            font.family: themeTokens.uiFont
                            font.pixelSize: themeTokens.fs(11)
                            color: themeTokens.textMuted
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            // 24h Hourly Temperature Sparkline
            ColumnLayout {
                visible: (root.hourly || []).length > 1
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Next 24h Temperature Curve"; font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(12); color: themeTokens.text }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: Math.round(root.hourlyMin + 2) + root.degSym + " – " + Math.round(root.hourlyMax - 2) + root.degSym
                        font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                    }
                }

                SparklineGraph {
                    Layout.fillWidth: true
                    Layout.preferredHeight: themeTokens.sz(38)
                    theme: themeTokens
                    points: root.hourly
                    minValue: root.hourlyMin
                    maxValue: root.hourlyMax
                    lineColor: themeTokens.graphLineOk
                }
            }

            // 5-Day Retro Forecast Strip
            RowLayout {
                visible: (root.forecast || []).length > 0
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: root.forecast
                    delegate: BevelBox {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: dayCol.implicitHeight + 10
                        theme: themeTokens
                        style: "sunken1"
                        fillColor: themeTokens.faceAlt

                        ColumnLayout {
                            id: dayCol
                            anchors.centerIn: parent
                            spacing: 2

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.day
                                font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.text
                            }
                            Kirigami.Icon {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22
                                source: root.xdgIcon(modelData.icon)
                                smooth: false
                                animated: false
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.high + "°/" + modelData.low + "°"
                                font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.text
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.pop > 0 ? (modelData.pop + "%") : "—"
                                font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(10); color: themeTokens.textMuted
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
                    text: root.updatedLocal ? ("Updated " + root.updatedLocal + " · Open-Meteo") : "Open-Meteo"
                    font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                }
            }
        }
    }
}
