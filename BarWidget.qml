import QtQuick
import Quickshell.Services.SystemTray
import qs.Commons
import qs.Ui

Panel {
  id: root
  moduleName: "ilyazar.wispr-flow"

  readonly property string defaultToggleShortcut: "Ctrl+Shift+Insert"
  readonly property int dotSize: 15
  readonly property string defaultNativeTrayId:
    "Wispr Flow_status_icon_1"
  readonly property var wispr: bar && bar.shell
    ? bar.shell.serviceFor(moduleName) : null
  readonly property var nativeTrayItem: findNativeTrayItem()
  readonly property bool trayPosition: widgetRegion() === "right"
  readonly property string wisprState: wispr ? wispr.state : "stopped"
  readonly property bool shown: wisprState !== "stopped"
  readonly property bool transitioning: wisprState === "starting"
    || wisprState === "stopping"
  readonly property color dim: Qt.darker(Color.foreground, 1.5)
  readonly property string toggleShortcut: String(setting(
    "toggleShortcut", defaultToggleShortcut))
  readonly property bool microphoneMode:
    setting("microphoneMode", false) === true
  readonly property bool showingMicrophone: microphoneMode
    && wispr && wispr.dictationState === "recording"
  property bool applyingShortcut: false
  property bool nativeMenuOpen: false
  property string pendingShortcut: ""
  property string shortcutApplyError: ""
  property string managedTrayId: ""
  property int managedHiddenIndex: -1
  property int managedPinnedIndex: -1
  property bool managedTrayChanged: false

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
    var entry = {
      id: root.moduleName,
      microphoneMode: root.microphoneMode,
      toggleShortcut: root.toggleShortcut
    }
    for (var key in values) entry[key] = values[key]

    root.settings = entry
    if (root.bar && root.bar.shell
        && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function entryId(entry) {
    if (typeof entry === "string") return entry
    return entry && entry.id !== undefined ? String(entry.id) : ""
  }

  function findNativeTrayItem() {
    var values = SystemTray.items.values
    for (var i = 0; i < values.length; i++) {
      var item = values[i]
      var itemId = String(item.id || "")
      if (itemId === defaultNativeTrayId
          || itemId.indexOf("Wispr Flow_status_icon_") === 0)
        return item
    }
    return null
  }

  function widgetRegion() {
    var layout = bar ? bar.layoutConfig : null
    var regions = ["left", "center", "right"]
    for (var r = 0; layout && r < regions.length; r++) {
      var entries = layout[regions[r]]
      if (!Array.isArray(entries)) continue
      for (var i = 0; i < entries.length; i++)
        if (entryId(entries[i]) === moduleName) return regions[r]
    }
    return "center"
  }

  function traySettings() {
    var result = { id: "omarchy.tray" }
    var layout = bar ? bar.layoutConfig : null
    var regions = ["left", "center", "right"]
    for (var r = 0; layout && r < regions.length; r++) {
      var entries = layout[regions[r]]
      if (!Array.isArray(entries)) continue
      for (var i = 0; i < entries.length; i++) {
        if (entryId(entries[i]) !== "omarchy.tray") continue
        if (typeof entries[i] === "object") {
          for (var key in entries[i]) result[key] = entries[i][key]
        }
        return result
      }
    }
    return result
  }

  function ensureNativeTrayHidden() {
    if (!nativeTrayItem || !bar || !bar.shell
        || typeof bar.shell.updateEntryInline !== "function") return
    var itemId = String(nativeTrayItem.id || "")
    if (itemId === "") return
    if (managedTrayId !== "" && managedTrayId !== itemId)
      restoreNativeTrayVisibility()

    var entry = traySettings()
    var pinned = entry.pinned instanceof Array ? entry.pinned.slice() : []
    var hidden = entry.hidden instanceof Array ? entry.hidden.slice() : []
    if (managedTrayId === "") {
      managedTrayId = itemId
      managedHiddenIndex = hidden.indexOf(itemId)
      managedPinnedIndex = pinned.indexOf(itemId)
    }

    var changed = false
    var pinnedIndex = pinned.indexOf(itemId)
    if (pinnedIndex !== -1) {
      pinned.splice(pinnedIndex, 1)
      changed = true
    }
    if (hidden.indexOf(itemId) === -1) {
      hidden.push(itemId)
      changed = true
    }
    if (!changed) return
    managedTrayChanged = true

    entry.pinned = pinned
    entry.hidden = hidden
    bar.shell.updateEntryInline("omarchy.tray", entry)
  }

  function restoreNativeTrayVisibility() {
    if (managedTrayId === "" || !bar || !bar.shell
        || typeof bar.shell.updateEntryInline !== "function") return
    var itemId = managedTrayId
    if (!managedTrayChanged) {
      managedTrayId = ""
      managedHiddenIndex = -1
      managedPinnedIndex = -1
      return
    }
    var entry = traySettings()
    var pinned = entry.pinned instanceof Array ? entry.pinned.slice() : []
    var hidden = entry.hidden instanceof Array ? entry.hidden.slice() : []
    var index = hidden.indexOf(itemId)
    if (index !== -1) hidden.splice(index, 1)
    index = pinned.indexOf(itemId)
    if (index !== -1) pinned.splice(index, 1)
    if (managedHiddenIndex !== -1)
      hidden.splice(Math.min(managedHiddenIndex, hidden.length), 0, itemId)
    if (managedPinnedIndex !== -1)
      pinned.splice(Math.min(managedPinnedIndex, pinned.length), 0, itemId)

    entry.pinned = pinned
    entry.hidden = hidden
    bar.shell.updateEntryInline("omarchy.tray", entry)
    managedTrayId = ""
    managedHiddenIndex = -1
    managedPinnedIndex = -1
    managedTrayChanged = false
  }

  function openNativeMenu() {
    if (!nativeTrayItem || !nativeTrayItem.menu) return
    controller.hide()
    nativeMenuOpen = true
  }

  function moveWidgetToTray(moveToTray) {
    nativeMenuOpen = false
    if (!bar) return
    var target = moveToTray ? "omarchy.tray" : "omarchy.clock"
    bar.run("omarchy bar move " + moduleName + " --after " + target)
  }

  function close() {
    nativeMenuOpen = false
    controller.hide()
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

  function setMicrophoneMode(enabled) {
    persistSettings({ microphoneMode: enabled })
    if (wispr && typeof wispr.setMicrophoneMode === "function")
      wispr.setMicrophoneMode(enabled)
  }

  function openFlow(path, closePanel) {
    if (!bar) return
    bar.run("wispr-flow 'wispr-flow://" + path + "'")
    if (closePanel) close()
  }

  onOpenedChanged: if (opened) {
    toggleShortcutField.text = toggleShortcut
    shortcutApplyError = ""
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  Component.onCompleted: Qt.callLater(function() {
    ensureNativeTrayHidden()
    if (wispr && typeof wispr.configureBinding === "function")
      wispr.configureBinding(toggleShortcut)
    if (wispr && typeof wispr.setMicrophoneMode === "function")
      wispr.setMicrophoneMode(microphoneMode)
  })
  Component.onDestruction: restoreNativeTrayVisibility()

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

  onNativeTrayItemChanged: {
    ensureNativeTrayHidden()
    if (!nativeTrayItem) nativeMenuOpen = false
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
    text: root.showingMicrophone ? "󰍬" : "●"
    foreground: "#a77bd8"
    useActiveColor: false
    active: root.opened || root.nativeMenuOpen
    slotSize: Style.bar.statusSlot
    fontSize: root.showingMicrophone ? Style.font.caption : root.dotSize
    tooltipText: root.wispr ? root.wispr.tooltip : "Wispr Flow"
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.openNativeMenu()
      } else {
        root.nativeMenuOpen = false
        root.toggle()
      }
    }
  }

  WisprMenu {
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.nativeMenuOpen
    trayItem: root.nativeTrayItem
    trayPosition: root.trayPosition
    onTrayPositionRequested: function(moveToTray) {
      root.moveWidgetToTray(moveToTray)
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
            displayModeRow.implicitHeight)

          PanelSectionHeader {
            id: keyBindingsHeader
            text: "Key Bindings"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Row {
            id: displayModeRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(5)

            PanelSectionHeader {
              id: displayModeLabel
              text: root.microphoneMode
                ? "Wispr Flow widget" : "Microphone"
              anchors.verticalCenter: parent.verticalCenter
            }

            ToggleSwitch {
              id: displayModeSwitch
              anchors.verticalCenter: displayModeLabel.verticalCenter
              anchors.verticalCenterOffset: Math.round(
                displayModeLabel.topPadding / 2)
              trackHeight: Math.round(
                displayModeLabel.font.pixelSize * 1.2)
              cursorPad: Style.space(3)
              checked: root.microphoneMode
              onToggled: root.setMicrophoneMode(!checked)

              PanelToolTip {
                visible: displayModeSwitch.containsMouse
                text: root.microphoneMode
                  ? "Switch to the horizontal Wispr Flow widget"
                  : "Switch to the purple microphone indicator"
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
