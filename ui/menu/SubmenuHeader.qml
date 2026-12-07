import QtQuick
import qs.Commons
import qs.Ui
import "../shared" as Shared

// Back row shown inside a submenu of Wispr Flow's tray menu.
Column {
    id: root

    property string title: ""
    property bool backEnabled: true
    property color foreground
    property string fontFamily

    signal backRequested

    spacing: 0

    Item {
        width: parent.width
        implicitHeight: Style.space(30)

        Rectangle {
            anchors.fill: parent
            radius: Math.max(2, Style.cornerRadius)
            color: backMouse.containsMouse ? Style.hoverFillFor(root.foreground, root.foreground) : "transparent"
        }

        Shared.PlainLabel {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            width: Style.space(22)
            horizontalAlignment: Text.AlignHCenter
            text: "‹"
            color: root.foreground
            font.family: root.fontFamily
        }

        Shared.PlainLabel {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Style.space(28)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(10)
            text: root.title
            color: root.foreground
            font.family: root.fontFamily
            font.bold: true
            elide: Text.ElideRight
        }

        MouseArea {
            id: backMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.backEnabled)
                           root.backRequested()
        }
    }

    PanelSeparator {}
}
