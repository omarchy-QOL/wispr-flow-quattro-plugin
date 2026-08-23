#!/usr/bin/env bash

set -euo pipefail

readonly PLUGIN_ID="ilyazar.wispr-flow"
readonly TRAY_CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/shell.json"

sleep "${WISPR_FLOW_TRAY_CLEANUP_DELAY:-0.25}"
[[ -s $TRAY_CONFIG_FILE ]] || exit 0

# A bar move destroys one widget instance and creates another. Restore the
# native item only after the plugin has actually left the layout. Omarchy
# persists that removal after destroying the widget, so allow the update to
# settle instead of treating the first stale read as final.
plugin_present() {
  jq -e --arg plugin "$PLUGIN_ID" '
    def entry_id: if type == "object" then (.id // "") else . end;
    [.bar.layout.left[]?, .bar.layout.center[]?, .bar.layout.right[]?]
    | map(entry_id) | index($plugin) != null
  ' "$TRAY_CONFIG_FILE" >/dev/null
}

cleanup_retries="${WISPR_FLOW_TRAY_CLEANUP_RETRIES:-20}"
cleanup_interval="${WISPR_FLOW_TRAY_CLEANUP_INTERVAL:-0.1}"
for ((attempt = 0; attempt < cleanup_retries; attempt++)); do
  plugin_present || break
  sleep "$cleanup_interval"
done

if plugin_present; then
  exit 0
fi

# shellcheck disable=SC1091
source omarchy-shell-config
# shellcheck disable=SC2016
commit '
  def entry_id: if type == "object" then (.id // "") else . end;
  def plugin_present:
    [.bar.layout.left[], .bar.layout.center[], .bar.layout.right[]]
    | map(entry_id) | index($plugin) != null;
  def restore_wispr:
    if type != "object" or .id != "omarchy.tray"
        or (.wisprFlowManagedId // "") == "" then .
    else
      .wisprFlowManagedId as $item
      | (.wisprFlowManagedBucket // "drawer") as $bucket
      | .pinned = ((.pinned // []) | map(select(. != $item)))
      | .hidden = ((.hidden // []) | map(select(. != $item)))
      | if $bucket == "pinned" then .pinned += [$item]
        elif $bucket == "hidden" then .hidden += [$item]
        else . end
      | del(.wisprFlowManagedId, .wisprFlowManagedBucket)
    end;
  if plugin_present then .
  else
    .bar.layout.left |= map(restore_wispr)
    | .bar.layout.center |= map(restore_wispr)
    | .bar.layout.right |= map(restore_wispr)
  end
' --arg plugin "$PLUGIN_ID"
