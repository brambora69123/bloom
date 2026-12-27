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
            text: Qt.formatDateTime(clock.date, Config.s.clock24h ? "HH:mm" : "h:mm AP")
            font.pixelSize: 17
            font.weight: Font.Bold
            font.features: ({ "tnum": 1 })
            wdth: 120
            rond: 100
        }
        Txt {
            text: Qt.formatDateTime(clock.date, "ddd d MMM")
            font.pixelSize: 13
            font.weight: Font.Medium
            color: Theme.fgSurfaceVariant
        }
    }
}
