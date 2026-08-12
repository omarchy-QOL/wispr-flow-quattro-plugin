import QtQuick
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Ui

KeyboardPanel {
  id: root

  property var trayItem: null
  property var submenuStack: []
  property int selectedIndex: -1
  property bool menuLevelSettling: false
  property bool positionHelpVisible: false
  property bool trayPosition: false

  signal trayPositionRequested(bool moveToTray)

  readonly property int submenuDepth: submenuStack.length
  readonly property string currentTitle: submenuDepth > 0
    ? submenuStack[submenuDepth - 1].title : ""
  readonly property var currentChildren: submenuDepth > 0
    ? submenuStack[submenuDepth - 1].opener.children
    : menuOpener.children
  readonly property color foreground: bar
    ? bar.foreground : Color.foreground
  readonly property string fontFamily: bar
    ? bar.fontFamily : Style.font.family
  readonly property int headerHeight: menuHeader.visible
    ? menuHeader.implicitHeight : 0

  focusTarget: keyCatcher
  contentWidth: fittedContentWidth(Style.space(320))
  contentHeight: fittedContentHeight(
    positionControls.implicitHeight + headerHeight
      + menuColumn.implicitHeight,
    Style.space(520))

  property Component submenuOpenerComponent: Component {
    QsMenuOpener {}
  }

  property QsMenuOpener menuOpener: QsMenuOpener {
    id: menuOpener
    menu: root.trayItem ? root.trayItem.menu : null
  }

  property Timer settleTimer: Timer {
    id: settleTimer
    interval: 250
    onTriggered: root.menuLevelSettling = false
  }

  property Timer selectionTimer: Timer {
    id: selectionTimer
    interval: 1
    onTriggered: root.selectFirstItem()
  }

  function resetMenu() {
    selectedIndex = -1
    menuLevelSettling = false
    settleTimer.stop()
    menuFlick.contentY = 0
    var openers = submenuStack
    submenuStack = []
    for (var i = openers.length - 1; i >= 0; i--)
      openers[i].opener.destroy()
  }

  function settleMenuLevel() {
    selectedIndex = -1
    menuLevelSettling = true
    settleTimer.restart()
    selectionTimer.restart()
  }

  function enterSubmenu(entry, title) {
    var opener = submenuOpenerComponent.createObject(root, { menu: entry })
    if (!opener) return
    var stack = submenuStack.slice()
    stack.push({ opener: opener, title: title })
    submenuStack = stack
    menuFlick.contentY = 0
    settleMenuLevel()
  }

  function leaveSubmenu() {
    if (submenuStack.length === 0) return
    var stack = submenuStack.slice()
    var top = stack.pop()
    submenuStack = stack
    top.opener.destroy()
    menuFlick.contentY = 0
    settleMenuLevel()
  }

  function selectable(index) {
    var row = menuRepeater.itemAt(index)
    return row && row.visible && row.entryEnabled && !row.entrySeparator
  }

  function selectFirstItem() {
    for (var i = 0; i < menuRepeater.count; i++) {
      if (!selectable(i)) continue
      selectedIndex = i
      ensureSelectionVisible()
      return
    }
    selectedIndex = -1
  }

  function moveSelection(direction) {
    if (menuRepeater.count === 0) return
    var index = selectedIndex
    for (var count = 0; count < menuRepeater.count; count++) {
      index = (index + direction + menuRepeater.count) % menuRepeater.count
      if (!selectable(index)) continue
      selectedIndex = index
      ensureSelectionVisible()
      return
    }
  }

  function ensureSelectionVisible() {
    var row = menuRepeater.itemAt(selectedIndex)
    if (!row) return
    if (row.y < menuFlick.contentY)
      menuFlick.contentY = row.y
    else if (row.y + row.height > menuFlick.contentY + menuFlick.height)
      menuFlick.contentY = row.y + row.height - menuFlick.height
  }

  function selectedEntry() {
    var row = menuRepeater.itemAt(selectedIndex)
    return row ? row.modelData : null
  }

  function activateSelection() {
    if (menuLevelSettling) return
    var entry = selectedEntry()
    if (!entry || entry.isSeparator || !entry.enabled) return
    if (entry.hasChildren) {
      enterSubmenu(entry, String(entry.text || ""))
    } else {
      entry.triggered()
      root.close()
    }
  }

  onOpenChanged: {
    positionHelpVisible = false
    if (!open) return
    resetMenu()
    selectionTimer.restart()
  }
  onVisibleChanged: if (!visible) resetMenu()
  onTrayItemChanged: if (open) {
    resetMenu()
    selectionTimer.restart()
  }

  PanelKeyCatcher {
    id: keyCatcher
    anchors.fill: parent
    onMoveRequested: function(dx, dy) {
      if (root.menuLevelSettling) return
      if (dx > 0) {
        var entry = root.selectedEntry()
        if (entry && entry.hasChildren)
          root.enterSubmenu(entry, String(entry.text || ""))
      } else if (dx < 0) {
        root.leaveSubmenu()
      } else if (dy !== 0) {
        root.moveSelection(dy)
      }
    }
    onActivateRequested: root.activateSelection()
    onCloseRequested: root.close()
    onTabRequested: function(direction) {
      if (root.owner && typeof root.owner.switchPanel === "function")
        root.owner.switchPanel(direction)
    }

    Column {
      id: menuLayout
      anchors.fill: parent
      spacing: 0

      Column {
        id: positionControls
        width: menuLayout.width
        spacing: 0

        Item {
          width: parent.width
          implicitHeight: Style.space(34)

          PanelSectionHeader {
            text: "Tray position"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(5)

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Center"
              color: root.trayPosition
                ? root.foreground : Color.accent
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }

            ToggleSwitch {
              id: trayPositionSwitch
              anchors.verticalCenter: parent.verticalCenter
              checked: root.trayPosition
              onToggled: root.trayPositionRequested(!checked)
              onHovered: function(isHovered) {
                root.positionHelpVisible = isHovered
              }
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Tray"
              color: root.trayPosition
                ? Color.accent : root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

        }

        Rectangle {
          visible: root.positionHelpVisible
          width: parent.width
          implicitHeight: positionHelp.implicitHeight + Style.space(10)
          radius: Math.max(2, Style.cornerRadius)
          color: Style.normalFillFor(root.foreground, Color.accent)

          Text {
            id: positionHelp
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.space(8)
            anchors.rightMargin: Style.space(8)
            text: root.trayPosition
              ? "Current: Tray. Switch left to move the purple dot"
                + " back beside the center clock."
              : "Current: Center. Switch right to move the purple dot"
                + " beside the tray icons."
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
        }

        PanelSeparator {}
      }

      Column {
        id: menuHeader
        visible: root.submenuDepth > 0
        width: menuLayout.width
        spacing: 0

        Item {
          width: parent.width
          implicitHeight: Style.space(30)

          Rectangle {
            anchors.fill: parent
            radius: Math.max(2, Style.cornerRadius)
            color: backMouse.containsMouse
              ? Style.hoverFillFor(root.foreground, root.foreground)
              : "transparent"
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            width: Style.space(22)
            horizontalAlignment: Text.AlignHCenter
            text: "\u2039"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Style.space(28)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(10)
            text: root.currentTitle
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            font.bold: true
            elide: Text.ElideRight
          }

          MouseArea {
            id: backMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (!root.menuLevelSettling) root.leaveSubmenu()
          }
        }

        PanelSeparator {}
      }

      Flickable {
        id: menuFlick
        width: menuLayout.width
        height: menuLayout.height - positionControls.implicitHeight
          - root.headerHeight
        contentWidth: width
        contentHeight: menuColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height

        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: menuColumn
          width: menuFlick.width
          spacing: 0

          Repeater {
            id: menuRepeater
            model: root.currentChildren

            delegate: Item {
              id: menuRow
              required property var modelData
              required property int index

              readonly property string rowText:
                String(modelData.text || "")
              readonly property bool entrySeparator: modelData.isSeparator
              readonly property bool entryEnabled: modelData.enabled
              readonly property bool selected:
                root.selectedIndex === index

              width: menuColumn.width
              implicitHeight: entrySeparator
                ? Style.space(11) : Style.space(30)
              opacity: entryEnabled ? 1.0 : 0.45

              Rectangle {
                visible: menuRow.entrySeparator
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                height: 1
                color: Color.popups.border
                opacity: 0.45
              }

              Rectangle {
                visible: !menuRow.entrySeparator
                anchors.fill: parent
                radius: Math.max(2, Style.cornerRadius)
                color: menuRow.selected && menuRow.entryEnabled
                  ? Style.hoverFillFor(root.foreground, root.foreground)
                  : "transparent"
              }

              Text {
                visible: !menuRow.entrySeparator
                  && menuRow.modelData.buttonType !== QsMenuButtonType.None
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                width: Style.space(22)
                horizontalAlignment: Text.AlignHCenter
                text: menuRow.modelData.checkState === Qt.Checked
                  ? (menuRow.modelData.buttonType
                    === QsMenuButtonType.RadioButton ? "\uf111" : "\uf00c")
                  : ""
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Image {
                id: menuIcon
                visible: !menuRow.entrySeparator
                  && String(menuRow.modelData.icon || "") !== ""
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: Style.space(24)
                width: Style.space(16)
                height: Style.space(16)
                fillMode: Image.PreserveAspectFit
                sourceSize.width: width * Screen.devicePixelRatio
                sourceSize.height: height * Screen.devicePixelRatio
                source: menuRow.modelData.icon
              }

              Text {
                visible: !menuRow.entrySeparator
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: menuIcon.visible
                  ? Style.space(46) : Style.space(28)
                anchors.right: submenuGlyph.left
                anchors.rightMargin: Style.space(8)
                text: menuRow.rowText
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideRight
              }

              Text {
                id: submenuGlyph
                visible: !menuRow.entrySeparator
                  && menuRow.modelData.hasChildren
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                text: "\u203a"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                enabled: !menuRow.entrySeparator
                  && menuRow.entryEnabled
                cursorShape: enabled
                  ? Qt.PointingHandCursor : Qt.ArrowCursor
                onEntered: root.selectedIndex = menuRow.index
                onClicked: root.activateSelection()
              }
            }
          }
        }
      }
    }
  }
}
