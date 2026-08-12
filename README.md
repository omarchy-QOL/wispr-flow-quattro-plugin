# Wispr Flow for Omarchy Quattro

Adds a purple Wispr Flow control to the Quattro bar.

## Install Wispr Flow

This plugin requires [Wispr Flow Omarchy][wispr-flow] and does not install it.
Install the app from our organization first:

```bash
git clone https://github.com/wispr-flow-omarchy/wispr-flow-omarchy.git
cd wispr-flow-omarchy
./build.sh --build appimage --clean no
appimage="$(find build-linux/appimage -maxdepth 1 \
  -name '*.AppImage' -print -quit)"
install -Dm755 "$appimage" ~/.local/bin/wispr-flow
wispr-flow --install-udev-rules
wispr-flow --doctor
```

Then install the plugin and place it after the clock:

```bash
omarchy plugin add <repository-url> --enable
omarchy bar move ilyazar.wispr-flow --after omarchy.clock
```

## Use

The purple circle appears while Wispr Flow is running. Left-click it for the
plugin settings described below. Right-click it for Wispr Flow's live tray
menu, including its app links, updater, transcript, microphone, language,
meeting, support, and quit actions. Those entries still run inside Wispr Flow;
the plugin does not duplicate their product logic.

Use **Tray position** at the top of the right-click menu to move the purple
control between the center beside the clock and the right-side tray area. The
choice is stored in Omarchy's bar layout and survives shell reloads.

The plugin hides Wispr Flow's native icon in Omarchy's tray to keep one visible
control. That setting survives shell reloads and app restarts. If the plugin is
disabled or removed, the purple control disappears while the native icon
remains hidden. Open the Omarchy tray manager and choose **Show** for
`Wispr Flow_status_icon_1` before disabling or removing the plugin if you want
the native icon back.

Use the **Flow widget** / **Microphone** switch at the top right of the
left-click panel to choose the dictation display. **Flow widget** shows Wispr's
horizontal, movable recording bar. **Microphone** hides that bar and changes
the purple dot into a purple microphone while Wispr is listening.

Under **Key Bindings**, change the app shortcut or reset it to
`Ctrl+Shift+Insert`. Recording remains managed by Wispr Flow, where it is
currently `Ctrl+Insert`; the panel opens Wispr's shortcut editor to change it.
Keeping one owner prevents the recording shortcut from firing twice.

Choose **Open Wispr Flow dictionary** to add vocabulary and replacement rules.
The dictionary syncs through Wispr Flow and is not an editable text config
file, so editing its local SQLite cache in Neovim would be unsafe.

## Update or remove

```bash
omarchy plugin update ilyazar.wispr-flow
omarchy plugin remove ilyazar.wispr-flow
```

The plugin is MIT licensed. Wispr Flow itself remains proprietary.

[wispr-flow]: https://github.com/wispr-flow-omarchy/wispr-flow-omarchy
