#!/bin/bash
set -euo pipefail

readonly PROCESS_PATTERN='[/](wispr-flow|Wispr Flow)([[:space:]].*)?--class=Wispr Flow([[:space:]]|$)'

wispr_pid() {
  pgrep -u "$USER" -o -f "$PROCESS_PATTERN" || true
}

case "${1:-}" in
  status)
    [[ -n "$(wispr_pid)" ]] && printf 'running\n' || printf 'stopped\n'
    ;;
  start)
    command -v wispr-flow >/dev/null 2>&1 || {
      printf 'Wispr Flow Omarchy is not installed.\n' >&2
      exit 127
    }
    [[ -z "$(wispr_pid)" ]] || exit 0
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
    pid="$(wispr_pid)"
    [[ -z "$pid" ]] || kill -TERM "$pid"
    ;;
  *)
    printf 'Usage: %s {start|stop|status}\n' "${0##*/}" >&2
    exit 2
    ;;
esac
