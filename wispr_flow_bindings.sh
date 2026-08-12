#!/bin/bash
set -euo pipefail

readonly DEFAULT_TOGGLE_SHORTCUT="CTRL + SHIFT + Insert"
readonly TOGGLE_DESCRIPTION="Wispr Flow plugin: toggle app"
readonly TOGGLE_ACTION="ilyazar.wispr-flow:toggle-app"
readonly STATE_NAME="__ilyazar_wispr_flow_bindings"

hyprctl_bin="${WISPR_FLOW_HYPRCTL_BIN:-hyprctl}"
jq_bin="${WISPR_FLOW_JQ_BIN:-jq}"

usage() {
  printf '%s\n' \
    "Usage:" \
    "  ${0##*/} apply <toggle-shortcut>" \
    "  ${0##*/} reset" \
    "  ${0##*/} remove" \
    "  ${0##*/} normalize <shortcut>"
}

fail() {
  printf ' -> ERROR: %s\n' "$*" >&2
  exit 1
}

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

canonical_key() {
  local key="$1"
  local lower="${key,,}"

  case "$lower" in
    backspace) printf 'BackSpace' ;;
    capslock | caps_lock) printf 'Caps_Lock' ;;
    delete) printf 'Delete' ;;
    down) printf 'Down' ;;
    end) printf 'End' ;;
    escape | esc) printf 'Escape' ;;
    home) printf 'Home' ;;
    insert | ins) printf 'Insert' ;;
    left) printf 'Left' ;;
    numlock | num_lock) printf 'Num_Lock' ;;
    pagedown | page_down) printf 'Page_Down' ;;
    pageup | page_up) printf 'Page_Up' ;;
    pause) printf 'Pause' ;;
    print | printscreen) printf 'Print' ;;
    return | enter) printf 'Return' ;;
    right) printf 'Right' ;;
    scrolllock | scroll_lock) printf 'Scroll_Lock' ;;
    space) printf 'Space' ;;
    tab) printf 'Tab' ;;
    up) printf 'Up' ;;
    [a-z]) printf '%s' "${key^^}" ;;
    [0-9]) printf '%s' "$key" ;;
    f[1-9] | f[12][0-9] | f3[0-5]) printf 'F%s' "${lower#f}" ;;
    *)
      fail "unsupported key '$key'"
      ;;
  esac
}

normalize_shortcut() {
  local raw="$1"
  local token=""
  local upper=""
  local key=""
  local -a parts=()
  local -a normalized=()
  local -A modifiers=()

  [[ -n "$(trim "$raw")" ]] || fail "shortcut cannot be empty"
  [[ ${#raw} -le 128 ]] || fail "shortcut is too long"

  IFS='+' read -r -a parts <<< "$raw"
  ((${#parts[@]} <= 5)) || fail "shortcut has too many keys"

  for token in "${parts[@]}"; do
    token="$(trim "$token")"
    [[ -n "$token" ]] || fail "shortcut contains an empty key"
    upper="${token^^}"

    case "$upper" in
      SUPER | META | WIN)
        [[ -z "${modifiers[SUPER]:-}" ]] || fail "SUPER is repeated"
        modifiers[SUPER]=1
        ;;
      CTRL | CONTROL)
        [[ -z "${modifiers[CTRL]:-}" ]] || fail "CTRL is repeated"
        modifiers[CTRL]=1
        ;;
      ALT)
        [[ -z "${modifiers[ALT]:-}" ]] || fail "ALT is repeated"
        modifiers[ALT]=1
        ;;
      SHIFT)
        [[ -z "${modifiers[SHIFT]:-}" ]] || fail "SHIFT is repeated"
        modifiers[SHIFT]=1
        ;;
      *)
        [[ -z "$key" ]] || fail "shortcut must contain exactly one main key"
        key="$(canonical_key "$token")"
        ;;
    esac
  done

  [[ -n "$key" ]] || fail "shortcut needs a main key"

  [[ -z "${modifiers[SUPER]:-}" ]] || normalized+=("SUPER")
  [[ -z "${modifiers[CTRL]:-}" ]] || normalized+=("CTRL")
  [[ -z "${modifiers[ALT]:-}" ]] || normalized+=("ALT")
  [[ -z "${modifiers[SHIFT]:-}" ]] || normalized+=("SHIFT")
  normalized+=("$key")

  local joined="${normalized[0]}"
  local part=""
  for part in "${normalized[@]:1}"; do
    joined+=" + $part"
  done
  printf '%s\n' "$joined"
}

shortcut_modmask() {
  local shortcut="$1"
  local mask=0

  [[ "$shortcut" != *"SUPER"* ]] || ((mask += 64))
  [[ "$shortcut" != *"CTRL"* ]] || ((mask += 4))
  [[ "$shortcut" != *"ALT"* ]] || ((mask += 8))
  [[ "$shortcut" != *"SHIFT"* ]] || ((mask += 1))
  printf '%s\n' "$mask"
}

shortcut_key() {
  printf '%s\n' "${1##* + }"
}

lua_quote() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  printf '"%s"' "$value"
}

