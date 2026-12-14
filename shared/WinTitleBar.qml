import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Authentic Windows 2000 active titlebar (#0A246A -> #A6CAF0) matching AI Quota Monitor (26px, 13px bold)
Rectangle {
    id: bar

    required property var theme
    property string title: ""
    property string iconName: "utilities-system-monitor"
    property string actionText: ""
    property bool actionEnabled: true

    signal actionClicked()

    Layout.fillWidth: true
    Layout.fillHeight: false
    Layout.minimumHeight: theme.sz(26)
    Layout.preferredHeight: theme.sz(26)
    Layout.maximumHeight: theme.sz(26)
    radius: theme.isClassic ? 0 : 3
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: theme.titleStart }
        GradientStop { position: 1.0; color: theme.titleEnd }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 4
        spacing: 6

        Kirigami.Icon {
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            source: bar.iconName
            smooth: false
            animated: false
        }

        Text {
            text: bar.title
            font.family: bar.theme.uiFont
            font.pixelSize: bar.theme.fs(13)
            font.bold: true
            color: bar.theme.titleText
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        WinButton {
            visible: bar.actionText.length > 0
            theme: bar.theme
            text: bar.actionText
            enabledControl: bar.actionEnabled
            implicitHeight: bar.theme.sz(19)
            fontSize: bar.theme.fs(11)
            onClicked: bar.actionClicked()
        }
    }
}
