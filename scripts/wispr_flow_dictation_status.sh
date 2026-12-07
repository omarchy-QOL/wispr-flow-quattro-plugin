#!/bin/bash
set -euo pipefail

readonly LOG_DIR="${WISPR_FLOW_LOG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/Wispr Flow/logs}"
readonly LOG_FILE="$LOG_DIR/main.log"
readonly OLD_LOG_FILE="$LOG_DIR/main.old.log"
readonly PROCESS_PATTERN='[/](wispr-flow|Wispr Flow)([[:space:]].*)?--class=Wispr Flow([[:space:]]|$)'

last_state=""

wispr_running() {
  pgrep -u "$USER" -f "$PROCESS_PATTERN" >/dev/null 2>&1
}

state_from_line() {
  case "$1" in
    *"updateDictationStatus: initializing"* | \
    *"updateDictationStatus: listening"* | \
    *"[Status Indicator] Listening started"*)
      printf 'recording\n'
      ;;
    *"updateDictationStatus: stopping"* | \
    *"updateDictationStatus: processing"* | \
    *"updateDictationStatus: retrying"* | \
    *"[Status Indicator] Processing started"*)
      printf 'transcribing\n'
      ;;
    *"updateDictationStatus: idle"* | \
    *"updateDictationStatus: dismissed"* | \
    *"updateDictationStatus: error"* | \
    *"[Status Indicator] Returned to idle"* | \
    *"[Status Indicator] Error status received"*)
      printf 'idle\n'
      ;;
    *)
      return 1
      ;;
  esac
}

emit_state() {
  local state="$1"

  if [[ "$state" == "$last_state" ]]; then
    return
  fi

  printf '%s\n' "$state"
  last_state="$state"
}

initial_state() {
  local files=()
  local line state status_pattern

  if ! wispr_running; then
    printf 'idle\n'
    return
  fi

  [[ -r "$OLD_LOG_FILE" ]] && files+=("$OLD_LOG_FILE")
  [[ -r "$LOG_FILE" ]] && files+=("$LOG_FILE")
  if ((${#files[@]} == 0)); then
    printf 'idle\n'
    return
  fi

  status_pattern='updateDictationStatus: (initializing|listening|stopping|processing|retrying|idle|dismissed|error)'
  status_pattern+='|\[Status Indicator\] (Listening started|Processing started|Returned to idle|Error status received)'
  line="$(
    tail -n 500 "${files[@]}" 2>/dev/null |
      grep -E "$status_pattern" |
      tail -n 1 || true
  )"
  state="$(state_from_line "$line" || true)"
  printf '%s\n' "${state:-idle}"
}

emit_state "$(initial_state)"

coproc WISPR_TAIL { tail -n 0 -F "$LOG_FILE" 2>/dev/null; }

cleanup() {
  kill "$WISPR_TAIL_PID" 2>/dev/null || true
  wait "$WISPR_TAIL_PID" 2>/dev/null || true
}

trap cleanup EXIT
trap 'exit 0' HUP INT TERM

while true; do
  if IFS= read -r -t 2 line <&"${WISPR_TAIL[0]}"; then
    state="$(state_from_line "$line" || true)"
    [[ -n "${state:-}" ]] && emit_state "$state"
    continue
  fi

  if ! wispr_running; then
    emit_state idle
  fi
done
