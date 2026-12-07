import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../shared" as Shared

// Field and buttons for the shortcut that starts or stops Wispr Flow.
Column {
    id: root

    property string defaultShortcut: ""
    property bool applying: false
    property string errorText: ""
    property alias text: field.text
    readonly property bool fieldFocused: field.activeFocus

    signal applyRequested(string shortcut)
    signal resetRequested
    signal closeRequested
    signal edited

    function focusField() {
        field.forceActiveFocus();
    }

    spacing: Style.space(8)

    Shared.Caption {
        width: parent.width
        text: "Start or stop Wispr Flow"
    }

    TextField {
        id: field
        width: parent.width
        placeholderText: root.defaultShortcut
        onTextChanged: root.edited()
        onAccepted: root.applyRequested(text)
        Keys.onEscapePressed: root.closeRequested()
    }

    Row {
        spacing: Style.space(6)

        Shared.SmallButton {
            text: "Apply"
            enabled: !root.applying && field.text.trim() !== ""
            onClicked: root.applyRequested(field.text)
        }

        Shared.SmallButton {
            text: "Reset"
            enabled: !root.applying
            onClicked: root.resetRequested()
        }

        Shared.SmallButton {
            text: "?"
            tooltipText: "Use one main key, optionally with Ctrl, Alt, Shift, or Super."
                         + "\nExamples: Ctrl+Shift+Insert, Super+F12, Alt+Space."
                         + "\nA modifier alone, such as Ctrl, is not valid."
            fontSize: Style.font.caption
            horizontalPadding: Style.space(5)
        }
    }

    Shared.PlainLabel {
        visible: root.errorText !== ""
        width: parent.width
        text: root.errorText
        color: Commons.Color.urgent
        font.pixelSize: Style.font.caption
        wrapMode: Text.WordWrap
    }
}
