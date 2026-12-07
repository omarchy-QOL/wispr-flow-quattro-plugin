pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

// Scrollable list of tray menu rows for the current menu level.
Flickable {
    id: root

    property var entries: []
    property int selectedIndex: -1
    property color foreground
    property string fontFamily

    readonly property int count: rowRepeater.count
    readonly property real listHeight: rows.implicitHeight

    signal rowHovered(int index)
    signal rowClicked

    function rowAt(index) {
        return rowRepeater.itemAt(index) as TrayMenuRow;
    }

    function scrollToTop() {
        contentY = 0;
    }

    function ensureVisible(index) {
        const row = rowAt(index);
        if (!row)
            return;
        if (row.y < contentY)
            contentY = row.y;
        else if (row.y + row.height > contentY + height)
            contentY = row.y + row.height - height;
    }

    contentWidth: width
    contentHeight: rows.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    interactive: contentHeight > height

    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
    }

    Column {
        id: rows
        width: root.width
        spacing: 0

        Repeater {
            id: rowRepeater
            model: root.entries

            delegate: TrayMenuRow {
                width: rows.width
                selected: root.selectedIndex === index
                foreground: root.foreground
                fontFamily: root.fontFamily
                onHovered: function (rowIndex) {
                    root.rowHovered(rowIndex);
                }
                onClicked: root.rowClicked()
            }
        }
    }
}
