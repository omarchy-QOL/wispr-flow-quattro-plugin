pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Right-click panel: Wispr Flow's live tray menu with keyboard navigation.
KeyboardPanel {
    id: root

    property var trayItem: null
    property bool trayPosition: false
    property int selectedIndex: -1
    property bool menuLevelSettling: false

    // `bar` is typed QtObject; read the host's colors through a plain var.
    readonly property var host: bar
    readonly property color foreground: host ? host.foreground : Commons.Color.foreground
    readonly property string fontFamily: host ? host.fontFamily : Style.font.family
    readonly property int headerHeight: header.visible ? header.implicitHeight : 0

    signal trayPositionRequested(bool moveToTray)
    signal tabRequested(int direction)

    focusTarget: keyCatcher
    contentWidth: fittedContentWidth(Style.space(320))
    contentHeight: fittedContentHeight(positionRow.implicitHeight + headerHeight + menuList.listHeight, Style.space(
                                           520))

    function resetMenu() {
        selectedIndex = -1;
        menuLevelSettling = false;
        root.settleTimer.stop();
        menuList.scrollToTop();
        root.stack.reset();
    }

    // A new level ignores input briefly so one key press does not travel on.
    function changeLevel(changed) {
        if (!changed)
            return;
        menuList.scrollToTop();
        selectedIndex = -1;
        menuLevelSettling = true;
        root.settleTimer.restart();
        root.selectionTimer.restart();
    }

    function selectable(index) {
        const row = menuList.rowAt(index);
        return row !== null && row.visible && row.entryEnabled && !row.entrySeparator;
    }

    function moveSelection(direction, from) {
        const count = menuList.count;
        let index = from;
        for (let step = 0; step < count; step++) {
            index = (index + direction + count) % count;
            if (!selectable(index))
                continue;
            selectedIndex = index;
            menuList.ensureVisible(index);
            return;
        }
        if (from === -1)
            selectedIndex = -1;
    }

    function selectedEntry() {
        const row = menuList.rowAt(selectedIndex);
        return row ? row.modelData : null;
    }

    function activateSelection() {
        if (menuLevelSettling)
            return;
        const entry = selectedEntry();
        if (!entry || entry.isSeparator || !entry.enabled)
            return;
        if (entry.hasChildren) {
            changeLevel(root.stack.enter(entry, String(entry.text || "")));
        } else {
            entry.triggered();
            root.close();
        }
    }

    function reopen() {
        resetMenu();
        root.selectionTimer.restart();
    }

    onOpenChanged: if (open)
                       reopen()
    onVisibleChanged: if (!visible)
                          resetMenu()
    onTrayItemChanged: if (open)
                           reopen()

    property MenuStack stack: MenuStack {
        trayItem: root.trayItem
    }

    property Timer settleTimer: Timer {
        interval: 250
        onTriggered: root.menuLevelSettling = false
    }

    property Timer selectionTimer: Timer {
        interval: 1
        onTriggered: root.moveSelection(1, -1)
    }

    PanelKeyCatcher {
        id: keyCatcher
        anchors.fill: parent
        onMoveRequested: function (dx, dy) {
            if (root.menuLevelSettling)
                return;
            const entry = root.selectedEntry();
            if (dx > 0 && entry && entry.hasChildren)
                root.changeLevel(root.stack.enter(entry, String(entry.text || "")));
            else if (dx < 0)
                root.changeLevel(root.stack.leave());
            else if (dy !== 0)
                root.moveSelection(dy, root.selectedIndex);
        }
        onActivateRequested: root.activateSelection()
        onCloseRequested: root.close()
        onTabRequested: function (direction) {
            root.tabRequested(direction);
        }

        Column {
            id: layout
            anchors.fill: parent
            spacing: 0

            TrayPositionRow {
                id: positionRow
                width: layout.width
                trayPosition: root.trayPosition
                foreground: root.foreground
                fontFamily: root.fontFamily
                onPositionRequested: function (moveToTray) {
                    root.trayPositionRequested(moveToTray);
                }
            }

            SubmenuHeader {
                id: header
                visible: root.stack.depth > 0
                width: layout.width
                title: root.stack.title
                backEnabled: !root.menuLevelSettling
                foreground: root.foreground
                fontFamily: root.fontFamily
                onBackRequested: root.changeLevel(root.stack.leave())
            }

            TrayMenuList {
                id: menuList
                width: layout.width
                height: layout.height - positionRow.implicitHeight - root.headerHeight
                entries: root.stack.children
                selectedIndex: root.selectedIndex
                foreground: root.foreground
                fontFamily: root.fontFamily
                onRowHovered: function (index) {
                    root.selectedIndex = index;
                }
                onRowClicked: root.activateSelection()
            }
        }
    }
}
