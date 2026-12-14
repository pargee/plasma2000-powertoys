import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: cfgPage

    property string cfg_themeMode: "plasma2000"
    property alias cfg_fontScalePct: scaleSpin.value
    property alias cfg_closeOnCopy: closeCheck.checked
    property alias cfg_showPanelSnippet: snippetCheck.checked

    onCfg_themeModeChanged: {
        var idx = themeCombo.indexOfValue(cfg_themeMode);
        if (idx >= 0 && themeCombo.currentIndex !== idx) themeCombo.currentIndex = idx;
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: themeCombo
            Kirigami.FormData.label: "Visual theme:"
            textRole: "text"; valueRole: "value"
            model: [
                { text: "Plasma2000 (Windows 2000 Classic)", value: "plasma2000" },
                { text: "Follow System Plasma Theme", value: "system" }
            ]
            Component.onCompleted: {
                var idx = indexOfValue(cfgPage.cfg_themeMode);
                currentIndex = idx >= 0 ? idx : 0;
            }
            onActivated: cfgPage.cfg_themeMode = currentValue
        }

        QQC2.SpinBox { id: scaleSpin; Kirigami.FormData.label: "Text scale (%):"; from: 85; to: 150; stepSize: 5 }
        QQC2.CheckBox { id: closeCheck; Kirigami.FormData.label: "Popup behavior:"; text: "Close panel popup after copying an entry" }
        QQC2.CheckBox { id: snippetCheck; Kirigami.FormData.label: "Taskbar readout:"; text: "Show short snippet of current clipboard item in panel" }
    }
}
