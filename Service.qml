import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

QtObject {
  id: root

  property string state: "stopped"
  property double transitionDeadline: 0
  property string controlError: ""
  property string bindingError: ""
  property string bindingShortcut: ""
  property string activeShortcut: ""
  property bool bindingRequested: false

  signal bindingFinished(string shortcut, bool success)

  readonly property bool transitioning:
    state === "starting" || state === "stopping"
  readonly property string tooltip: controlError !== "" ? controlError
    : state === "starting" ? "Wispr Flow is starting"
    : state === "stopping" ? "Wispr Flow is stopping"
    : state === "running" ? "Wispr Flow is running"
    : "Wispr Flow is stopped"
  readonly property string controlScript: localPath(
    Qt.resolvedUrl("wispr_flow_control.sh"))
  readonly property string bindingScript: localPath(
    Qt.resolvedUrl("wispr_flow_bindings.sh"))
  readonly property string bindingOwner: Date.now().toString(36) + "-"
    + Math.random().toString(36).slice(2)

  function localPath(url) {
    var value = String(url)
    if (value.indexOf("file://") === 0) value = value.substring(7)
    return decodeURIComponent(value)
  }

  function refreshStatus() {
    if (statusProcess.running) return
    statusProcess.running = true
  }

  function acceptStatus(value) {
    var actual = String(value || "").trim()
    if (["running", "stopped"].indexOf(actual) < 0) return

    var waitingForStart = state === "starting" && actual === "stopped"
    var waitingForStop = state === "stopping" && actual === "running"
    if ((waitingForStart || waitingForStop)
        && Date.now() < transitionDeadline) return
    if (waitingForStart) controlError = "Wispr Flow did not start."
    if (waitingForStop) controlError = "Wispr Flow did not stop."

    state = actual
    transitionDeadline = 0
  }

  function toggleApp() {
    if (transitioning || controlProcess.running) return
    var action = state === "running" ? "stop" : "start"
    state = action === "start" ? "starting" : "stopping"
    transitionDeadline = Date.now() + 30000
    controlError = ""
    controlProcess.command = ["bash", controlScript, action]
    controlProcess.running = true
    statusTimer.restart()
  }

  function setBinding(shortcut, requested) {
    var value = String(shortcut || "").trim()
    if (value === "") return
    if (bindingProcess.running) {
      bindingError = "Another shortcut update is still running."
      if (requested) bindingFinished(value, false)
      return
    }
    bindingShortcut = value
    bindingRequested = requested
    bindingError = ""
    bindingProcess.command = [
      "bash", bindingScript, "apply", value, bindingOwner
    ]
    bindingProcess.running = true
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
    id: statusProcess
    command: ["bash", root.controlScript, "status"]
    stdout: StdioCollector {
      id: statusStdout
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (exitCode === 0) root.acceptStatus(statusStdout.text)
      statusTimer.restart()
    }
  }

  property Process controlProcess: Process {
    id: controlProcess
    stderr: StdioCollector {
      id: controlStderr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.transitionDeadline = 0
        root.controlError = String(controlStderr.text || "").trim()
          || "Wispr Flow could not be controlled."
        console.warn(root.controlError)
      }
      root.refreshStatus()
    }
  }

  property Process bindingProcess: Process {
    id: bindingProcess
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
    id: statusTimer
    interval: root.transitioning ? 250 : 2000
    repeat: false
    onTriggered: root.refreshStatus()
  }

  property Timer rebindTimer: Timer {
    id: rebindTimer
    interval: 250
    onTriggered: {
      if (bindingProcess.running) restart()
      else if (root.activeShortcut !== "")
        root.configureBinding(root.activeShortcut)
    }
  }

  property Connections hyprlandConnection: Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name || "") === "configreloaded"
          && root.activeShortcut !== "")
        rebindTimer.restart()
    }
  }

  Component.onCompleted: refreshStatus()
  Component.onDestruction: Quickshell.execDetached([
    "bash", bindingScript, "remove", bindingOwner
  ])
}
