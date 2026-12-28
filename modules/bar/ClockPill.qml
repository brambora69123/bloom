import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

Pill {
    id: root

    implicitWidth: row.implicitWidth + 40
    implicitHeight: Theme.pillHeight

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10
        Txt {
            text: I18n.date(clock.date, Config.s.clock24h ? "HH:mm" : "h:mm AP")
            font.pixelSize: 17
            font.weight: Font.Bold
            font.features: ({ "tnum": 1 })
            wdth: 120
            rond: 100
        }
        Txt {
            text: I18n.date(clock.date, I18n.tr("ddd d MMM", "Qt date format of the bar's clock: short weekday, day, short month (e.g. Mon 28 Dec)"))
            font.pixelSize: 13
            font.weight: Font.Medium
            color: Theme.fgSurfaceVariant
        }
    }
}
