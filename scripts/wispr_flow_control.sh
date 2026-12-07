#!/bin/bash
set -euo pipefail

readonly PROCESS_PATTERN='[/](wispr-flow|Wispr Flow)([[:space:]].*)?--class=Wispr Flow([[:space:]]|$)'

wispr_pids() {
  pgrep -u "$USER" -f "$PROCESS_PATTERN" || true
}

wispr_unit_for_pid() {
  local pid="$1" unit=""

  [[ -r "/proc/$pid/cgroup" ]] || return 1
  unit="$(awk -F/ '$1 == "0::" { print $NF; exit }' "/proc/$pid/cgroup")"
  case "$unit" in
    app-wispr-flow-*.scope | app-Hyprland-wispr\\x2dflow@*.service)
      printf '%s\n' "$unit"
      ;;
    *) return 1 ;;
  esac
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
      printf 'Wispr Flow Omarchy is not installed: no wispr-flow on PATH.\n' >&2
      exit 127
    }
    [[ -z "$(wispr_pids)" ]] || exit 0
    command -v uwsm-app >/dev/null 2>&1 || {
      printf 'uwsm-app is required to start Wispr Flow.\n' >&2
      exit 127
    }
    exec uwsm-app -t service -- wispr-flow
    ;;
  stop)
    mapfile -t pids < <(wispr_pids)
    ((${#pids[@]} == 0)) && exit 0
    declare -A units=()
    for pid in "${pids[@]}"; do
      unit="$(wispr_unit_for_pid "$pid" || true)"
      [[ -z $unit ]] || units["$unit"]=1
    done
    kill -TERM "${pids[@]}" 2>/dev/null || true
    for _ in {1..50}; do
      mapfile -t pids < <(wispr_pids)
      ((${#pids[@]} == 0)) && break
      sleep 0.1
    done
    for unit in "${!units[@]}"; do
      systemctl --user kill --kill-whom=all --signal=SIGKILL "$unit" \
        2>/dev/null || true
    done
    mapfile -t pids < <(wispr_pids)
    ((${#pids[@]} == 0)) || kill -KILL "${pids[@]}" 2>/dev/null || true
    ;;
  *)
    printf 'Usage: %s {start|stop|status}\n' "${0##*/}" >&2
    exit 2
    ;;
esac
