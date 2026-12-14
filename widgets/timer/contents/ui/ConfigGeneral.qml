import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: cfgPage

    property string cfg_themeMode: "plasma2000"
    property alias cfg_fontScalePct: scaleSpin.value
    property alias cfg_focusMinutes: focusSpin.value
    property alias cfg_shortBreakMinutes: shortSpin.value
    property alias cfg_longBreakMinutes: longSpin.value
    property alias cfg_playChime: chimeCheck.checked
    property alias cfg_sendNotification: notifyCheck.checked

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
        QQC2.SpinBox { id: focusSpin; Kirigami.FormData.label: "Pomodoro focus (min):"; from: 5; to: 90; stepSize: 5 }
        QQC2.SpinBox { id: shortSpin; Kirigami.FormData.label: "Short break (min):"; from: 1; to: 30; stepSize: 1 }
        QQC2.SpinBox { id: longSpin; Kirigami.FormData.label: "Long break (min):"; from: 5; to: 60; stepSize: 5 }

        QQC2.CheckBox { id: chimeCheck; Kirigami.FormData.label: "Alerts:"; text: "Play Plasma2000 workstation completion chime" }
        QQC2.CheckBox { id: notifyCheck; text: "Send KDE desktop notification on completion" }
    }
}
