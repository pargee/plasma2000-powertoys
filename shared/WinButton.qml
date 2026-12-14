import QtQuick

// Authentic Windows 2000 tactile raised/sunken pushbutton (regular weight, plain black text)
Item {
    id: btn

    required property var theme
    property string text: ""
    property bool active: false
    property bool enabledControl: true
    property int fontSize: theme.fs(11)
    property bool bold: false
    property color textColor: theme.text

    signal clicked()

    implicitWidth: Math.max(theme.sz(48), lbl.implicitWidth + 14)
    implicitHeight: theme.sz(22)

    BevelBox {
        anchors.fill: parent
        theme: btn.theme
        style: (mouse.pressed || btn.active) ? "sunken1" : "raised1"
        fillColor: (mouse.pressed || btn.active)
            ? btn.theme.facePressed
            : (mouse.containsMouse ? btn.theme.faceHover : btn.theme.face)
    }

    Text {
        id: lbl
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: (mouse.pressed || btn.active) ? 1 : 0
        anchors.verticalCenterOffset: (mouse.pressed || btn.active) ? 1 : 0
        text: btn.text
        font.family: btn.theme.uiFont
        font.pixelSize: btn.fontSize
        font.bold: btn.bold
        color: btn.enabledControl ? btn.textColor : btn.theme.textDisabled
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.enabledControl
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: btn.clicked()
    }
}
