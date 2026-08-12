# Wispr Flow for Omarchy Quattro

Adds a purple Wispr Flow control to the Quattro bar.

## Install Wispr Flow

This plugin requires our [Wispr Flow Omarchy][wispr-flow] fork and does not
install it. Until the fork publishes packages, install its AppImage build:

```bash
git clone https://github.com/wispr-flow-omarchy/wispr-flow-omarchy.git
cd wispr-flow-omarchy
./build.sh --build appimage --clean no \
  --exe "/path/to/Wispr Flow Setup-v1.6.7.exe"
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

Click the purple circle to open its controls. Right-click it to start or stop
Wispr Flow.

Use **Floating widget** at the top right to show or hide Wispr's recording bar.
The bar stays horizontal and can be dragged between screen edges.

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
