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

    readonly property bool isPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        || Plasmoid.formFactor === PlasmaCore.Types.Vertical

    preferredRepresentation: isPanel ? compactRepresentation : fullRepresentation

    ThemeTokens {
        id: themeTokens
        mode: Plasmoid.configuration.themeMode || "plasma2000"
        fontScalePct: Plasmoid.configuration.fontScalePct || 100
    }

    property bool loaded: false
    property bool loading: false
    property var homeData: null
    property var peekData: null
    property var hoveredDay: null
    property bool showTenDay: false
    property string peekQuery: ""
    property string peekError: ""
    readonly property bool isPeeking: peekData !== null
    readonly property var viewData: peekData !== null ? peekData : homeData

    readonly property string location: viewData ? (viewData.location || "Local") : "Locating..."
    readonly property string updatedLocal: viewData ? (viewData.updatedLocal || "") : ""
    readonly property int temp: viewData ? (viewData.temp || 0) : 0
    readonly property int feelsLike: viewData ? (viewData.feelsLike || 0) : 0
    readonly property int humidity: viewData ? (viewData.humidity || 0) : 0
    readonly property int wind: viewData ? (viewData.wind || 0) : 0
    readonly property string degSym: viewData ? (viewData.degSym || "°F") : "°F"
    readonly property string windSym: viewData ? (viewData.windSym || "mph") : "mph"
    readonly property string condition: viewData ? (viewData.condition || "—") : "—"
    readonly property string iconKind: viewData ? (viewData.icon || "sun") : "sun"
    readonly property var hourly: viewData ? (viewData.hourly || []) : []
    readonly property real hourlyMin: (viewData && viewData.hourlyMin !== undefined) ? viewData.hourlyMin : 0
    readonly property real hourlyMax: (viewData && viewData.hourlyMax !== undefined) ? viewData.hourlyMax : 100
    readonly property var forecast: viewData ? (viewData.forecast || []) : []

    // Home-only properties so the taskbar tray readout ALWAYS stays pinned to your default location
    readonly property string homeLocation: homeData ? (homeData.location || "Local") : "Locating..."
    readonly property int homeTemp: homeData ? (homeData.temp || 0) : 0
    readonly property string homeDegSym: homeData ? (homeData.degSym || "°F") : "°F"
    readonly property string homeIconKind: homeData ? (homeData.icon || "sun") : "sun"

    property string lastError: ""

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

    function refreshHome() {
        loading = true;
        var city = Plasmoid.configuration.city || "";
        var units = Plasmoid.configuration.units || "imperial";
        // Reuse the source name across polls so Plasma's QML property map stays bounded.
        var cmd = "timeout -k 2 20 python3 " + shellQuote(scriptPath) + " --city " + shellQuote(city) + " --units " + shellQuote(units);
        if (execSource.connectedSources.indexOf(cmd) === -1) execSource.connectSource(cmd);
    }

    function peekCity(query) {
        var q = String(query || "").trim();
        if (!q) {
            clearPeek();
            return;
        }
        peekQuery = q;
        peekError = "";
        loading = true;
        var units = Plasmoid.configuration.units || "imperial";
        var cmd = "timeout -k 2 20 python3 " + shellQuote(scriptPath) + " --peek --city " + shellQuote(q) + " --units " + shellQuote(units);
        if (execSource.connectedSources.indexOf(cmd) === -1) execSource.connectSource(cmd);
    }

    function clearPeek() {
        peekData = null;
        peekQuery = "";
        peekError = "";
    }

    function refresh() {
        if (isPeeking && peekQuery.length > 0) {
            peekCity(peekQuery);
        } else {
            refreshHome();
        }
    }

    Plasma5Support.DataSource {
        id: execSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName);
            root.loading = false;
            var isPeekReq = sourceName.indexOf(" --peek ") !== -1;
            var out = (data["stdout"] || "").trim();
            if (!out) return;
            try {
                var d = JSON.parse(out);
                if (!d.ok) {
                    if (isPeekReq) {
                        root.peekError = d.error || "City not found";
                    } else {
                        root.lastError = d.error || "Weather unavailable";
                    }
                    return;
                }
                if (isPeekReq) {
                    root.peekError = "";
                    root.peekData = d;
                } else {
                    root.loaded = true;
                    root.lastError = "";
                    root.homeData = d;
                    root.toolTipMainText = root.homeLocation + " — " + root.homeTemp + root.homeDegSym;
                    root.toolTipSubText = (d.condition || "") + " · Feels " + (d.feelsLike || 0) + (d.degSym || "°F")
                        + " · Wind " + (d.wind || 0) + " " + (d.windSym || "mph");
                }
            } catch (e) {}
        }
    }

    Timer {
        interval: Math.max(5, Plasmoid.configuration.pollIntervalMin || 20) * 60000
        running: true
        repeat: true
        onTriggered: root.refreshHome()
    }

    // Snap back to compact 5-day home weather cleanly when closing a panel popup
    onExpandedChanged: {
        if (!expanded) {
            hoveredDay = null;
            if (showTenDay) showTenDay = false;
            if (isPeeking) clearPeek();
        }
    }

    Connections {
        target: Plasmoid.configuration
        function onCityChanged() { root.clearPeek(); root.refreshHome(); }
        function onUnitsChanged() { root.refreshHome(); if (root.isPeeking) root.peekCity(root.peekQuery); }
    }

    Component.onCompleted: refreshHome()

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
                source: root.xdgIcon(root.homeIconKind)
                smooth: false
                animated: false
            }
            Text {
                text: root.loaded ? (root.homeTemp + root.homeDegSym) : "…"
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
        Layout.maximumHeight: root.isPanel ? implicitHeight : Number.POSITIVE_INFINITY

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

            // Height-locked quick-peek city search bar (never changes default location)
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
                        id: cityInput
                        anchors.fill: parent
                        anchors.leftMargin: 5
                        anchors.rightMargin: 5
                        verticalAlignment: TextInput.AlignVCenter
                        color: themeTokens.text
                        font.family: themeTokens.uiFont
                        font.pixelSize: themeTokens.fs(11)
                        clip: true
                        onAccepted: root.peekCity(text)
                        Keys.onEscapePressed: function(ev) {
                            if (text.length > 0 || root.isPeeking) {
                                text = "";
                                root.clearPeek();
                                ev.accepted = true;
                            }
                        }

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Peek another city (e.g. Tokyo, London)..."
                            font.family: cityInput.font.family
                            font.pixelSize: cityInput.font.pixelSize
                            color: themeTokens.textDisabled
                            visible: cityInput.text.length === 0
                        }
                    }
                }

                WinButton {
                    theme: themeTokens
                    text: "Peek"
                    enabledControl: !root.loading && cityInput.text.trim().length > 0
                    implicitWidth: themeTokens.sz(46)
                    implicitHeight: themeTokens.sz(21)
                    fontSize: themeTokens.fs(11)
                    onClicked: root.peekCity(cityInput.text)
                }

                WinButton {
                    visible: root.isPeeking || root.peekError.length > 0
                    theme: themeTokens
                    text: "Home"
                    implicitWidth: themeTokens.sz(48)
                    implicitHeight: themeTokens.sz(21)
                    fontSize: themeTokens.fs(11)
                    onClicked: {
                        cityInput.text = "";
                        root.clearPeek();
                    }
                }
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

            // 5-Day / 10-Day Retro Forecast Grid (hover any day for detailed condition, precip & wind)
            ColumnLayout {
                visible: (root.forecast || []).length > 0
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumHeight: themeTokens.sz(20)
                    Layout.preferredHeight: themeTokens.sz(20)
                    Layout.maximumHeight: themeTokens.sz(20)
                    spacing: 4

                    Text {
                        text: root.showTenDay ? "10-Day Forecast" : "5-Day Forecast"
                        font.family: themeTokens.uiFont
                        font.pixelSize: themeTokens.fs(12)
                        color: themeTokens.text
                    }

                    Item { Layout.fillWidth: true }

                    WinButton {
                        theme: themeTokens
                        text: "5d"
                        active: !root.showTenDay
                        implicitWidth: themeTokens.sz(32)
                        implicitHeight: themeTokens.sz(19)
                        fontSize: themeTokens.fs(10)
                        onClicked: root.showTenDay = false
                    }

                    WinButton {
                        visible: (root.forecast || []).length > 5
                        theme: themeTokens
                        text: "10d"
                        active: root.showTenDay
                        implicitWidth: themeTokens.sz(36)
                        implicitHeight: themeTokens.sz(19)
                        fontSize: themeTokens.fs(10)
                        onClicked: root.showTenDay = true
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 5
                    columnSpacing: 4
                    rowSpacing: 4

                    Repeater {
                        model: (root.forecast || []).slice(0, root.showTenDay ? 10 : 5)
                        delegate: BevelBox {
                            id: dayTile
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: dayCol.implicitHeight + 10
                            theme: themeTokens
                            style: dayMouse.containsMouse ? "raised1" : "sunken1"
                            fillColor: dayMouse.containsMouse ? themeTokens.faceHover : themeTokens.faceAlt

                            ColumnLayout {
                                id: dayCol
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: (root.showTenDay && dayTile.index >= 5 && dayTile.modelData.shortDate)
                                        ? (dayTile.modelData.day + " " + dayTile.modelData.shortDate)
                                        : dayTile.modelData.day
                                    font.family: themeTokens.uiFont
                                    font.pixelSize: themeTokens.fs(root.showTenDay && dayTile.index >= 5 ? 10 : 11)
                                    color: themeTokens.text
                                }
                                Kirigami.Icon {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    source: root.xdgIcon(dayTile.modelData.icon)
                                    smooth: false
                                    animated: false
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: dayTile.modelData.high + "°/" + dayTile.modelData.low + "°"
                                    font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.text
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: dayTile.modelData.pop > 0 ? (dayTile.modelData.pop + "%") : "—"
                                    font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(10); color: themeTokens.textMuted
                                }
                            }

                            MouseArea {
                                id: dayMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.NoButton
                                onEntered: root.hoveredDay = dayTile.modelData
                                onExited: {
                                    if (root.hoveredDay === dayTile.modelData) {
                                        root.hoveredDay = null;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Sunken Win2000 Status Bar (shows hovered day detail live, just like classic Win2k Explorer)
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
                    anchors.right: parent.right; anchors.rightMargin: 6
                    elide: Text.ElideRight
                    text: {
                        if (root.hoveredDay) {
                            var d = root.hoveredDay;
                            var lbl = d.fullDay || d.day || "";
                            var s = lbl + " — " + (d.condition || "—");
                            if (d.pop > 0) s += " · " + d.pop + "%" + (d.precipText ? (" (" + d.precipText + ")") : "");
                            if (d.windMax > 0) s += " · Wind " + d.windMax + " " + root.windSym;
                            return s;
                        }
                        if (root.peekError.length > 0) return root.peekError;
                        if (root.isPeeking) return "Peeking · Home: " + root.homeLocation + " (" + root.homeTemp + root.homeDegSym + ")";
                        return root.updatedLocal ? ("Updated " + root.updatedLocal + " · Open-Meteo") : "Open-Meteo";
                    }
                    font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11)
                    color: root.hoveredDay
                        ? themeTokens.text
                        : (root.peekError.length > 0 ? themeTokens.critColor : themeTokens.textMuted)
                }
            }
        }
    }
}
