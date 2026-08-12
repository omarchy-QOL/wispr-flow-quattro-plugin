import QtQuick
import qs.Commons
import qs.Ui

Panel {
  id: root
  moduleName: "ilyazar.wispr-flow"

  readonly property string defaultToggleShortcut: "Ctrl+Shift+Insert"
  readonly property var wispr: bar && bar.shell
    ? bar.shell.serviceFor(moduleName) : null
  readonly property string wisprState: wispr ? wispr.state : "hidden"
  readonly property bool shown: wisprState !== "hidden"
  readonly property bool transitioning: wisprState === "starting"
    || wisprState === "stopping"
  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color dim: Qt.darker(foreground, 1.5)
  readonly property color urgent: bar ? bar.urgent : Color.urgent
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string toggleShortcut: String(setting(
    "toggleShortcut", defaultToggleShortcut))
  readonly property bool floatingWidgetEnabled:
    setting("floatingWidget", true) !== false
  property bool applyingShortcut: false
  property string pendingShortcut: ""
  property string shortcutApplyError: ""

  function modifierName(token) {
    var upper = String(token || "").toUpperCase()
    if (["SUPER", "META", "WIN"].indexOf(upper) >= 0) return "SUPER"
    if (["CTRL", "CONTROL"].indexOf(upper) >= 0) return "CTRL"
    if (upper === "ALT" || upper === "SHIFT") return upper
    return ""
  }

  function isMainKey(token) {
    var upper = String(token || "").toUpperCase()
    if (/^[A-Z0-9]$/.test(upper)) return true
    if (/^F(?:[1-9]|[12][0-9]|3[0-5])$/.test(upper)) return true

    return [
      "BACKSPACE", "CAPSLOCK", "CAPS_LOCK", "DELETE", "DOWN", "END",
      "ESCAPE", "ESC", "HOME", "INSERT", "INS", "LEFT", "NUMLOCK",
      "NUM_LOCK", "PAGEDOWN", "PAGE_DOWN", "PAGEUP", "PAGE_UP", "PAUSE",
      "PRINT", "PRINTSCREEN", "RETURN", "ENTER", "RIGHT", "SCROLLLOCK",
      "SCROLL_LOCK", "SPACE", "TAB", "UP"
    ].indexOf(upper) >= 0
  }

  function shortcutProblem(value) {
    var candidate = String(value || "").trim()
    if (candidate === "") return "Enter a shortcut."
    if (candidate.length > 128) return "The shortcut is too long."

    var parts = candidate.split("+")
    if (parts.length > 5) return "Use no more than four modifiers."

    var seenModifiers = ({})
    var mainKeys = 0
    for (var i = 0; i < parts.length; i++) {
      var token = String(parts[i] || "").trim()
      if (token === "") return "Remove the empty key beside +."

      var modifier = modifierName(token)
      if (modifier !== "") {
        if (seenModifiers[modifier]) return "Use each modifier only once."
        seenModifiers[modifier] = true
      } else {
        mainKeys += 1
        if (mainKeys > 1) return "Choose exactly one main key."
        if (!isMainKey(token))
          return "That main key is not supported. Use ? for examples."
      }
    }

    if (mainKeys === 0)
      return "Add a main key; a modifier alone is not valid."
    return ""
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
    var nextToggle = String(toggleValue || "").trim()
    if (shortcutProblem(nextToggle) !== "") {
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
    if (shown && wispr
        && typeof wispr.setFloatingWidgetEnabled === "function")
      wispr.setFloatingWidgetEnabled(enabled)
  }

  function openRecordingShortcut() {
    if (!root.bar) return
    root.bar.run(root.setting(
      "shortcutsCommand",
      "wispr-flow 'wispr-flow://open/Settings/Shortcuts'"
    ))
    root.close()
  }

  function openDictionary() {
    if (!root.bar) return
    root.bar.run(root.setting(
      "dictionaryCommand",
      "wispr-flow 'wispr-flow://open/Dictionary'"
    ))
    root.close()
  }

  onOpenedChanged: if (opened) {
    toggleShortcutField.text = toggleShortcut
    shortcutApplyError = ""
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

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

  visible: true
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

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
    fontSize: Style.font.caption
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
            foreground: root.foreground
            fontFamily: root.fontFamily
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
              foreground: root.foreground
              fontFamily: root.fontFamily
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
              foreground: root.foreground
              onToggled: root.setFloatingWidgetEnabled(!checked)

              PanelToolTip {
                visible: floatingWidgetSwitch.containsMouse
                text: root.floatingWidgetEnabled
                  ? "Hide the horizontal Flow bar"
                  : "Show the movable Flow bar"
                fontFamily: root.fontFamily
              }
            }
          }
        }

        Text {
          width: parent.width
          text: "Start or stop Wispr Flow"
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }

        TextField {
          id: toggleShortcutField
          width: parent.width
          placeholderText: root.defaultToggleShortcut
          foreground: root.foreground
          font.family: root.fontFamily
          onTextChanged: root.shortcutApplyError = ""
          onAccepted: if (root.shortcutProblem(text) === "")
            root.applyShortcut(text)
          Keys.onEscapePressed: root.close()
        }

        Row {
          spacing: Style.space(6)

          Button {
            text: "Apply"
            foreground: root.foreground
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            bordered: true
            focusable: true
            enabled: !root.applyingShortcut
              && root.shortcutProblem(toggleShortcutField.text) === ""
            onClicked: root.applyShortcut(toggleShortcutField.text)
          }

          Button {
            text: "Reset"
            foreground: root.foreground
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            bordered: true
            focusable: true
            onClicked: root.resetShortcut()
          }

          Button {
            text: "?"
            tooltipText:
              "Use one main key, optionally with Ctrl, Alt, Shift, or Super."
              + "\nExamples: Ctrl+Shift+Insert, Super+F12, Alt+Space."
              + "\nA modifier alone, such as Ctrl, is not valid."
            foreground: root.foreground
            fontFamily: root.fontFamily
            fontSize: Style.font.caption
            horizontalPadding: Style.space(5)
            bordered: true
            focusable: true
          }
        }

        Text {
          readonly property string problem: root.shortcutApplyError !== ""
            ? root.shortcutApplyError
            : root.shortcutProblem(toggleShortcutField.text)
          visible: problem !== ""
          width: parent.width
          text: problem
          color: root.urgent
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        Text {
          width: parent.width
          text: "Toggle recording"
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }

        Button {
          width: parent.width
          text: "Ctrl+Insert · Change in Wispr Flow"
          foreground: root.foreground
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          leftAlign: true
          bordered: true
          focusable: true
          onClicked: root.openRecordingShortcut()
        }

        PanelSeparator { foreground: root.foreground }

        PanelSectionHeader {
          text: "Dictionary"
          foreground: root.foreground
          fontFamily: root.fontFamily
        }

        Button {
          width: parent.width
          text: "Open Wispr Flow dictionary"
          foreground: root.foreground
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          leftAlign: true
          bordered: true
          focusable: true
          onClicked: root.openDictionary()
        }
      }
    }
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
