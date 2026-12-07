import QtQuick
import qs.Commons
import qs.Ui
import "../shared" as Shared

// Links into Wispr Flow for the settings it owns itself.
Column {
    id: root

    signal pageRequested(string path)

    spacing: Style.space(8)

    Shared.Caption {
        width: parent.width
        text: "Toggle recording"
    }

    Shared.SmallButton {
        width: parent.width
        text: "Ctrl+Insert · Change in Wispr Flow"
        leftAlign: true
        onClicked: root.pageRequested("open/Settings/Shortcuts")
    }

    PanelSeparator {}

    PanelSectionHeader {
        text: "Dictionary"
    }

    Shared.SmallButton {
        width: parent.width
        text: "Open Wispr Flow dictionary"
        leftAlign: true
        onClicked: root.pageRequested("open/Dictionary")
    }
}
