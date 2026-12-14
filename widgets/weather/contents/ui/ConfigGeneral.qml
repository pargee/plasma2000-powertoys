import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: cfgPage

    property string cfg_themeMode: "plasma2000"
    property string cfg_units: "imperial"
    property alias cfg_fontScalePct: scaleSpin.value
    property alias cfg_city: cityField.text
    property alias cfg_pollIntervalMin: pollSpin.value

    onCfg_themeModeChanged: {
        var idx = themeCombo.indexOfValue(cfg_themeMode);
        if (idx >= 0 && themeCombo.currentIndex !== idx) themeCombo.currentIndex = idx;
    }
    onCfg_unitsChanged: {
        var idx = unitsCombo.indexOfValue(cfg_units);
        if (idx >= 0 && unitsCombo.currentIndex !== idx) unitsCombo.currentIndex = idx;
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

        QQC2.TextField {
            id: cityField
            Kirigami.FormData.label: "City (blank = auto IP):"
            placeholderText: "e.g. Seattle, Portland, Tokyo"
        }

        QQC2.ComboBox {
            id: unitsCombo
            Kirigami.FormData.label: "Units:"
            textRole: "text"; valueRole: "value"
            model: [
                { text: "Imperial (°F, mph)", value: "imperial" },
                { text: "Metric (°C, km/h)", value: "metric" }
            ]
            Component.onCompleted: {
                var idx = indexOfValue(cfgPage.cfg_units);
                currentIndex = idx >= 0 ? idx : 0;
            }
            onActivated: cfgPage.cfg_units = currentValue
        }

        QQC2.SpinBox { id: scaleSpin; Kirigami.FormData.label: "Text scale (%):"; from: 85; to: 150; stepSize: 5 }
        QQC2.SpinBox { id: pollSpin; Kirigami.FormData.label: "Refresh interval (min):"; from: 5; to: 120; stepSize: 5 }
    }
}
