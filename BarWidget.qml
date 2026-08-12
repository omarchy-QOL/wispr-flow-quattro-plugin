import QtQuick
import qs.Commons
import qs.Ui

Panel {
  id: root
  moduleName: "ilyazar.wispr-flow"

  readonly property string defaultToggleShortcut: "Ctrl+Shift+Insert"
  readonly property int dotSize: 15
  readonly property var wispr: bar && bar.shell
    ? bar.shell.serviceFor(moduleName) : null
  readonly property string wisprState: wispr ? wispr.state : "stopped"
  readonly property bool shown: wisprState !== "stopped"
  readonly property bool transitioning: wisprState === "starting"
    || wisprState === "stopping"
  readonly property color dim: Qt.darker(Color.foreground, 1.5)
  readonly property string toggleShortcut: String(setting(
    "toggleShortcut", defaultToggleShortcut))
  readonly property bool floatingWidgetEnabled:
    setting("floatingWidget", true) !== false
  property bool applyingShortcut: false
  property string pendingShortcut: ""
  property string shortcutApplyError: ""

  component Caption: Text {
    width: parent.width
    color: root.dim
    font.pixelSize: Style.font.caption
  }

  component SmallButton: Button {
    fontSize: Style.font.bodySmall
    bordered: true
    focusable: true
  }

  function persistSettings(values) {
    var entry = { id: root.moduleName }
    for (var existing in root.settings)
      if (existing !== "id") entry[existing] = root.settings[existing]
    for (var key in values) entry[key] = values[key]

    root.settings = entry
    if (root.bar && root.bar.shell
        && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function applyShortcut(toggleValue) {
    if (applyingShortcut) return
    var nextToggle = String(toggleValue || "").trim()
    if (nextToggle === "") {
      shortcutApplyError = "Enter a shortcut."
      toggleShortcutField.forceActiveFocus()
      return
    }
    if (!wispr || typeof wispr.applyBinding !== "function") return
    pendingShortcut = nextToggle
    shortcutApplyError = ""
    applyingShortcut = true
    wispr.applyBinding(nextToggle)
  }

  function resetShortcut() {
    toggleShortcutField.text = defaultToggleShortcut
    applyShortcut(defaultToggleShortcut)
  }

  function setFloatingWidgetEnabled(enabled) {
    persistSettings({ floatingWidget: enabled })
    if (wisprState === "running") openFlowBar(enabled)
  }

  function openFlow(path, closePanel) {
    if (!bar) return
    bar.run("wispr-flow 'wispr-flow://" + path + "'")
    if (closePanel) close()
  }

  function openFlowBar(enabled) {
    openFlow(enabled ? "flow-bar/show" : "flow-bar/hide", false)
  }

  onOpenedChanged: if (opened) {
    toggleShortcutField.text = toggleShortcut
    shortcutApplyError = ""
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  onWisprStateChanged: if (wisprState === "running")
    floatingWidgetTimer.restart()

  Component.onCompleted: Qt.callLater(function() {
    if (wispr && typeof wispr.configureBinding === "function")
      wispr.configureBinding(toggleShortcut)
    if (wisprState === "running") floatingWidgetTimer.restart()
  })

  Connections {
    target: root.wispr
    function onBindingFinished(shortcut, success) {
      if (!root.applyingShortcut || shortcut !== root.pendingShortcut) return
      root.applyingShortcut = false
      if (success) {
        root.persistSettings({ toggleShortcut: shortcut })
        root.close()
      } else {
        root.shortcutApplyError = root.wispr.bindingError
        toggleShortcutField.forceActiveFocus()
      }
    }
  }

  visible: shown
  implicitWidth: shown ? button.implicitWidth : 0
  implicitHeight: shown ? button.implicitHeight : 0

  onTransitioningChanged: {
    if (transitioning) pulse.restart()
    else {
      pulse.stop()
      opacity = 1
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "●"
    foreground: "#a77bd8"
    useActiveColor: false
    active: root.opened
    slotSize: Style.bar.statusSlot
    fontSize: root.dotSize
    tooltipText: root.wispr ? root.wispr.tooltip : "Wispr Flow"
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton && root.wispr)
        root.wispr.toggleApp()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(content.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: toggleShortcutField.activeFocus
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: content
        width: parent.width
        spacing: Style.space(8)

        Item {
          width: parent.width
          implicitHeight: Math.max(
            keyBindingsHeader.implicitHeight,
            floatingWidgetRow.implicitHeight)

          PanelSectionHeader {
            id: keyBindingsHeader
            text: "Key Bindings"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Row {
            id: floatingWidgetRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(5)

            PanelSectionHeader {
              id: floatingWidgetLabel
              text: "Floating widget"
              anchors.verticalCenter: parent.verticalCenter
            }

            ToggleSwitch {
              id: floatingWidgetSwitch
              anchors.verticalCenter: floatingWidgetLabel.verticalCenter
              anchors.verticalCenterOffset: Math.round(
                floatingWidgetLabel.topPadding / 2)
              trackHeight: Math.round(
                floatingWidgetLabel.font.pixelSize * 1.2)
              cursorPad: Style.space(3)
              checked: root.floatingWidgetEnabled
              onToggled: root.setFloatingWidgetEnabled(!checked)

              PanelToolTip {
                visible: floatingWidgetSwitch.containsMouse
                text: root.floatingWidgetEnabled
                  ? "Hide the horizontal Flow bar"
                  : "Show the movable Flow bar"
              }
            }
          }
        }

        Caption {
          text: "Start or stop Wispr Flow"
        }

        TextField {
          id: toggleShortcutField
          width: parent.width
          placeholderText: root.defaultToggleShortcut
          onTextChanged: root.shortcutApplyError = ""
          onAccepted: root.applyShortcut(text)
          Keys.onEscapePressed: root.close()
        }

        Row {
          spacing: Style.space(6)

          SmallButton {
            text: "Apply"
            enabled: !root.applyingShortcut
              && toggleShortcutField.text.trim() !== ""
            onClicked: root.applyShortcut(toggleShortcutField.text)
          }

          SmallButton {
            text: "Reset"
            enabled: !root.applyingShortcut
            onClicked: root.resetShortcut()
          }

          SmallButton {
            text: "?"
            tooltipText:
              "Use one main key, optionally with Ctrl, Alt, Shift, or Super."
              + "\nExamples: Ctrl+Shift+Insert, Super+F12, Alt+Space."
              + "\nA modifier alone, such as Ctrl, is not valid."
            fontSize: Style.font.caption
            horizontalPadding: Style.space(5)
          }
        }

        Text {
          visible: root.shortcutApplyError !== ""
          width: parent.width
          text: root.shortcutApplyError
          color: Color.urgent
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        Caption {
          text: "Toggle recording"
        }

        SmallButton {
          width: parent.width
          text: "Ctrl+Insert · Change in Wispr Flow"
          leftAlign: true
          onClicked: root.openFlow("open/Settings/Shortcuts", true)
        }

        PanelSeparator {}

        PanelSectionHeader {
          text: "Dictionary"
        }

        SmallButton {
          width: parent.width
          text: "Open Wispr Flow dictionary"
          leftAlign: true
          onClicked: root.openFlow("open/Dictionary", true)
        }
      }
    }
  }

  Timer {
    id: floatingWidgetTimer
    interval: 3500
    repeat: false
    onTriggered: if (root.wisprState === "running")
      root.openFlowBar(root.floatingWidgetEnabled)
  }

  SequentialAnimation {
    id: pulse
    loops: Animation.Infinite

    NumberAnimation {
      target: root
      property: "opacity"
      from: 0.4
      to: 1
      duration: 700
      easing.type: Easing.InOutQuad
    }

    NumberAnimation {
      target: root
      property: "opacity"
      from: 1
      to: 0.4
      duration: 700
      easing.type: Easing.InOutQuad
    }
  }
}
