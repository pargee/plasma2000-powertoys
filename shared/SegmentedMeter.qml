import QtQuick

// Authentic Windows 2000 segmented progress meter
Item {
    id: meter

    required property var theme
    property real valuePct: 0 // 0..100
    property string severity: "ok"
    property color customFillColor: "transparent"

    implicitHeight: theme.sz(14)
    implicitWidth: 160

    readonly property color barColor: customFillColor !== Qt.rgba(0,0,0,0)
        ? customFillColor
        : theme.meterFillColor(severity)

    BevelBox {
        anchors.fill: parent
        theme: meter.theme
        style: "sunken1"
        fillColor: meter.theme.isClassic ? meter.theme.face : meter.theme.viewBg
    }

    Item {
        id: track
        anchors.fill: parent
        anchors.margins: 2
        clip: true

        readonly property int segW: 6
        readonly property int segGap: 2
        readonly property int segStep: segW + segGap
        readonly property int totalSegments: Math.max(1, Math.floor((width + segGap) / segStep))
        readonly property real clamped: Math.max(0, Math.min(100, meter.valuePct))
        readonly property int filledSegments: clamped <= 0.2
            ? 0
            : Math.max(1, Math.min(totalSegments, Math.round((clamped / 100.0) * totalSegments)))

        Row {
            visible: meter.theme.isClassic
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            spacing: track.segGap

            Repeater {
                model: track.filledSegments
                delegate: Rectangle {
                    width: track.segW
                    height: track.height
                    color: meter.barColor
                }
            }
        }

        Rectangle {
            visible: !meter.theme.isClassic
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: Math.round(track.width * (track.clamped / 100.0))
            radius: 2
            color: meter.barColor
        }
    }
}
