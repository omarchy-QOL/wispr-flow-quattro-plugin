import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Binds the app toggle shortcut in Hyprland and restores it after reloads.
QtObject {
    id: root

    required property string bindingScript

    property string bindingError: ""
    property string bindingShortcut: ""
    property string activeShortcut: ""
    property bool bindingRequested: false

    readonly property string bindingOwner: Date.now().toString(36) + "-" + Math.random().toString(36).slice(2)

    signal bindingFinished(string shortcut, bool success)
    signal toggleRequested

    function setBinding(shortcut, requested) {
        const value = String(shortcut || "").trim();
        if (value === "")
            return;
        if (root.bindingProcess.running) {
            bindingError = "Another shortcut update is still running.";
            if (requested)
                bindingFinished(value, false);
            return;
        }
        bindingShortcut = value;
        bindingRequested = requested;
        bindingError = "";
        root.bindingProcess.command = ["bash", bindingScript, "apply", value, bindingOwner];
        root.bindingProcess.running = true;
    }

    function apply(shortcut) {
        setBinding(shortcut, true);
    }

    function configure(shortcut) {
        setBinding(shortcut, false);
    }

    function finish(exitCode, message) {
        const shortcut = bindingShortcut;
        const requested = bindingRequested;
        const succeeded = exitCode === 0;
        if (succeeded)
            activeShortcut = shortcut;
        else
            bindingError = message || "Could not apply the Wispr Flow shortcut.";
        bindingShortcut = "";
        bindingRequested = false;
        if (requested)
            bindingFinished(shortcut, succeeded);
    }

    property GlobalShortcut toggleShortcut: GlobalShortcut {
        appid: "ilyazar.wispr-flow"
        name: "toggle-app"
        description: "Toggle Wispr Flow"
        onPressed: root.toggleRequested()
    }

    property Process bindingProcess: Process {
        stderr: StdioCollector {
            id: bindingStderr
            waitForEnd: true
        }
        onExited: function (exitCode) {
            root.finish(exitCode, String(bindingStderr.text || "").trim());
        }
    }

    property Timer rebindTimer: Timer {
        interval: 250
        onTriggered: {
            if (root.bindingProcess.running)
                restart();
            else if (root.activeShortcut !== "")
                root.configure(root.activeShortcut);
        }
    }

    property Connections hyprlandConnection: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event && String(event.name || "") === "configreloaded" && root.activeShortcut !== "")
                root.rebindTimer.restart();
        }
    }

    // `omarchy plugin remove` deletes the checkout before this runs, so no
    // plugin script is left to call. Unbind inline; the owner check keeps a
    // late destruction from dropping a newer instance's binding.
    Component.onDestruction: Quickshell.execDetached(["hyprctl", "eval",
                                                      "local s = rawget(_G, \"__ilyazar_wispr_flow_bindings\")\n"
                                                      + "if type(s) == \"table\" and s.owner == \"" + bindingOwner
                                                      + "\" then\n"
                                                      + "  if s.handle ~= nil then s.handle:unbind() end\n"
                                                      + "  rawset(_G, \"__ilyazar_wispr_flow_bindings\", nil)\n"
                                                      + "end"])
}
