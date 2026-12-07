import QtQuick
import qs.Commons
import qs.Ui

// "Key Bindings" heading with the microphone/widget display switch.
Item {
    id: root

    property bool microphoneMode: false

    signal modeRequested(bool microphone)

    implicitHeight: Math.max(heading.implicitHeight, modeRow.implicitHeight)

    PanelSectionHeader {
        id: heading
        text: "Key Bindings"
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
    }

    Row {
        id: modeRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(5)

        PanelSectionHeader {
            id: modeLabel
            text: root.microphoneMode ? "Wispr Flow widget" : "Microphone"
            anchors.verticalCenter: parent.verticalCenter
        }

        ToggleSwitch {
            id: modeSwitch
            anchors.verticalCenter: modeLabel.verticalCenter
            anchors.verticalCenterOffset: Math.round(modeLabel.topPadding / 2)
            trackHeight: Math.round(modeLabel.font.pixelSize * 1.2)
            cursorPad: Style.space(3)
            checked: root.microphoneMode
            onToggled: root.modeRequested(!checked)

            PanelToolTip {
                visible: modeSwitch.containsMouse
                text: root.microphoneMode ? "Switch to the horizontal Wispr Flow widget" :
                                            "Switch to the purple microphone indicator"
            }
        }
    }
}
