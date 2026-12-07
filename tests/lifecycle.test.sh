#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TEMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEMP_ROOT"' EXIT

mkdir -p "$TEMP_ROOT/bin" "$TEMP_ROOT/home/.config/omarchy"

# Keep tests away from the live shell.
printf '#!/usr/bin/env bash\nexit 0\n' >"$TEMP_ROOT/bin/omarchy-shell"
chmod +x "$TEMP_ROOT/bin/omarchy-shell"

write_config() {
  local include_plugin="$1" bucket="$2"
  jq -n --argjson includePlugin "$include_plugin" --arg bucket "$bucket" '
    {
      version: 1,
      bar: {layout: {
        left: [],
        center: (if $includePlugin then [{id: "ilyazar.wispr-flow"}] else [] end),
        right: [{
          id: "omarchy.tray",
          pinned: [],
          hidden: ["Wispr Flow_status_icon_1"],
          wisprFlowManagedId: "Wispr Flow_status_icon_1",
          wisprFlowManagedBucket: $bucket
        }]
      }},
      plugins: []
    }
  ' >"$TEMP_ROOT/home/.config/omarchy/shell.json"
}

run_cleanup() {
  HOME="$TEMP_ROOT/home" \
    XDG_CONFIG_HOME="$TEMP_ROOT/home/.config" \
    PATH="$TEMP_ROOT/bin:$PATH" \
    WISPR_FLOW_TRAY_CLEANUP_DELAY=0 \
    WISPR_FLOW_TRAY_CLEANUP_RETRIES=1 \
    WISPR_FLOW_TRAY_CLEANUP_INTERVAL=0 \
    bash "$ROOT/scripts/wispr_flow_tray.sh" restore
}

run_delayed_cleanup() {
  HOME="$TEMP_ROOT/home" \
    XDG_CONFIG_HOME="$TEMP_ROOT/home/.config" \
    PATH="$TEMP_ROOT/bin:$PATH" \
    WISPR_FLOW_TRAY_CLEANUP_DELAY=0 \
    WISPR_FLOW_TRAY_CLEANUP_RETRIES=20 \
    WISPR_FLOW_TRAY_CLEANUP_INTERVAL=0.02 \
    bash "$ROOT/scripts/wispr_flow_tray.sh" restore &
  local cleanup_pid=$!

  sleep 0.05
  write_config false drawer
  wait "$cleanup_pid"
}

write_config false drawer
run_cleanup
jq -e '
  .bar.layout.right[0]
  | .hidden == [] and .pinned == []
    and (has("wisprFlowManagedId") | not)
    and (has("wisprFlowManagedBucket") | not)
' "$TEMP_ROOT/home/.config/omarchy/shell.json" >/dev/null

write_config false pinned
run_cleanup
jq -e '
  .bar.layout.right[0]
  | .hidden == [] and .pinned == ["Wispr Flow_status_icon_1"]
' "$TEMP_ROOT/home/.config/omarchy/shell.json" >/dev/null

write_config true drawer
run_cleanup
jq -e '
  .bar.layout.right[0]
  | .hidden == ["Wispr Flow_status_icon_1"]
    and .wisprFlowManagedBucket == "drawer"
' "$TEMP_ROOT/home/.config/omarchy/shell.json" >/dev/null

# Quattro places widgets in centerBegin/centerEnd/tray, not only l/c/r.
write_config true drawer
config="$TEMP_ROOT/home/.config/omarchy/shell.json"
jq '.bar.layout.centerEnd = .bar.layout.center | .bar.layout.center = []' \
  "$config" >"$config.tmp" && mv "$config.tmp" "$config"
run_cleanup
jq -e '
  .bar.layout.right[0]
  | .hidden == ["Wispr Flow_status_icon_1"]
    and .wisprFlowManagedBucket == "drawer"
' "$config" >/dev/null

write_config true drawer
run_delayed_cleanup
jq -e '
  .bar.layout.right[0]
  | .hidden == [] and .pinned == []
    and (has("wisprFlowManagedId") | not)
    and (has("wisprFlowManagedBucket") | not)
' "$TEMP_ROOT/home/.config/omarchy/shell.json" >/dev/null

