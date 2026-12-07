# Development

## Structure

Root `BarWidget.qml` and `Service.qml` stay the Omarchy host entry points and
only wire the pieces below together.

```text
services/        app control, dictation status, shortcut binding, flow bar
ui/bar/          the purple bar button and its start/stop pulse
ui/settings/     left-click panel: display mode, shortcut editor, links
ui/menu/         right-click panel: Wispr Flow's tray menu and its rows
ui/shared/       plain-text label, caption and small button
logic/           pure JavaScript helpers
scripts/         shell helpers for control, bindings, tray and dictation
tests/           lifecycle test for the scripts
```

Keep each file under 200 lines; split a component before it grows past that.

## Conventions

- Text from Wispr Flow (tray menu entries, titles) and from the scripts
  (errors) goes through `ui/shared/PlainLabel.qml`, which never interprets
  markup.
- Theme colors use `Commons.Color` from `import qs.Commons as Commons`; a bare
  `Color` reference evaluates to `undefined` on Qt 6.12.
- Animation durations go through `Style.duration()`, so they respect
  `omarchy toggle animations`.

## Checks

```bash
bash tests/lifecycle.test.sh
qmlformat -i $(find . -name '*.qml' -not -path './tests/*')
qmllint --bare -I <overlay> -I /usr/lib/qt6/qml -I <qs bridge> \
  -I /usr/share/omarchy/shell $(find . -name '*.qml' -not -path './tests/*')
```

`.qmlformat.ini` and `.qmllint.ini` hold the formatter and lint settings.
omarchy-plugin-dev.nvim supplies the import paths, including an overlay for
Quickshell's `_GlobalShortcuts` module, whose installed `qmldir` omits
`depends Quickshell`; without it qmllint cannot resolve `GlobalShortcut`.
