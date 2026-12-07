pragma ComponentBehavior: Bound

import QtQuick
import "services" as Services

// Composes the plugin services behind the API the bar widget uses.
QtObject {
    id: root

    readonly property string state: root.app.state
    readonly property string dictationState: root.dictation.dictationState
    readonly property string controlError: root.app.controlError
    readonly property string bindingError: root.binding.bindingError
    readonly property string tooltip: {
        if (controlError !== "")
            return controlError;
        if (state === "starting")
            return "Wispr Flow is starting";
        if (state === "stopping")
            return "Wispr Flow is stopping";
        if (state !== "running")
            return "Wispr Flow is stopped";
        if (dictationState === "recording")
            return "Wispr Flow is listening";
        if (dictationState === "transcribing")
            return "Wispr Flow is processing";
        return "Wispr Flow is running";
    }

    signal bindingFinished(string shortcut, bool success)

    function scriptPath(name) {
        const value = String(Qt.resolvedUrl("scripts/" + name));
        return decodeURIComponent(value.startsWith("file://") ? value.substring(7) : value);
    }

    function toggleApp() {
        root.app.toggleApp();
    }

    function applyBinding(shortcut) {
        root.binding.apply(shortcut);
    }

    function configureBinding(shortcut) {
        root.binding.configure(shortcut);
    }

    function setMicrophoneMode(enabled) {
        root.flowBar.setMicrophoneMode(enabled);
    }

    property Services.AppControl app: Services.AppControl {
        controlScript: root.scriptPath("wispr_flow_control.sh")
        onBecameRunning: root.flowBar.appStarted()
    }

    property Services.DictationStatus dictation: Services.DictationStatus {
        statusScript: root.scriptPath("wispr_flow_dictation_status.sh")
    }

    property Services.FlowBarMode flowBar: Services.FlowBarMode {
        appRunning: root.app.state === "running"
    }

    property Services.ShortcutBinding binding: Services.ShortcutBinding {
        bindingScript: root.scriptPath("wispr_flow_bindings.sh")
        onToggleRequested: root.app.toggleApp()
        onBindingFinished: function (shortcut, success) {
            root.bindingFinished(shortcut, success);
        }
    }
}
