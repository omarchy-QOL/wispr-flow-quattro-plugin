import QtQuick
import qs.Commons
import qs.Ui

// Left-click panel: display mode, app shortcut and links into Wispr Flow.
// It owns the shortcut edit flow and reports a saved shortcut upward.
KeyboardPanel {
    id: root

    property var wispr: null
    property bool microphoneMode: false
    property string currentShortcut: ""
    property string defaultShortcut: ""
    property bool applying: false
    property string pendingShortcut: ""
    property string errorText: ""

    signal modeRequested(bool microphone)
    signal shortcutSaved(string shortcut)
    signal pageRequested(string path)
    signal tabRequested(int direction)

    function applyShortcut(value) {
        if (applying)
            return;
        const next = String(value || "").trim();
        if (next === "") {
            errorText = "Enter a shortcut.";
            editor.focusField();
            return;
        }
        if (!wispr || typeof wispr.applyBinding !== "function")
            return;
        pendingShortcut = next;
        errorText = "";
        applying = true;
        wispr.applyBinding(next);
    }

    function resetShortcut() {
        editor.text = defaultShortcut;
        applyShortcut(defaultShortcut);
    }

    focusTarget: keyCatcher
    contentWidth: fittedContentWidth(Style.space(320))
    contentHeight: fittedContentHeight(panelContent.implicitHeight)

    onOpenChanged: if (open) {
                       editor.text = currentShortcut;
                       errorText = "";
                       Qt.callLater(keyCatcher.forceActiveFocus);
                   }

    property Connections bindingResults: Connections {
        target: root.wispr
        function onBindingFinished(shortcut, success) {
            if (!root.applying || shortcut !== root.pendingShortcut)
                return;
            root.applying = false;
            if (success) {
                root.shortcutSaved(shortcut);
            } else {
                root.errorText = root.wispr.bindingError;
                editor.focusField();
            }
        }
    }

    PanelKeyCatcher {
        id: keyCatcher
        anchors.fill: parent
        blocked: editor.fieldFocused
        onCloseRequested: root.close()
        onTabRequested: function (direction) {
            root.tabRequested(direction);
        }

        Column {
            id: panelContent
            width: parent.width
            spacing: Style.space(8)

            DisplayModeHeader {
                width: parent.width
                microphoneMode: root.microphoneMode
                onModeRequested: function (microphone) {
                    root.modeRequested(microphone);
                }
            }

            ShortcutEditor {
                id: editor
                width: parent.width
                defaultShortcut: root.defaultShortcut
                applying: root.applying
                errorText: root.errorText
                onApplyRequested: function (shortcut) {
                    root.applyShortcut(shortcut);
                }
                onResetRequested: root.resetShortcut()
                onCloseRequested: root.close()
                onEdited: root.errorText = ""
            }

            FlowLinks {
                width: parent.width
                onPageRequested: function (path) {
                    root.pageRequested(path);
                }
            }
        }
    }
}
