import QtQuick
import Quickshell

// The open tray menu and the submenus entered from it, innermost last.
QtObject {
    id: root

    property var trayItem: null
    property var levels: []

    readonly property int depth: levels.length
    readonly property string title: depth > 0 ? levels[depth - 1].title : ""
    readonly property var children: depth > 0 ? levels[depth - 1].opener.children : root.rootOpener.children

    function enter(entry, title) {
        const opener = root.levelOpener.createObject(root, {
                                                         menu: entry
                                                     });
        if (!opener)
            return false;
        levels = levels.concat([
                                   {
                                       opener: opener,
                                       title: title
                                   }
                               ]);
        return true;
    }

    function leave() {
        if (depth === 0)
            return false;
        const top = levels[depth - 1];
        levels = levels.slice(0, -1);
        top.opener.destroy();
        return true;
    }

    function reset() {
        const openers = levels;
        levels = [];
        for (let i = openers.length - 1; i >= 0; i--)
            openers[i].opener.destroy();
    }

    property QsMenuOpener rootOpener: QsMenuOpener {
        menu: root.trayItem ? root.trayItem.menu : null
    }

    property Component levelOpener: Component {
        QsMenuOpener {}
    }
}