run_hide() {
  HOME="$TEMP_ROOT/home" \
    XDG_CONFIG_HOME="$TEMP_ROOT/home/.config" \
    PATH="$TEMP_ROOT/bin:$PATH" \
    bash "$ROOT/scripts/wispr_flow_tray.sh" hide "Wispr Flow_status_icon_1"
}

# Hiding remembers where the user kept the native item.
write_config true drawer
config="$TEMP_ROOT/home/.config/omarchy/shell.json"
jq '.bar.layout.right[0] |= (.hidden = [] | .pinned = ["Wispr Flow_status_icon_1"]
  | del(.wisprFlowManagedId, .wisprFlowManagedBucket))' \
  "$config" >"$config.tmp" && mv "$config.tmp" "$config"
run_hide
jq -e '
  .bar.layout.right[0]
  | .hidden == ["Wispr Flow_status_icon_1"] and .pinned == []
    and .wisprFlowManagedBucket == "pinned"
' "$config" >/dev/null

# Desktop overlays symlink shell.json; writes must keep the link and mode.
mkdir -p "$TEMP_ROOT/overlay"
mv "$config" "$TEMP_ROOT/overlay/shell.json"
chmod 644 "$TEMP_ROOT/overlay/shell.json"
ln -s "$TEMP_ROOT/overlay/shell.json" "$config"
jq '.bar.layout.right[0].hidden = []' "$TEMP_ROOT/overlay/shell.json" \
  >"$config.tmp" && cat "$config.tmp" >"$TEMP_ROOT/overlay/shell.json"
rm "$config.tmp"
inode_before="$(stat -c %i "$TEMP_ROOT/overlay/shell.json")"
run_hide
[[ -L $config ]]
[[ $(stat -c %a "$TEMP_ROOT/overlay/shell.json") == 644 ]]
# The write is a rename, so the shell never reads a half-written file.
[[ $inode_before != "$(stat -c %i "$TEMP_ROOT/overlay/shell.json")" ]]
[[ -z $(compgen -G "$TEMP_ROOT/overlay/.shell.json.*") ]]
jq -e '.bar.layout.right[0].hidden == ["Wispr Flow_status_icon_1"]' \
  "$config" >/dev/null

# An already hidden item must not rewrite the file and reload the bar.
before="$(stat -c %Y.%y "$TEMP_ROOT/overlay/shell.json")"
sleep 0.01
run_hide
[[ $before == "$(stat -c %Y.%y "$TEMP_ROOT/overlay/shell.json")" ]]
rm "$config"

cat >"$TEMP_ROOT/bin/hyprctl" <<'SCRIPT'
#!/usr/bin/env bash
if [[ $1 == binds && $2 == -j ]]; then
  printf '[]\n'
elif [[ $1 == eval ]]; then
  printf '%s\n' "$2" >>"$WISPR_FLOW_TEST_LUA"
  printf 'ok\n'
else
  exit 2
fi
SCRIPT
chmod +x "$TEMP_ROOT/bin/hyprctl"

WISPR_FLOW_TEST_LUA="$TEMP_ROOT/lua" \
  WISPR_FLOW_HYPRCTL_BIN="$TEMP_ROOT/bin/hyprctl" \
  XDG_RUNTIME_DIR="$TEMP_ROOT" \
  bash "$ROOT/scripts/wispr_flow_bindings.sh" apply Ctrl+Shift+Insert owner-one \
  >/dev/null

rg -Fq 'hl.unbind(keys)' "$TEMP_ROOT/lua"
if compgen -G "$TEMP_ROOT/*.lock" >/dev/null; then
  printf 'bindings left a lock file in the runtime directory\n' >&2
  exit 1
fi
rg -Fq 'state.handle:unbind()' "$TEMP_ROOT/lua"
if rg -Fq 'set_enabled' "$TEMP_ROOT/lua"; then
  printf 'legacy keybinding disable path remains\n' >&2
  exit 1
fi

# Starting without Wispr Flow must fail loudly, not silently.
if output="$(PATH=/usr/bin:/bin bash "$ROOT/scripts/wispr_flow_control.sh" start \
  2>&1)"; then
  printf 'start succeeded without wispr-flow\n' >&2
  exit 1
fi
[[ $output == *"not installed"* ]]

printf 'ok - tray, keybinding, and control lifecycles\n'
