#!/bin/bash

set -euo pipefail

TRANSITION_FILE="${XDG_RUNTIME_DIR:-/run/user/$UID}/wispr-flow/transition"
last_state=""

wispr_running() {
  pgrep -u "$USER" \
    -f '[/](wispr-flow|Wispr Flow)([[:space:]].*)?--class=Wispr Flow([[:space:]]|$)' \
    >/dev/null 2>&1
}

helper_running() {
  pgrep -u "$USER" \
    -f '[/]wispr-flow-linux-helper$' \
    >/dev/null 2>&1
}

read_transition() {
  transition_state=""
  transition_started=0

  [[ -f "$TRANSITION_FILE" ]] || return 0
  if ! read -r transition_state transition_started < "$TRANSITION_FILE" \
    || [[ ! "$transition_started" =~ ^[0-9]+$ ]]; then
    rm -f "$TRANSITION_FILE"
    transition_state=""
    transition_started=0
  fi
}

emit_state() {
  local state="$1"

  [[ "$state" == "$last_state" ]] && return
  printf '{"text":"","alt":"%s","class":"%s","tooltip":"Wispr Flow"}\n' \
    "$state" "$state"
  last_state="$state"
}

while true; do
  sleep_interval=2
  read_transition

  case "$transition_state" in
    starting)
      sleep_interval=0.25
      elapsed=$(($(date +%s) - transition_started))
      if wispr_running && ((elapsed >= 5)) && helper_running; then
        rm -f "$TRANSITION_FILE"
        emit_state idle
      elif ! wispr_running && ((elapsed >= 60)); then
        rm -f "$TRANSITION_FILE"
        emit_state hidden
      else
        emit_state starting
      fi
      ;;
    stopping)
      sleep_interval=0.25
      if wispr_running; then
        emit_state stopping
      else
        rm -f "$TRANSITION_FILE"
        emit_state hidden
      fi
      ;;
    *)
      if wispr_running; then
        emit_state idle
      else
        emit_state hidden
      fi
      ;;
  esac
  sleep "$sleep_interval"
done
