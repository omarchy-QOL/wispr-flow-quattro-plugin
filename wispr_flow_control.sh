#!/bin/bash
set -euo pipefail

readonly PROCESS_PATTERN='[/](wispr-flow|Wispr Flow)([[:space:]].*)?--class=Wispr Flow([[:space:]]|$)'

wispr_pids() {
  pgrep -u "$USER" -f "$PROCESS_PATTERN" || true
}

case "${1:-}" in
  status)
    if [[ -n "$(wispr_pids)" ]]; then
      printf 'running\n'
    else
      printf 'stopped\n'
      exit 3
    fi
    ;;
  start)
    command -v wispr-flow >/dev/null 2>&1 || {
      printf 'Wispr Flow Omarchy is not installed.\n' >&2
      exit 127
    }
    [[ -z "$(wispr_pids)" ]] || exit 0
    command -v uwsm-app >/dev/null 2>&1 || {
      printf 'uwsm-app is required to start Wispr Flow.\n' >&2
      exit 127
    }
    exec uwsm-app -t service -- env \
      WISPR_FLOW_KEYBINDING_LAUNCH=1 \
      WISPR_FLOW_COMPACT_STATUS=1 \
      wispr-flow
    ;;
  stop)
    mapfile -t pids < <(wispr_pids)
    ((${#pids[@]} == 0)) && exit 0
    kill -TERM "${pids[@]}" 2>/dev/null || true
    for _ in {1..50}; do
      mapfile -t pids < <(wispr_pids)
      ((${#pids[@]} == 0)) && exit 0
      sleep 0.1
    done
    mapfile -t pids < <(wispr_pids)
    ((${#pids[@]} == 0)) || kill -KILL "${pids[@]}" 2>/dev/null || true
    ;;
  *)
    printf 'Usage: %s {start|stop|status}\n' "${0##*/}" >&2
    exit 2
    ;;
esac
