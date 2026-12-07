import QtQuick
import Quickshell
import Quickshell.Io

// Starts, stops and polls the Wispr Flow app through the control script.
QtObject {
    id: root

    required property string controlScript

    property string state: "stopped"
    property string controlError: ""
    property double transitionDeadline: 0
    property double transitionVisibleUntil: 0
    property bool transitionTargetSeen: false

    readonly property bool transitioning: state === "starting" || state === "stopping"
    readonly property int minimumTransitionMs: 1400
    readonly property string statusError: "Wispr Flow status is unavailable."

    signal becameRunning

    function refreshStatus() {
        if (!root.statusProcess.running)
            root.statusProcess.running = true;
    }

    function resetTransition() {
        transitionDeadline = 0;
        transitionVisibleUntil = 0;
        transitionTargetSeen = false;
    }

    function acceptStatus(actual) {
        if (controlError === statusError)
            controlError = "";
        const becameRunning = actual === "running" && state !== "running";
        const waitingForStart = state === "starting" && actual === "stopped";
        const waitingForStop = state === "stopping" && actual === "running";
        const reachedTarget = state === "starting" && actual === "running" || state === "stopping" && actual
              === "stopped";
        if (reachedTarget)
            transitionTargetSeen = true;
        if (reachedTarget && Date.now() < transitionVisibleUntil)
            return;
        if ((waitingForStart || waitingForStop) && !transitionTargetSeen && Date.now() < transitionDeadline)
            return;
        if (waitingForStart)
            controlError = "Wispr Flow did not start.";
        if (waitingForStop)
            controlError = "Wispr Flow did not stop.";

        state = actual;
        resetTransition();
        if (becameRunning)
            root.becameRunning();
    }

    function toggleApp() {
        if (transitioning || root.controlProcess.running)
            return;
        const action = state === "running" ? "stop" : "start";
        state = action === "start" ? "starting" : "stopping";
        transitionDeadline = Date.now() + 30000;
        transitionVisibleUntil = Date.now() + minimumTransitionMs;
        transitionTargetSeen = false;
        controlError = "";
        root.controlProcess.command = ["bash", controlScript, action];
        root.controlProcess.running = true;
        root.statusTimer.restart();
    }

    function statusFailed() {
        controlError = statusError;
        if (!transitioning || Date.now() < transitionDeadline)
            return;
        state = state === "starting" ? "stopped" : "running";
        resetTransition();
    }

    function controlFailed(message) {
        resetTransition();
        controlError = message || "Wispr Flow could not be controlled.";
        console.warn(controlError);
        // The widget hides while stopped, so a failed start is otherwise
        // invisible, e.g. when Wispr Flow is not installed.
        Quickshell.execDetached(["omarchy-notification-send", "Wispr Flow", controlError]);
    }

    property Process statusProcess: Process {
        command: ["bash", root.controlScript, "status"]
        onExited: function (exitCode) {
            if (exitCode === 0)
                root.acceptStatus("running");
            else if (exitCode === 3)
                root.acceptStatus("stopped");
            else
                root.statusFailed();
        }
    }

    property Process controlProcess: Process {
        stderr: StdioCollector {
            id: controlStderr
            waitForEnd: true
        }
        onExited: function (exitCode) {
            if (exitCode !== 0)
                root.controlFailed(String(controlStderr.text || "").trim());
            root.refreshStatus();
        }
    }

    property Timer statusTimer: Timer {
        interval: root.transitioning ? 250 : 2000
        running: true
        repeat: true
        onTriggered: root.refreshStatus()
    }

    Component.onCompleted: refreshStatus()
}
