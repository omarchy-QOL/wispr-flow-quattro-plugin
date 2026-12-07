pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../shared" as Shared

// One entry of Wispr Flow's tray menu: separator, check or radio, icon,
// label and a submenu arrow.
Item {
    id: root

    required property var modelData
    required property int index

    property bool selected: false
    property color foreground
    property string fontFamily

    readonly property string rowText: String(modelData.text || "")
    readonly property bool entrySeparator: modelData.isSeparator
    readonly property bool entryEnabled: modelData.enabled
    readonly property bool entryHasChildren: modelData.hasChildren

    signal hovered(int index)
    signal clicked

    implicitHeight: entrySeparator ? Style.space(11) : Style.space(30)
    opacity: entryEnabled ? 1.0 : 0.45

    Rectangle {
        visible: root.entrySeparator
        anchors.left: parent.left
        anchors.leftMargin: Style.space(10)
        anchors.right: parent.right
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        height: 1
        color: Commons.Color.popups.border
        opacity: 0.45
    }

    Rectangle {
        visible: !root.entrySeparator
        anchors.fill: parent
        radius: Math.max(2, Style.cornerRadius)
        color: root.selected && root.entryEnabled ? Style.hoverFillFor(root.foreground, root.foreground) : "transparent"
    }

    Shared.PlainLabel {
        visible: !root.entrySeparator && root.modelData.buttonType !== QsMenuButtonType.None
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        width: Style.space(22)
        horizontalAlignment: Text.AlignHCenter
        text: root.modelData.checkState !== Qt.Checked ? "" : root.modelData.buttonType === QsMenuButtonType.RadioButton
                                                         ? "" : ""
        color: root.foreground
        font.family: root.fontFamily
    }

    Image {
        id: icon
        visible: !root.entrySeparator && String(root.modelData.icon || "") !== ""
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: Style.space(24)
        width: Style.space(16)
        height: Style.space(16)
        fillMode: Image.PreserveAspectFit
        sourceSize.width: width * Screen.devicePixelRatio
        sourceSize.height: height * Screen.devicePixelRatio
        source: root.modelData.icon
    }

    Shared.PlainLabel {
        visible: !root.entrySeparator
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: icon.visible ? Style.space(46) : Style.space(28)
        anchors.right: submenuArrow.left
        anchors.rightMargin: Style.space(8)
        text: root.rowText
        color: root.foreground
        font.family: root.fontFamily
        elide: Text.ElideRight
    }

    Shared.PlainLabel {
        id: submenuArrow
        visible: !root.entrySeparator && root.entryHasChildren
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: Style.space(10)
        text: "›"
        color: root.foreground
        font.family: root.fontFamily
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        enabled: !root.entrySeparator && root.entryEnabled
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onEntered: root.hovered(root.index)
        onClicked: root.clicked()
    }
}
