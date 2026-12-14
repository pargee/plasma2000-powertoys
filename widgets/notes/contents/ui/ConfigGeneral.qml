import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: cfgPage

    property string cfg_themeMode: "plasma2000"
    property string cfg_paperStyle: "sticky"
    property alias cfg_fontScalePct: scaleSpin.value
    property alias cfg_useMonospace: monoCheck.checked
    property alias cfg_renderMarkdown: mdCheck.checked
    property alias cfg_notesDir: dirField.text

    onCfg_themeModeChanged: {
        var idx = themeCombo.indexOfValue(cfg_themeMode);
        if (idx >= 0 && themeCombo.currentIndex !== idx) themeCombo.currentIndex = idx;
    }
    onCfg_paperStyleChanged: {
        var idx = paperCombo.indexOfValue(cfg_paperStyle);
        if (idx >= 0 && paperCombo.currentIndex !== idx) paperCombo.currentIndex = idx;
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

        QQC2.ComboBox {
            id: paperCombo
            Kirigami.FormData.label: "Paper style:"
            textRole: "text"; valueRole: "value"
            model: [
                { text: "Classic Sticky Yellow (#FFFFE1)", value: "sticky" },
                { text: "Win2000 Notepad White (#FFFFFF)", value: "notepad" }
            ]
            Component.onCompleted: {
                var idx = indexOfValue(cfgPage.cfg_paperStyle);
                currentIndex = idx >= 0 ? idx : 0;
            }
            onActivated: cfgPage.cfg_paperStyle = currentValue
        }

        QQC2.SpinBox {
            id: scaleSpin
            Kirigami.FormData.label: "Text scale (%):"
            from: 85; to: 150; stepSize: 5
        }

        QQC2.CheckBox {
            id: monoCheck
            Kirigami.FormData.label: "Editor:"
            text: "Use monospace font (Liberation Mono)"
        }

        QQC2.CheckBox {
            id: mdCheck
            text: "Render Markdown (bullets, headings, checkboxes) when unfocused"
        }

        QQC2.TextField {
            id: dirField
            Kirigami.FormData.label: "Notes folder (optional):"
            placeholderText: "~/.local/share/plasma2000-notes"
        }
    }
}
