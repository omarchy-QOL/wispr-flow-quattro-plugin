pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

QtObject {
  id: root

  property string state: "stopped"
  property double transitionDeadline: 0
  property double transitionVisibleUntil: 0
  property bool transitionTargetSeen: false
  property string controlError: ""
  property string bindingError: ""
  property string bindingShortcut: ""
  property string activeShortcut: ""
  property bool bindingRequested: false
  property bool microphoneMode: false
  property string dictationState: "idle"

  signal bindingFinished(string shortcut, bool success)

  readonly property bool transitioning:
    state === "starting" || state === "stopping"
  readonly property int minimumTransitionMs: 1400
  readonly property string tooltip: controlError !== "" ? controlError
    : state === "starting" ? "Wispr Flow is starting"
    : state === "stopping" ? "Wispr Flow is stopping"
    : state === "running" && dictationState === "recording"
      ? "Wispr Flow is listening"
    : state === "running" && dictationState === "transcribing"
      ? "Wispr Flow is processing"
    : state === "running" ? "Wispr Flow is running"
    : "Wispr Flow is stopped"
  readonly property string statusError: "Wispr Flow status is unavailable."
  readonly property string controlScript: localPath(
    Qt.resolvedUrl("wispr_flow_control.sh"))
  readonly property string bindingScript: localPath(
    Qt.resolvedUrl("wispr_flow_bindings.sh"))
  readonly property string dictationStatusScript: localPath(
    Qt.resolvedUrl("wispr_flow_dictation_status.sh"))
  readonly property string bindingOwner: Date.now().toString(36) + "-"
    + Math.random().toString(36).slice(2)

  function localPath(url) {
    var value = String(url)
    if (value.indexOf("file://") === 0) value = value.substring(7)
    return decodeURIComponent(value)
  }

  function refreshStatus() {
    if (root.statusProcess.running) return
    root.statusProcess.running = true
  }

  function acceptDictationState(value) {
    var next = String(value || "").trim()
    if (["idle", "recording", "transcribing"].indexOf(next) !== -1)
      dictationState = next
  }

  function acceptStatus(actual) {
    if (controlError === statusError) controlError = ""
    var becameRunning = actual === "running" && state !== "running"
    var waitingForStart = state === "starting" && actual === "stopped"
    var waitingForStop = state === "stopping" && actual === "running"
    var reachedTarget = state === "starting" && actual === "running"
      || state === "stopping" && actual === "stopped"
    if (reachedTarget) transitionTargetSeen = true
    if (reachedTarget && Date.now() < transitionVisibleUntil) return
    if ((waitingForStart || waitingForStop)
        && !transitionTargetSeen && Date.now() < transitionDeadline) return
    if (waitingForStart) controlError = "Wispr Flow did not start."
    if (waitingForStop) controlError = "Wispr Flow did not stop."

    state = actual
    transitionDeadline = 0
    transitionVisibleUntil = 0
    transitionTargetSeen = false
    if (becameRunning && microphoneMode) {
      root.displayModeTimer.interval = 3500
      root.displayModeTimer.restart()
    }
  }

  function setMicrophoneMode(enabled) {
    var changed = microphoneMode !== enabled
    microphoneMode = enabled
    if (state === "running" && changed) {
      root.displayModeTimer.interval = 100
      root.displayModeTimer.restart()
    }
  }

  function toggleApp() {
    if (transitioning || root.controlProcess.running) return
    var action = state === "running" ? "stop" : "start"
    state = action === "start" ? "starting" : "stopping"
    transitionDeadline = Date.now() + 30000
    transitionVisibleUntil = Date.now() + minimumTransitionMs
    transitionTargetSeen = false
    controlError = ""
    root.controlProcess.command = ["bash", controlScript, action]
    root.controlProcess.running = true
    root.statusTimer.restart()
  }

  function setBinding(shortcut, requested) {
    var value = String(shortcut || "").trim()
    if (value === "") return
    if (root.bindingProcess.running) {
      bindingError = "Another shortcut update is still running."
      if (requested) bindingFinished(value, false)
      return
    }
    bindingShortcut = value
    bindingRequested = requested
    bindingError = ""
    root.bindingProcess.command = [
      "bash", bindingScript, "apply", value, bindingOwner
    ]
    root.bindingProcess.running = true
  }

  function applyBinding(shortcut) {
    setBinding(shortcut, true)
  }

  function configureBinding(shortcut) {
    setBinding(shortcut, false)
  }

  property GlobalShortcut toggleGlobalShortcut: GlobalShortcut {
    appid: "ilyazar.wispr-flow"
    name: "toggle-app"
    description: "Toggle Wispr Flow"
    onPressed: root.toggleApp()
  }

  property Process statusProcess: Process {
    command: ["bash", root.controlScript, "status"]
    onExited: function(exitCode) {
      if (exitCode === 0) root.acceptStatus("running")
      else if (exitCode === 3) root.acceptStatus("stopped")
      else {
        root.controlError = root.statusError
        if (root.transitioning && Date.now() >= root.transitionDeadline) {
          root.state = root.state === "starting" ? "stopped" : "running"
          root.transitionDeadline = 0
          root.transitionVisibleUntil = 0
          root.transitionTargetSeen = false
        }
      }
    }
  }

  property Process dictationStatusProcess: Process {
    command: ["bash", root.dictationStatusScript]
    running: true
    stdout: SplitParser {
      onRead: function(line) { root.acceptDictationState(line) }
    }
    onExited: root.dictationState = "idle"
  }

  property Process controlProcess: Process {
    stderr: StdioCollector {
      id: controlStderr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.transitionDeadline = 0
        root.transitionVisibleUntil = 0
        root.transitionTargetSeen = false
        root.controlError = String(controlStderr.text || "").trim()
          || "Wispr Flow could not be controlled."
        console.warn(root.controlError)
        // The widget hides while stopped, so a failed start is otherwise
        // invisible, e.g. when Wispr Flow is not installed.
        Quickshell.execDetached([
          "notify-send", "-a", "Wispr Flow", "Wispr Flow", root.controlError
        ])
      }
      root.refreshStatus()
    }
  }

  property Process bindingProcess: Process {
    stderr: StdioCollector {
      id: bindingStderr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      var shortcut = root.bindingShortcut
      var requested = root.bindingRequested
      var succeeded = exitCode === 0
      if (succeeded) root.activeShortcut = shortcut
      else root.bindingError = String(bindingStderr.text || "").trim()
        || "Could not apply the Wispr Flow shortcut."
      root.bindingShortcut = ""
      root.bindingRequested = false
      if (requested) root.bindingFinished(shortcut, succeeded)
    }
  }

  property Timer statusTimer: Timer {
    interval: root.transitioning ? 250 : 2000
    running: true
    repeat: true
    onTriggered: root.refreshStatus()
  }

  property Timer rebindTimer: Timer {
    interval: 250
    onTriggered: {
      if (root.bindingProcess.running) restart()
      else if (root.activeShortcut !== "")
        root.configureBinding(root.activeShortcut)
    }
  }

  property Timer displayModeTimer: Timer {
    onTriggered: if (root.state === "running") Quickshell.execDetached([
      "wispr-flow",
      root.microphoneMode
        ? "wispr-flow://flow-bar/hide"
        : "wispr-flow://flow-bar/show"
    ])
  }

  property Connections hyprlandConnection: Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name || "") === "configreloaded"
          && root.activeShortcut !== "")
        root.rebindTimer.restart()
    }
  }

  Component.onCompleted: refreshStatus()
  Component.onDestruction: {
    // `omarchy plugin remove` deletes the checkout before this runs, so no
    // plugin script is left to call. Unbind inline; the owner check keeps a
    // late destruction from dropping a newer instance's binding.
    Quickshell.execDetached(["hyprctl", "eval",
      "local s = rawget(_G, \"__ilyazar_wispr_flow_bindings\")\n"
      + "if type(s) == \"table\" and s.owner == \"" + bindingOwner + "\" then\n"
      + "  if s.handle ~= nil then s.handle:unbind() end\n"
      + "  rawset(_G, \"__ilyazar_wispr_flow_bindings\", nil)\n"
      + "end"])
    // Hand the flow bar back; otherwise removing the plugin in microphone
    // mode leaves Wispr's recording bar hidden.
    if (microphoneMode && state === "running")
      Quickshell.execDetached(["wispr-flow", "wispr-flow://flow-bar/show"])
  }
}