lock_bindings() {
  local runtime_dir="${XDG_RUNTIME_DIR:-/tmp}"
  local lock_file="$runtime_dir/wispr-flow-bindings-${UID}.lock"

  exec 9>"$lock_file"
  flock -w 3 9 || fail "another Wispr Flow binding update is running"
}

check_dependencies() {
  command -v "$hyprctl_bin" >/dev/null 2>&1 || fail "hyprctl is required"
  command -v "$jq_bin" >/dev/null 2>&1 || fail "jq is required"
  command -v flock >/dev/null 2>&1 || fail "flock is required"
}

check_conflicts() {
  local toggle_shortcut="$1"
  local bindings_json=""
  local conflicts=""

  if ! bindings_json="$("$hyprctl_bin" binds -j 2>/dev/null)"; then
    fail "cannot read Hyprland bindings"
  fi

  "$jq_bin" -e 'type == "array"' >/dev/null <<< "$bindings_json" ||
    fail "Hyprland returned invalid binding data"

  conflicts="$(
    # jq variables are intentionally single-quoted from the shell.
    # shellcheck disable=SC2016
    "$jq_bin" -r \
      --arg toggle_key "$(shortcut_key "$toggle_shortcut")" \
      --argjson toggle_mask "$(shortcut_modmask "$toggle_shortcut")" \
      --arg toggle_description "$TOGGLE_DESCRIPTION" '
        def owned:
          .description == $toggle_description;
        def matches($mask; $key):
          (.submap // "") == "" and
          .modmask == $mask and
          ((.key // "") | ascii_downcase) == ($key | ascii_downcase);
        .[] |
        select(
          matches($toggle_mask; $toggle_key) and
          (owned | not)
        ) |
        "\(.description // "unnamed binding") [\(.key)]"
      ' <<< "$bindings_json"
  )"

  [[ -z "$conflicts" ]] ||
    fail "shortcut already belongs to: ${conflicts//$'\n'/, }"
}

apply_bindings() {
  local toggle_shortcut=""
  local lua_code=""
  local result=""

  toggle_shortcut="$(normalize_shortcut "$1")"

  check_dependencies
  lock_bindings
  check_conflicts "$toggle_shortcut"

  lua_code="
local state = rawget(_G, $(lua_quote "$STATE_NAME"))
if type(state) ~= \"table\" then state = {} end

local function prepare(old_handle, old_keys, new_keys, action, description)
  if old_handle ~= nil and old_keys == new_keys and
      old_handle:is_enabled() ~= nil then
    return old_handle
  end

  return hl.bind(new_keys, hl.dsp.global(action), {
    description = description
  })
end

local toggle = prepare(
  state.toggle,
  state.toggle_keys,
  $(lua_quote "$toggle_shortcut"),
  $(lua_quote "$TOGGLE_ACTION"),
  $(lua_quote "$TOGGLE_DESCRIPTION")
)

if toggle == nil then
  error(\"Wispr Flow could not create the app binding\")
end

if state.toggle ~= nil and state.toggle ~= toggle then
  state.toggle:set_enabled(false)
end
toggle:set_enabled(true)
state.toggle = toggle
state.toggle_keys = $(lua_quote "$toggle_shortcut")
rawset(_G, $(lua_quote "$STATE_NAME"), state)
"

  if ! result="$("$hyprctl_bin" eval "$lua_code" 2>&1)"; then
    fail "Hyprland rejected the Wispr Flow bindings: $result"
  fi
  [[ "$result" == "ok" ]] || fail "Hyprland binding update failed: $result"

  printf '==> Wispr Flow app binding applied: %s\n' "$toggle_shortcut"
}

remove_bindings() {
  local lua_code=""
  local result=""

  command -v "$hyprctl_bin" >/dev/null 2>&1 || fail "hyprctl is required"
  lock_bindings

  lua_code="
local state = rawget(_G, $(lua_quote "$STATE_NAME"))
if type(state) == \"table\" then
  if state.toggle ~= nil then state.toggle:set_enabled(false) end
end
"

  if ! result="$("$hyprctl_bin" eval "$lua_code" 2>&1)"; then
    fail "Hyprland rejected the binding removal: $result"
  fi
  [[ "$result" == "ok" ]] || fail "Hyprland binding removal failed: $result"

  printf '==> Wispr Flow app binding disabled\n'
}

case "${1:-}" in
  apply)
    (($# == 2)) || { usage >&2; exit 2; }
    apply_bindings "$2"
    ;;
  reset)
    (($# == 1)) || { usage >&2; exit 2; }
    apply_bindings "$DEFAULT_TOGGLE_SHORTCUT"
    ;;
  remove)
    (($# == 1)) || { usage >&2; exit 2; }
    remove_bindings
    ;;
  normalize)
    (($# == 2)) || { usage >&2; exit 2; }
    normalize_shortcut "$2"
    ;;
  -h | --help | help)
    usage
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
