import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

QtObject {
  id: root

  property var shell: null
  property string state: "hidden"
  property string tooltip: "Wispr Flow"
  property string bindingError: ""
  property string pendingShortcut: ""
  property bool pendingReload: false
  property bool pendingUserRequest: false
  property bool reloadAfterProcess: false
  property string runningShortcut: ""
  property bool runningUserRequest: false
  property bool floatingWidgetApplied: false

  signal bindingFinished(string shortcut, bool success)

  readonly property string statusScript: localPath(
    Qt.resolvedUrl("wispr_flow_pulse.sh"))
  readonly property string bindingScript: localPath(
    Qt.resolvedUrl("wispr_flow_bindings.sh"))
  readonly property string toggleScript: localPath(
    Qt.resolvedUrl("wispr_flow_toggle.sh"))

  function localPath(url) {
    var value = String(url)
    if (value.indexOf("file://") === 0) value = value.substring(7)
    return decodeURIComponent(value)
  }

  function pluginSettings() {
    var config = root.shell ? root.shell.shellConfig : null
    var layout = config && config.bar ? config.bar.layout : null
    var sections = ["left", "center", "right"]

    for (var s = 0; layout && s < sections.length; s++) {
      var entries = layout[sections[s]] || []
      for (var i = 0; i < entries.length; i++) {
        var entry = entries[i]
        if (entry && entry.id === "ilyazar.wispr-flow") return entry
      }
    }

    var plugins = config && Array.isArray(config.plugins)
      ? config.plugins : []
    for (var p = 0; p < plugins.length; p++)
      if (plugins[p] && plugins[p].id === "ilyazar.wispr-flow")
        return plugins[p]
    return ({})
  }

  function setting(name, fallback) {
    var value = pluginSettings()[name]
    return value === undefined || value === null ? fallback : value
  }

  function runCommand(command) {
    var value = String(command || "").trim()
    if (value === "") return
    Quickshell.execDetached(["bash", "-lc", value])
  }

  function toggleApp() {
    var command = String(setting("toggleCommand", "")).trim()
    if (command !== "") runCommand(command)
    else Quickshell.execDetached(["bash", root.toggleScript])
  }

  function setFloatingWidgetEnabled(enabled) {
    var url = enabled
      ? "wispr-flow://flow-bar/show"
      : "wispr-flow://flow-bar/hide"
    Quickshell.execDetached([
      "bash",
      "-c",
      "pgrep -u \"$USER\" -f "
        + "'[/](wispr-flow|Wispr Flow)([[:space:]].*)?"
        + "--class=Wispr Flow([[:space:]]|$)' >/dev/null || exit 0; "
        + "exec timeout --signal=TERM --kill-after=1 5s "
        + "wispr-flow \"$1\"",
      "wispr-flow-widget",
      url
    ])
  }

  function queueBinding(shortcut, reloadConfig, userRequest) {
    var value = String(shortcut || "").trim()
    if (value === "") return
    if (bindingProcess.running) {
      if (root.pendingUserRequest && !userRequest) return
      root.pendingShortcut = value
      root.pendingReload = root.pendingReload || reloadConfig
      root.pendingUserRequest = userRequest
      return
    }
    root.pendingShortcut = value
    root.pendingReload = root.pendingReload || reloadConfig
    root.pendingUserRequest = userRequest
    bindingProcess.command = ["bash", root.bindingScript, "apply", value]
    root.reloadAfterProcess = root.pendingReload
    root.runningShortcut = value
    root.runningUserRequest = root.pendingUserRequest
    root.pendingShortcut = ""
    root.pendingReload = false
    root.pendingUserRequest = false
    root.bindingError = ""
    bindingProcess.running = true
  }

  function applyBinding(shortcut) {
    queueBinding(shortcut, true, true)
  }

  function configureBinding() {
    queueBinding(setting("toggleShortcut", "Ctrl+Shift+Insert"), false, false)
  }

  function update(raw) {
    try {
      var data = JSON.parse(String(raw || ""))
      var next = String(data.class || data.alt || "hidden")
      if (["hidden", "starting", "stopping", "idle"].indexOf(next) < 0)
        throw new Error("invalid state")
      state = next
      tooltip = String(data.tooltip || "Wispr Flow")
      if (next === "hidden") {
        root.floatingWidgetApplied = false
        floatingWidgetTimer.stop()
      } else if (next === "idle" && !root.floatingWidgetApplied) {
        root.floatingWidgetApplied = true
        floatingWidgetTimer.restart()
      }
    } catch (error) {
      state = "hidden"
      tooltip = "Wispr Flow status unavailable"
    }
  }

  property GlobalShortcut toggleGlobalShortcut: GlobalShortcut {
    appid: "ilyazar.wispr-flow"
    name: "toggle-app"
    description: "Toggle Wispr Flow"
    onPressed: root.toggleApp()
  }

  property Process bindingProcess: Process {
    id: bindingProcess
    onExited: function(exitCode) {
      var succeeded = exitCode === 0
      if (!succeeded)
        root.bindingError = "Could not apply the Wispr Flow shortcut."
      else if (root.reloadAfterProcess)
        Quickshell.execDetached(["hyprctl", "reload", "config-only"])
      if (root.runningUserRequest)
        root.bindingFinished(root.runningShortcut, succeeded)
      root.reloadAfterProcess = false
      root.runningShortcut = ""
      root.runningUserRequest = false
      if (root.pendingShortcut !== "")
        root.queueBinding(
          root.pendingShortcut, root.pendingReload, root.pendingUserRequest)
    }
  }

  property Process statusProcess: Process {
    id: statusProcess
    command: [
      "setpriv",
      "--pdeathsig",
      "TERM",
      "bash",
      root.statusScript
    ]
    running: true
    stdout: SplitParser {
      onRead: function(line) { root.update(line) }
    }
    onExited: restartTimer.restart()
  }

  property Timer restartTimer: Timer {
    id: restartTimer
    interval: 1000
    repeat: false
    onTriggered: statusProcess.running = true
  }

  property Timer bindingTimer: Timer {
    id: bindingTimer
    interval: 250
    repeat: false
    onTriggered: root.configureBinding()
  }

  property Timer floatingWidgetTimer: Timer {
    id: floatingWidgetTimer
    interval: 500
    repeat: false
    onTriggered: root.setFloatingWidgetEnabled(
      root.setting("floatingWidget", true) !== false)
  }

  property Connections shellConnection: Connections {
    target: root.shell
    function onShellConfigChanged() {
      root.configureBinding()
    }
  }

  property Connections hyprlandConnection: Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name || "") === "configreloaded")
        bindingTimer.restart()
    }
  }

  Component.onCompleted: bindingTimer.restart()
  Component.onDestruction: Quickshell.execDetached([
    "bash", root.bindingScript, "remove"
  ])
}
