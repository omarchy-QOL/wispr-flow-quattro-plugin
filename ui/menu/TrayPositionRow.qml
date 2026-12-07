import QtQuick
import qs.Commons
import qs.Ui
import "../shared" as Shared

// Moves the control between the center clock and the tray area.
Column {
    id: root

    property bool trayPosition: false
    property color foreground
    property string fontFamily

    signal positionRequested(bool moveToTray)

    spacing: 0

    Item {
        width: parent.width
        implicitHeight: Style.space(34)

        PanelSectionHeader {
            text: "Tray position"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(5)

            Shared.PlainLabel {
                anchors.verticalCenter: parent.verticalCenter
                text: root.trayPosition ? "Center" : "Tray"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
            }

            ToggleSwitch {
                id: positionSwitch
                anchors.verticalCenter: parent.verticalCenter
                checked: root.trayPosition
                onToggled: root.positionRequested(!checked)

                PanelToolTip {
                    visible: positionSwitch.containsMouse
                    text: root.trayPosition ? "Move the purple dot back beside the center clock" :
                                              "Move the purple dot beside the tray icons"
                }
            }
        }
    }

    PanelSeparator {}
}
