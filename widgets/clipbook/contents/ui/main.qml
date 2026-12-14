import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.clipboard as Clipboard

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

    property string filterText: ""
    property string statusFlash: ""

    Clipboard.HistoryModel {
        id: historyModel
    }

    KItemModels.KSortFilterProxyModel {
        id: filteredModel
        sourceModel: historyModel
        filterRoleName: "display"
        filterRegularExpression: root.filterText.trim().length > 0
            ? new RegExp(root.escapeRegex(root.filterText.trim()), "i")
            : new RegExp("")
    }

    function escapeRegex(s) {
        return String(s).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    }

    function previewLine(s) {
        if (!s) return "";
        return String(s).trim().replace(/\r?\n+/g, " ↵ ").replace(/[ \t]+/g, " ");
    }

    function flashStatus(msg) {
        statusFlash = msg;
        flashTimer.restart();
    }

    function copyItem(uuid) {
        if (!uuid) return;
        historyModel.moveToTop(uuid);
        flashStatus("Copied entry to clipboard");
        if (root.isPanel && Plasmoid.configuration.closeOnCopy !== false) {
            root.expanded = false;
        }
    }

    Timer {
        id: flashTimer
        interval: 2000
        repeat: false
        onTriggered: root.statusFlash = ""
    }

    toolTipMainText: "ClipBook Viewer (" + historyModel.sourceCount + " items"
        + (historyModel.starredCount > 0 ? (", " + historyModel.starredCount + " pinned") : "") + ")"
    toolTipSubText: {
        var cur = previewLine(historyModel.currentText);
        if (!cur) return "Clipboard is empty — click to open ClipBook";
        return (cur.length > 96 ? (cur.slice(0, 96) + "…") : cur);
    }

    // Panel / Taskbar compact representation (always-visible native Win2k clipboard badge)
    compactRepresentation: Item {
        Layout.fillHeight: true
        Layout.minimumWidth: cRow.implicitWidth + 12
        Layout.preferredWidth: cRow.implicitWidth + 12
        Layout.maximumWidth: cRow.implicitWidth + 12

        BevelBox {
            visible: cMouse.containsMouse || cMouse.pressed || root.expanded
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            theme: themeTokens
            style: (cMouse.pressed || root.expanded) ? "sunken1" : "raised1"
            fillColor: (cMouse.pressed || root.expanded)
                ? themeTokens.facePressed
                : themeTokens.faceHover
        }

        RowLayout {
            id: cRow
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: (cMouse.pressed || root.expanded) ? 1 : 0
            anchors.verticalCenterOffset: (cMouse.pressed || root.expanded) ? 1 : 0
            spacing: 4

            Kirigami.Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: "klipper"
                smooth: false
                animated: false
            }

            Text {
                text: String(historyModel.sourceCount)
                font.family: themeTokens.monoFont
                font.pixelSize: 11
                color: historyModel.sourceCount > 0 ? themeTokens.text : themeTokens.textMuted
            }

            Text {
                visible: Plasmoid.configuration.showPanelSnippet === true && root.previewLine(historyModel.currentText).length > 0
                text: {
                    var s = root.previewLine(historyModel.currentText);
                    return s.length > 18 ? (s.slice(0, 18) + "…") : s;
                }
                font.family: themeTokens.uiFont
                font.pixelSize: 11
                color: themeTokens.textMuted
                Layout.maximumWidth: 120
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: cMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    // Full Win2000 ClipBook Viewer representation (panel popup or desktop widget)
    fullRepresentation: Item {
        id: fullRep
        implicitWidth: themeTokens.standardWidth
        implicitHeight: themeTokens.sz(340)
        Layout.minimumWidth: 340
        Layout.preferredWidth: themeTokens.standardWidth
        Layout.minimumHeight: 220
        Layout.preferredHeight: themeTokens.sz(340)

        Keys.onEscapePressed: function(ev) {
            if (fltInput.text.length > 0) {
                fltInput.text = "";
                ev.accepted = true;
            } else if (root.isPanel) {
                root.expanded = false;
                ev.accepted = true;
            }
        }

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
                title: "ClipBook Viewer"
                iconName: "klipper"
                actionText: "Clear"
                actionEnabled: historyModel.sourceCount > 0
                onActionClicked: {
                    historyModel.clearHistory();
                    root.flashStatus("Cleared unpinned clipboard history");
                }
            }

            // Height-locked filter + All / Pinned toggle bar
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
                        anchors.leftMargin: 5
                        anchors.rightMargin: 5
                        verticalAlignment: TextInput.AlignVCenter
                        color: themeTokens.text
                        font.family: themeTokens.monoFont
                        font.pixelSize: themeTokens.fs(11)
                        clip: true
                        onTextChanged: root.filterText = text

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Filter clipboard history..."
                            font.family: fltInput.font.family
                            font.pixelSize: fltInput.font.pixelSize
                            color: themeTokens.textDisabled
                            visible: fltInput.text.length === 0
                        }
                    }
                }

                WinButton {
                    theme: themeTokens
                    text: "All"
                    active: !historyModel.starredOnly
                    implicitWidth: themeTokens.sz(38)
                    implicitHeight: themeTokens.sz(21)
                    fontSize: themeTokens.fs(11)
                    onClicked: historyModel.starredOnly = false
                }

                WinButton {
                    theme: themeTokens
                    text: historyModel.starredCount > 0 ? ("Pinned (" + historyModel.starredCount + ")") : "Pinned"
                    active: historyModel.starredOnly
                    implicitWidth: Math.max(themeTokens.sz(56), themeTokens.sz(historyModel.starredCount > 0 ? 74 : 56))
                    implicitHeight: themeTokens.sz(21)
                    fontSize: themeTokens.fs(11)
                    onClicked: historyModel.starredOnly = true
                }
            }

            // Optional secret-data notice when Klipper detects password/sensitive clipboard data
            BevelBox {
                visible: Boolean(historyModel.sourceModel && historyModel.sourceModel.hasPassword)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: themeTokens.sz(26)
                Layout.preferredHeight: themeTokens.sz(26)
                Layout.maximumHeight: themeTokens.sz(26)
                theme: themeTokens
                style: "sunken1"
                fillColor: themeTokens.stickyBg

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 4
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: "Sensitive item on clipboard (not saved to history)"
                        font.family: themeTokens.uiFont
                        font.pixelSize: themeTokens.fs(11)
                        color: themeTokens.warnColor
                        elide: Text.ElideRight
                    }

                    WinButton {
                        theme: themeTokens
                        text: "Clear Secret"
                        implicitHeight: themeTokens.sz(19)
                        fontSize: themeTokens.fs(10)
                        onClicked: {
                            if (historyModel.sourceModel && historyModel.sourceModel.clearSecret) {
                                historyModel.sourceModel.clearSecret();
                            }
                        }
                    }
                }
            }

            // Sunken Win2000 ClipBook list well
            BevelBox {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 120
                theme: themeTokens
                style: "sunken2"
                fillColor: themeTokens.viewBg

                Item {
                    anchors.fill: parent
                    anchors.margins: 2

                    Text {
                        anchors.centerIn: parent
                        visible: clipList.count === 0
                        text: root.filterText.trim().length > 0
                            ? "No clipboard entries match \"" + root.filterText.trim() + "\""
                            : (historyModel.starredOnly ? "No pinned entries yet — click ★ on any item" : "Clipboard history is empty")
                        font.family: themeTokens.uiFont
                        font.pixelSize: themeTokens.fs(11)
                        color: themeTokens.textMuted
                    }

                    ListView {
                        id: clipList
                        anchors.fill: parent
                        clip: true
                        model: filteredModel
                        boundsBehavior: Flickable.StopAtBounds
                        QQC2.ScrollBar.vertical: QQC2.ScrollBar { id: cBar; policy: QQC2.ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: clipRow
                            required property var model
                            required property int index
                            readonly property int itemType: model.type || 2
                            readonly property bool isImage: itemType === 4
                            readonly property bool isUrl: itemType === 8
                            readonly property bool isStarred: Boolean(model.starred)
                            readonly property bool isTopActive: index === 0 && !historyModel.starredOnly && root.filterText.trim().length === 0

                            width: clipList.width - (cBar.visible ? cBar.width : 0)
                            height: isImage ? themeTokens.sz(54) : themeTokens.sz(38)
                            color: rowMouse.containsMouse
                                ? themeTokens.accent
                                : (index % 2 === 1 ? themeTokens.viewAlt : "transparent")

                            // Subtle bottom rule between entries
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: rowMouse.containsMouse ? "transparent" : themeTokens.faceAlt
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyItem(clipRow.model.uuid)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 5
                                anchors.topMargin: 3
                                anchors.bottomMargin: 4
                                spacing: 6

                                // Type icon (text / image / URL)
                                Kirigami.Icon {
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    Layout.alignment: Qt.AlignVCenter
                                    source: clipRow.isImage
                                        ? "image-x-generic"
                                        : (clipRow.isUrl ? "text-html" : "text-x-generic")
                                    smooth: false
                                    animated: false
                                }

                                // Content preview: real thumbnail for images, crisp 2-line text otherwise
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    RowLayout {
                                        visible: clipRow.isImage
                                        anchors.fill: parent
                                        spacing: 8

                                        Rectangle {
                                            Layout.preferredWidth: themeTokens.sz(68)
                                            Layout.preferredHeight: themeTokens.sz(44)
                                            color: themeTokens.faceAlt
                                            border.width: 1
                                            border.color: themeTokens.bevelShadow

                                            Image {
                                                anchors.fill: parent
                                                anchors.margins: 1
                                                source: clipRow.isImage ? (clipRow.model.decoration || "") : ""
                                                cache: false
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                var sz = clipRow.model.imageSize;
                                                if (sz && sz.width > 0 && sz.height > 0) {
                                                    return "Image (" + sz.width + "×" + sz.height + ")";
                                                }
                                                return root.previewLine(clipRow.model.display) || "Clipboard Image";
                                            }
                                            font.family: themeTokens.uiFont
                                            font.pixelSize: themeTokens.fs(12)
                                            color: rowMouse.containsMouse ? "#FFFFFF" : themeTokens.text
                                            elide: Text.ElideRight
                                        }
                                    }

                                    ColumnLayout {
                                        visible: !clipRow.isImage
                                        anchors.fill: parent
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            verticalAlignment: Text.AlignVCenter
                                            readonly property string cleanPreview: root.previewLine(clipRow.model.display)
                                            text: cleanPreview.length > 0 ? cleanPreview : "(whitespace)"
                                            font.family: clipRow.isUrl ? themeTokens.monoFont : themeTokens.uiFont
                                            font.pixelSize: themeTokens.fs(11)
                                            font.italic: cleanPreview.length === 0
                                            color: rowMouse.containsMouse
                                                ? "#FFFFFF"
                                                : (cleanPreview.length === 0 ? themeTokens.textMuted : themeTokens.text)
                                            maximumLineCount: 2
                                            wrapMode: Text.WrapAnywhere
                                            elide: Text.ElideRight
                                            lineHeight: 1.15
                                        }
                                    }
                                }

                                // Subtle "NOW" indicator on active top entry
                                BevelBox {
                                    visible: clipRow.isTopActive && !rowMouse.containsMouse
                                    theme: themeTokens
                                    style: "sunken1"
                                    fillColor: themeTokens.faceAlt
                                    Layout.preferredWidth: nowTxt.implicitWidth + 8
                                    Layout.preferredHeight: themeTokens.sz(17)
                                    Layout.alignment: Qt.AlignVCenter

                                    Text {
                                        id: nowTxt
                                        anchors.centerIn: parent
                                        text: "Active"
                                        font.family: themeTokens.uiFont
                                        font.pixelSize: themeTokens.fs(10)
                                        color: themeTokens.textMuted
                                    }
                                }

                                // Pin / Star toggle
                                WinButton {
                                    theme: themeTokens
                                    text: clipRow.isStarred ? "★" : "☆"
                                    active: clipRow.isStarred
                                    textColor: clipRow.isStarred ? themeTokens.warnColor : themeTokens.textMuted
                                    implicitWidth: themeTokens.sz(24)
                                    implicitHeight: themeTokens.sz(20)
                                    fontSize: themeTokens.fs(11)
                                    Layout.alignment: Qt.AlignVCenter
                                    onClicked: clipRow.model.starred = !clipRow.isStarred
                                }

                                // Remove entry
                                WinButton {
                                    theme: themeTokens
                                    text: "×"
                                    implicitWidth: themeTokens.sz(22)
                                    implicitHeight: themeTokens.sz(20)
                                    fontSize: themeTokens.fs(11)
                                    Layout.alignment: Qt.AlignVCenter
                                    onClicked: historyModel.remove(clipRow.model.uuid)
                                }
                            }
                        }
                    }
                }
            }

            // Height-locked sunken Win2000 status bar
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: themeTokens.sz(22)
                Layout.preferredHeight: themeTokens.sz(22)
                Layout.maximumHeight: themeTokens.sz(22)
                spacing: 4

                BevelBox {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    theme: themeTokens
                    style: "sunken1"
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        text: root.statusFlash.length > 0
                            ? root.statusFlash
                            : (historyModel.sourceCount + " items · " + historyModel.starredCount + " pinned · Click to copy")
                        font.family: themeTokens.uiFont
                        font.pixelSize: themeTokens.fs(11)
                        color: root.statusFlash.length > 0 ? themeTokens.okColor : themeTokens.textMuted
                        elide: Text.ElideRight
                    }
                }

                BevelBox {
                    Layout.preferredWidth: modeTxt.implicitWidth + 14
                    Layout.fillHeight: true
                    theme: themeTokens
                    style: "sunken1"
                    Text {
                        id: modeTxt
                        anchors.centerIn: parent
                        text: historyModel.starredOnly ? "Pinned" : "Klipper"
                        font.family: themeTokens.uiFont
                        font.pixelSize: themeTokens.fs(11)
                        color: themeTokens.textMuted
                    }
                }
            }
        }
    }
}
