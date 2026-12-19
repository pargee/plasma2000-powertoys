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

    property string activeSheet: "scratch"
    property string noteText: ""
    property string filePath: ""
    property string saveState: "Saved"
    property bool stickyMode: (Plasmoid.configuration.paperStyle || "sticky") === "sticky"
    property bool editing: false
    property bool _suppressSave: false

    readonly property bool renderMarkdownEnabled: Plasmoid.configuration.renderMarkdown !== false

    readonly property string scriptPath: {
        var u = Qt.resolvedUrl("../scripts/notes_io.py").toString();
        return u.indexOf("file://") === 0 ? u.slice(7) : u;
    }

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'";
    }

    function escapeHtml(s) {
        return String(s)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;");
    }

    function formatInline(raw) {
        var s = escapeHtml(raw);
        // Inline `code`
        var codeBg = root.stickyMode ? "#EFEBC0" : "#ECE9E2";
        s = s.replace(/`([^`]+)`/g, "<span style='font-family:" + themeTokens.monoFont + ";background-color:" + codeBg + ";'>&nbsp;$1&nbsp;</span>");
        // **bold** and __bold__
        s = s.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>");
        s = s.replace(/__([^_]+)__/g, "<b>$1</b>");
        // *italic*
        s = s.replace(/(^|[^*])\*([^*]+)\*/g, "$1<i>$2</i>");
        // ~~strikethrough~~
        s = s.replace(/~~([^~]+)~~/g, "<s>$1</s>");
        return s;
    }

    // Lightweight Win2000-styled Markdown -> RichText renderer with clickable checkboxes!
    function renderMarkdownHtml(src) {
        if (!src || src.trim().length === 0) return "";
        var lines = src.replace(/\r\n/g, "\n").split("\n");
        var out = [];
        var accentHex = themeTokens.accent.toString();
        var mutedHex = themeTokens.textMuted.toString();
        var textHex = themeTokens.text.toString();
        var inCode = false;

        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];

            if (/^\s*```/.test(line)) {
                inCode = !inCode;
                continue;
            }
            if (inCode) {
                var blkBg = root.stickyMode ? "#EFEBC0" : "#ECE9E2";
                out.push("<div style='font-family:" + themeTokens.monoFont + ";background-color:" + blkBg + ";margin:1px 0;'>&nbsp;" + escapeHtml(line) + "</div>");
                continue;
            }

            // Horizontal rule
            if (/^\s*([-*_]){3,}\s*$/.test(line)) {
                out.push("<hr style='border:none;border-top:1px solid #808080;margin:4px 0;'/>");
                continue;
            }

            // Headings (# / ## / ###)
            var hMatch = line.match(/^(#{1,3})\s+(.*)$/);
            if (hMatch) {
                var lvl = hMatch[1].length;
                var hSize = lvl === 1 ? themeTokens.fs(15) : (lvl === 2 ? themeTokens.fs(13) : themeTokens.fs(12));
                out.push("<div style='font-size:" + hSize + "px;font-weight:bold;color:" + accentHex + ";margin:4px 0 2px 0;'>" + formatInline(hMatch[2]) + "</div>");
                continue;
            }

            // Interactive Checkboxes: - [ ] task / - [x] done
            var cbMatch = line.match(/^(\s*)[-*+]\s+\[([ xX])\]\s+(.*)$/);
            if (cbMatch) {
                var indentPx = Math.min(36, Math.floor(cbMatch[1].length / 2) * 12);
                var checked = cbMatch[2].toLowerCase() === "x";
                var glyph = checked ? "☑" : "☐";
                var body = checked
                    ? ("<span style='color:" + mutedHex + ";text-decoration:line-through;'>" + formatInline(cbMatch[3]) + "</span>")
                    : formatInline(cbMatch[3]);
                out.push("<div style='margin:2px 0 2px " + indentPx + "px;'><a href='toggle:" + i + "' style='text-decoration:none;color:" + (checked ? mutedHex : accentHex) + ";font-weight:bold;'>" + glyph + "</a>&nbsp;&nbsp;" + body + "</div>");
                continue;
            }

            // Unordered bullets: - item / * item / + item
            var bMatch = line.match(/^(\s*)[-*+]\s+(.*)$/);
            if (bMatch) {
                var bIndent = 6 + Math.min(36, Math.floor(bMatch[1].length / 2) * 12);
                out.push("<div style='margin:2px 0 2px " + bIndent + "px;'><span style='color:" + accentHex + ";'>•</span>&nbsp;&nbsp;" + formatInline(bMatch[2]) + "</div>");
                continue;
            }

            // Numbered list: 1. item
            var nMatch = line.match(/^(\s*)(\d+)\.\s+(.*)$/);
            if (nMatch) {
                var nIndent = 6 + Math.min(36, Math.floor(nMatch[1].length / 2) * 12);
                out.push("<div style='margin:2px 0 2px " + nIndent + "px;'><span style='color:" + accentHex + ";font-weight:bold;'>" + nMatch[2] + ".</span>&nbsp;" + formatInline(nMatch[3]) + "</div>");
                continue;
            }

            // Blockquote: > quote
            var qMatch = line.match(/^\s*>\s?(.*)$/);
            if (qMatch) {
                out.push("<div style='margin:2px 0 2px 8px;color:" + mutedHex + ";font-style:italic;'>│ " + formatInline(qMatch[1]) + "</div>");
                continue;
            }

            // Blank line -> clean spacer
            if (line.trim().length === 0) {
                out.push("<div style='height:6px;'></div>");
                continue;
            }

            // Plain paragraph line
            out.push("<div style='margin:1px 0;color:" + textHex + ";'>" + formatInline(line) + "</div>");
        }
        return out.join("");
    }

    function toggleCheckboxLine(lineIdx) {
        var lines = (noteText || "").replace(/\r\n/g, "\n").split("\n");
        if (lineIdx < 0 || lineIdx >= lines.length) return;
        var l = lines[lineIdx];
        if (/^(\s*[-*+]\s+\[) (\]\s+.*)$/.test(l)) {
            lines[lineIdx] = l.replace(/^(\s*[-*+]\s+\[) (\]\s+.*)$/, "$1x$2");
        } else if (/^(\s*[-*+]\s+\[)[xX](\]\s+.*)$/.test(l)) {
            lines[lineIdx] = l.replace(/^(\s*[-*+]\s+\[)[xX](\]\s+.*)$/, "$1 $2");
        } else {
            return;
        }
        _suppressSave = true;
        noteText = lines.join("\n");
        _suppressSave = false;
        saveSheetNow();
    }

    function loadSheet(sheet) {
        activeSheet = sheet;
        saveState = "Loading...";
        var dir = Plasmoid.configuration.notesDir || "";
        var cmd = "timeout -k 2 10 python3 " + shellQuote(scriptPath) + " read " + shellQuote(sheet) + " " + shellQuote(dir);
        if (readSource.connectedSources.indexOf(cmd) === -1) readSource.connectSource(cmd);
    }

    function saveSheetNow() {
        saveState = "Saving...";
        var dir = Plasmoid.configuration.notesDir || "";
        var b64 = Qt.btoa(unescape(encodeURIComponent(noteText)));
        var cmd = "timeout -k 2 10 python3 " + shellQuote(scriptPath) + " write " + shellQuote(activeSheet) + " " + shellQuote(dir) + " " + shellQuote(b64);
        if (writeSource.connectedSources.indexOf(cmd) === -1) writeSource.connectSource(cmd);
    }

    Timer {
        id: saveDebounce
        interval: 850
        repeat: false
        onTriggered: root.saveSheetNow()
    }

    Plasma5Support.DataSource {
        id: readSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName);
            var out = (data["stdout"] || "").trim();
            if (!out) return;
            try {
                var res = JSON.parse(out);
                if (res.ok && res.sheet === root.activeSheet) {
                    root._suppressSave = true;
                    root.noteText = res.text || "";
                    root.filePath = res.path || "";
                    root._suppressSave = false;
                    root.saveState = "Saved";
                }
            } catch (e) {}
        }
    }

    Plasma5Support.DataSource {
        id: writeSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName);
            var out = (data["stdout"] || "").trim();
            try {
                var res = JSON.parse(out);
                root.saveState = res.ok ? "Saved" : "Save error";
                if (res.path) root.filePath = res.path;
            } catch (e) {
                root.saveState = "Saved";
            }
        }
    }

    Component.onCompleted: {
        toolTipMainText = "Plasma2000 Notepad";
        toolTipSubText = "Markdown scratchpad with live preview";
        loadSheet("scratch");
    }

    compactRepresentation: Item {
        Layout.fillHeight: true
        Layout.minimumWidth: nRow.implicitWidth + 12
        Layout.preferredWidth: nRow.implicitWidth + 12
        Layout.maximumWidth: nRow.implicitWidth + 12

        BevelBox {
            visible: nMouse.containsMouse || nMouse.pressed || root.expanded
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            theme: themeTokens
            style: (nMouse.pressed || root.expanded) ? "sunken1" : "raised1"
            fillColor: (nMouse.pressed || root.expanded)
                ? themeTokens.facePressed
                : themeTokens.faceHover
        }

        RowLayout {
            id: nRow
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: (nMouse.pressed || root.expanded) ? 1 : 0
            anchors.verticalCenterOffset: (nMouse.pressed || root.expanded) ? 1 : 0
            spacing: 4

            Kirigami.Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: "accessories-text-editor"
                smooth: false
                animated: false
            }

            Text {
                text: "Notes"
                font.family: themeTokens.uiFont
                font.pixelSize: 11
                color: themeTokens.text
            }
        }

        MouseArea {
            id: nMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        id: fullRep
        implicitWidth: themeTokens.standardWidth
        implicitHeight: themeTokens.sz(290)
        Layout.minimumWidth: 340
        Layout.preferredWidth: themeTokens.standardWidth
        Layout.minimumHeight: 200
        Layout.preferredHeight: themeTokens.sz(290)

        readonly property bool showRendered: root.renderMarkdownEnabled
            && !root.editing
            && root.noteText.trim().length > 0

        function enterEditMode() {
            root.editing = true;
            Qt.callLater(function() {
                editor.forceActiveFocus();
                editor.cursorPosition = editor.text.length;
            });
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
                title: "Notepad — " + root.activeSheet + ".md"
                iconName: "accessories-text-editor"
                actionText: root.stickyMode ? "White" : "Sticky"
                onActionClicked: root.stickyMode = !root.stickyMode
            }

            // Win2000 Property-Sheet Tabs + Edit/Preview + Reload
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: themeTokens.sz(22)
                Layout.preferredHeight: themeTokens.sz(22)
                Layout.maximumHeight: themeTokens.sz(22)
                spacing: 3

                Repeater {
                    model: [
                        { id: "scratch", label: "Scratch" },
                        { id: "todo", label: "Todo" },
                        { id: "snippets", label: "Snippets" }
                    ]
                    delegate: WinButton {
                        required property var modelData
                        theme: themeTokens
                        text: modelData.label
                        active: root.activeSheet === modelData.id
                        implicitHeight: themeTokens.sz(20)
                        fontSize: themeTokens.fs(11)
                        onClicked: {
                            if (saveDebounce.running) {
                                saveDebounce.stop();
                                root.saveSheetNow();
                            }
                            root.editing = false;
                            root.loadSheet(modelData.id);
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                WinButton {
                    visible: root.renderMarkdownEnabled && root.noteText.trim().length > 0
                    theme: themeTokens
                    text: root.editing ? "Done" : "Edit"
                    implicitWidth: themeTokens.sz(44)
                    implicitHeight: themeTokens.sz(20)
                    fontSize: themeTokens.fs(11)
                    onClicked: {
                        if (root.editing) {
                            if (saveDebounce.running) {
                                saveDebounce.stop();
                                root.saveSheetNow();
                            }
                            editor.focus = false;
                            root.editing = false;
                        } else {
                            fullRep.enterEditMode();
                        }
                    }
                }

                WinButton {
                    theme: themeTokens
                    text: "↻"
                    implicitWidth: themeTokens.sz(26)
                    implicitHeight: themeTokens.sz(20)
                    onClicked: root.loadSheet(root.activeSheet)
                }
            }

            // Sunken Win2000 Notepad / Sticky Yellow Surface:
            // - Renders Markdown cleanly when unfocused (with clickable checkboxes!)
            // - Switches to raw TextArea when clicked / focused
            BevelBox {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 140
                theme: themeTokens
                style: "sunken2"
                fillColor: root.stickyMode ? themeTokens.stickyBg : themeTokens.viewBg

                // 1. Rendered Markdown Preview (active whenever unfocused & non-empty)
                QQC2.ScrollView {
                    id: previewScroll
                    visible: fullRep.showRendered
                    anchors.fill: parent
                    anchors.margins: 4
                    contentWidth: availableWidth
                    clip: true
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    Item {
                        width: previewScroll.availableWidth
                        height: Math.max(previewScroll.availableHeight, previewTxt.implicitHeight + 8)

                        // Clicking empty space below text enters edit mode
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.IBeamCursor
                            onClicked: fullRep.enterEditMode()
                        }

                        Text {
                            id: previewTxt
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 4
                            textFormat: Text.RichText
                            wrapMode: Text.WordWrap
                            color: themeTokens.text
                            font.family: themeTokens.uiFont
                            font.pixelSize: themeTokens.fs(12)
                            text: root.renderMarkdownHtml(root.noteText)

                            onLinkActivated: function(link) {
                                if (link.indexOf("toggle:") === 0) {
                                    var idx = parseInt(link.slice(7), 10);
                                    if (!isNaN(idx)) root.toggleCheckboxLine(idx);
                                }
                            }

                            // Clicking non-checkbox text enters edit mode cleanly
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                cursorShape: previewTxt.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor
                                onPressed: function(ev) {
                                    if (previewTxt.hoveredLink) {
                                        ev.accepted = false; // let Text handle onLinkActivated!
                                    }
                                }
                                onClicked: function(ev) {
                                    if (!previewTxt.hoveredLink) {
                                        fullRep.enterEditMode();
                                    }
                                }
                            }
                        }
                    }
                }

                // 2. Raw Markdown TextArea (active while editing or when empty)
                QQC2.ScrollView {
                    id: noteScroll
                    visible: !fullRep.showRendered
                    anchors.fill: parent
                    anchors.margins: 3
                    contentWidth: availableWidth
                    clip: true
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    QQC2.TextArea {
                        id: editor
                        height: Math.max(noteScroll.availableHeight, implicitHeight)
                        text: root.noteText
                        wrapMode: TextEdit.Wrap
                        color: themeTokens.text
                        selectionColor: themeTokens.accent
                        selectedTextColor: "#FFFFFF"
                        font.family: Plasmoid.configuration.useMonospace !== false ? themeTokens.monoFont : themeTokens.uiFont
                        font.pixelSize: themeTokens.fs(12)
                        background: null
                        placeholderText: "Click and type Markdown (- bullets, - [ ] tasks, # headings)..."
                        placeholderTextColor: themeTokens.textDisabled

                        onActiveFocusChanged: {
                            if (activeFocus) {
                                root.editing = true;
                            } else {
                                if (saveDebounce.running) {
                                    saveDebounce.stop();
                                    root.saveSheetNow();
                                }
                                root.editing = false;
                            }
                        }

                        onTextChanged: {
                            if (root._suppressSave) return;
                            if (text !== root.noteText) {
                                root.noteText = text;
                                root.saveState = "Modified";
                                saveDebounce.restart();
                            }
                        }
                    }
                }
            }

            // Sunken Win2000 Status Bar
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: themeTokens.sz(22)
                Layout.preferredHeight: themeTokens.sz(22)
                Layout.maximumHeight: themeTokens.sz(22)
                spacing: 3

                BevelBox {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    theme: themeTokens
                    style: "sunken1"
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left; anchors.leftMargin: 5
                        anchors.right: parent.right; anchors.rightMargin: 4
                        elide: Text.ElideMiddle
                        text: root.saveState + (fullRep.showRendered ? " · Markdown (click to edit)" : (root.filePath ? (" · " + root.filePath.replace(/^\/home\/[^\/]+/, "~")) : ""))
                        font.family: themeTokens.uiFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                    }
                }

                BevelBox {
                    Layout.preferredWidth: statTxt.implicitWidth + 10
                    Layout.fillHeight: true
                    theme: themeTokens
                    style: "sunken1"
                    Text {
                        id: statTxt
                        anchors.centerIn: parent
                        text: (root.noteText ? root.noteText.split("\n").length : 0) + " ln · " + root.noteText.length + " ch"
                        font.family: themeTokens.monoFont; font.pixelSize: themeTokens.fs(11); color: themeTokens.textMuted
                    }
                }
            }
        }
    }
}
