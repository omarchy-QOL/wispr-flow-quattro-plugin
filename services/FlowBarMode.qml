import QtQuick
import Quickshell

// Hides Wispr Flow's floating recording bar while microphone mode is on.
QtObject {
    id: root

    required property bool appRunning

    property bool microphoneMode: false

    function showFlowBar(show) {
        Quickshell.execDetached(["wispr-flow", show ? "wispr-flow://flow-bar/show" : "wispr-flow://flow-bar/hide"]);
    }

    function setMicrophoneMode(enabled) {
        const changed = microphoneMode !== enabled;
        microphoneMode = enabled;
        if (appRunning && changed)
            schedule(100);
    }

    // Wispr Flow shows its bar again on start, so reapply the mode after it.
    function appStarted() {
        if (microphoneMode)
            schedule(3500);
    }

    function schedule(delay) {
        root.applyTimer.interval = delay;
        root.applyTimer.restart();
    }

    property Timer applyTimer: Timer {
        onTriggered: if (root.appRunning)
                         root.showFlowBar(!root.microphoneMode)
    }

    // Hand the flow bar back; otherwise removing the plugin in microphone
    // mode leaves Wispr's recording bar hidden.
    Component.onDestruction: if (microphoneMode && appRunning)
                                 showFlowBar(true)
}
