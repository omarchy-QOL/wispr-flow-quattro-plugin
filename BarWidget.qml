pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.Ui
import "logic/layout.js" as Layout
import "ui/bar" as BarUi
import "ui/menu" as MenuUi
import "ui/settings" as SettingsUi

Panel {
    id: root

    moduleName: "ilyazar.wispr-flow"

    readonly property string defaultToggleShortcut: "Ctrl+Shift+Insert"
    readonly property string nativeTrayPrefix: "Wispr Flow_status_icon_"
    readonly property string trayScript: Layout.localPath(Qt.resolvedUrl("scripts/wispr_flow_tray.sh"))
    readonly property var wispr: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null
    readonly property var nativeTrayItem: SystemTray.items.values.find(item => String(item.id || "").startsWith(
                                                                                   nativeTrayPrefix)) || null
    readonly property bool trayPosition: ["right", "tray"].includes(Layout.regionOf(bar ? bar.layoutConfig : null,
                                                                                    moduleName))

    readonly property string wisprState: wispr ? wispr.state : "stopped"
    readonly property bool shown: wisprState !== "stopped"
    readonly property bool transitioning: wisprState === "starting" || wisprState === "stopping"
    readonly property string toggleShortcut: String(setting("toggleShortcut", defaultToggleShortcut))
    readonly property bool microphoneMode: setting("microphoneMode", false) === true
    readonly property bool showingMicrophone: microphoneMode && wispr !== null && wispr.dictationState === "recording"

    property bool nativeMenuOpen: false

    function persistSettings(values) {
        const entry = Object.assign({
                                        id: root.moduleName,
                                        microphoneMode: root.microphoneMode,
                                        toggleShortcut: root.toggleShortcut
                                    }, values);
        root.settings = entry;
        if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
            root.bar.shell.updateEntryInline(root.moduleName, entry);
    }

    // The script owns the omarchy.tray entry: Omarchy 4.5 rejects
    // updateEntryInline for ids other than this plugin's own.
    function ensureNativeTrayHidden() {
        const itemId = nativeTrayItem ? String(nativeTrayItem.id || "") : "";
        if (itemId !== "")
            Quickshell.execDetached(["bash", trayScript, "hide", itemId]);
    }

    function openNativeMenu() {
        if (!nativeTrayItem || !nativeTrayItem.menu)
            return;
        controller.hide();
        nativeMenuOpen = true;
    }

    function moveWidgetToTray(moveToTray) {
        nativeMenuOpen = false;
        if (bar)
            bar.run("omarchy bar move " + moduleName + " --after " + (moveToTray ? "omarchy.tray" : "omarchy.clock"));
    }

    function close() {
        nativeMenuOpen = false;
        controller.hide();
    }

    function setMicrophoneMode(enabled) {
        persistSettings({
                            microphoneMode: enabled
                        });
        if (wispr && typeof wispr.setMicrophoneMode === "function")
            wispr.setMicrophoneMode(enabled);
    }

    function openFlowPage(path) {
        if (bar)
            bar.run("wispr-flow 'wispr-flow://" + path + "'");
        close();
    }

    onNativeTrayItemChanged: {
        ensureNativeTrayHidden();
        if (!nativeTrayItem)
            nativeMenuOpen = false;
    }

    Component.onCompleted: Qt.callLater(function () {
        ensureNativeTrayHidden();
        if (wispr && typeof wispr.configureBinding === "function")
            wispr.configureBinding(toggleShortcut);
        if (wispr && typeof wispr.setMicrophoneMode === "function")
            wispr.setMicrophoneMode(microphoneMode);
    })
    Component.onDestruction: Quickshell.execDetached(["bash", trayScript, "restore"])

    visible: shown
    implicitWidth: shown ? button.implicitWidth : 0
    implicitHeight: shown ? button.implicitHeight : 0

    BarUi.WisprButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        microphone: root.showingMicrophone
        transitioning: root.transitioning
        active: root.opened || root.nativeMenuOpen
        tooltipText: root.wispr ? root.wispr.tooltip : "Wispr Flow"
        onPressed: function (mouseButton) {
            if (mouseButton === Qt.RightButton) {
                root.openNativeMenu();
            } else {
                root.nativeMenuOpen = false;
                root.toggle();
            }
        }
    }

    MenuUi.TrayMenu {
        anchorItem: button
        owner: root
        bar: root.bar
        open: root.nativeMenuOpen
        trayItem: root.nativeTrayItem
        trayPosition: root.trayPosition
        onTrayPositionRequested: function (moveToTray) {
            root.moveWidgetToTray(moveToTray);
        }
        onTabRequested: function (direction) {
            root.switchPanel(direction);
        }
    }

    SettingsUi.SettingsPanel {
        anchorItem: button
        owner: root
        bar: root.bar
        open: root.opened
        wispr: root.wispr
        microphoneMode: root.microphoneMode
        currentShortcut: root.toggleShortcut
        defaultShortcut: root.defaultToggleShortcut
        onModeRequested: function (microphone) {
            root.setMicrophoneMode(microphone);
        }
        onShortcutSaved: function (shortcut) {
            root.persistSettings({
                                     toggleShortcut: shortcut
                                 });
            root.close();
        }
        onPageRequested: function (path) {
            root.openFlowPage(path);
        }
        onTabRequested: function (direction) {
            root.switchPanel(direction);
        }
    }
}
