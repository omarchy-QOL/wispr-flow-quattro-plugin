#!/usr/bin/env bash

set -euo pipefail

# Owns the plugin's edits to the omarchy.tray entry:
#   hide <item-id>  hide Wispr Flow's native tray item, remembering its bucket
#   restore         put the native item back once the plugin left the layout
#
# Omarchy 4.5 scopes updateEntryInline to a plugin's own id, so QML can no
# longer write the tray entry. omarchy-shell-config's mv would replace a
# symlinked shell.json (as managed by desktop overlays) with a plain file, so
# writes rename a temporary file over the link's target instead. Truncating in
# place let the shell read a half-written file and fall back to defaults.

readonly PLUGIN_ID="ilyazar.wispr-flow"
readonly CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/shell.json"

# shellcheck disable=SC2016
readonly JQ_DEFS='
  def entry_id: if type == "object" then (.id // "") else . end;
  def plugin_present:
    [.bar.layout[]? | arrays | .[]] | map(entry_id) | index($plugin) != null;
  def on_tray(f):
    .bar.layout |= map_values(if type == "array"
      then map(if type == "object" and .id == "omarchy.tray" then f else . end)
      else . end);
  def restore_wispr:
    if (.wisprFlowManagedId // "") == "" then .
    else
      .wisprFlowManagedId as $old
      | (.wisprFlowManagedBucket // "drawer") as $bucket
      | .pinned = ((.pinned // []) | map(select(. != $old)))
      | .hidden = ((.hidden // []) | map(select(. != $old)))
      | if $bucket == "pinned" then .pinned += [$old]
        elif $bucket == "hidden" then .hidden += [$old]
        else . end
      | del(.wisprFlowManagedId, .wisprFlowManagedBucket)
    end;
  def hide_wispr($item):
    (if (.wisprFlowManagedId // $item) != $item then restore_wispr else . end)
    | if (.wisprFlowManagedId // "") == "" then
        .wisprFlowManagedId = $item
        | .wisprFlowManagedBucket =
          (if ((.hidden // []) | index($item)) != null then "hidden"
           elif ((.pinned // []) | index($item)) != null then "pinned"
           else "drawer" end)
      else . end
    | .pinned = ((.pinned // []) | map(select(. != $item)))
    | .hidden = ((.hidden // []) | map(select(. != $item)) + [$item]);
'

# Apply a jq program; write and reload only when the result differs, since
# every config write reloads the bar.
apply() {
  local program="$1" next
  shift
  next="$(jq --arg plugin "$PLUGIN_ID" "$@" "$JQ_DEFS $program" "$CONFIG_FILE")"
  [[ $next == "$(jq . "$CONFIG_FILE")" ]] && return 0
  write_config "$next"
  omarchy-shell -q shell reloadConfig >/dev/null 2>&1 || true
}

# Replace the real file atomically, keeping a symlinked path and its mode.
write_config() {
  local target tmp
  target="$(readlink -f "$CONFIG_FILE")"
  tmp="$(mktemp "${target%/*}/.shell.json.XXXXXX")"
  if ! { printf '%s\n' "$1" >"$tmp" &&
    chmod --reference="$target" "$tmp" &&
    mv -f "$tmp" "$target"; }; then
    rm -f "$tmp"
    return 1
  fi
}

plugin_present() {
  jq -e --arg plugin "$PLUGIN_ID" "$JQ_DEFS plugin_present" "$CONFIG_FILE" \
    >/dev/null
}

[[ -s $CONFIG_FILE ]] || exit 0

case "${1:-}" in
  hide)
    item="${2:?usage: ${0##*/} hide <tray-item-id>}"
    apply 'on_tray(hide_wispr($item))' --arg item "$item"
    ;;
  restore)
    # A bar move destroys one widget instance and creates another. Omarchy
    # persists the layout after destroying the widget, so let it settle before
    # treating the plugin as removed.
    sleep "${WISPR_FLOW_TRAY_CLEANUP_DELAY:-0.25}"
    retries="${WISPR_FLOW_TRAY_CLEANUP_RETRIES:-20}"
    for ((attempt = 0; attempt < retries; attempt++)); do
      plugin_present || break
      sleep "${WISPR_FLOW_TRAY_CLEANUP_INTERVAL:-0.1}"
    done
    plugin_present && exit 0
    apply 'if plugin_present then . else on_tray(restore_wispr) end'
    ;;
  *)
    printf 'Usage: %s {hide <tray-item-id>|restore}\n' "${0##*/}" >&2
    exit 2
    ;;
esac
