#!/bin/bash

set -euo pipefail

if ! command -v wispr-flow >/dev/null 2>&1; then
  notify-send "Wispr Flow" "Install Wispr Flow Omarchy first." 2>/dev/null || true
  exit 127
fi

process_pattern='[/](wispr-flow|Wispr Flow)([[:space:]].*)?--class=Wispr Flow([[:space:]]|$)'

if pgrep -u "$USER" -f "$process_pattern" >/dev/null; then
  wispr-flow --quit-app || true
  for _ in {1..50}; do
    pgrep -u "$USER" -f "$process_pattern" >/dev/null || exit 0
    sleep 0.1
  done
  pkill -TERM -u "$USER" -f "$process_pattern" || true
  exit 0
fi

if command -v uwsm-app >/dev/null 2>&1; then
  exec uwsm-app -- env \
    WISPR_FLOW_KEYBINDING_LAUNCH=1 \
    WISPR_FLOW_COMPACT_STATUS=1 \
    wispr-flow
fi

exec env \
  WISPR_FLOW_KEYBINDING_LAUNCH=1 \
  WISPR_FLOW_COMPACT_STATUS=1 \
  wispr-flow
