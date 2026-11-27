#!/bin/bash
set -euo pipefail

readonly DESCRIPTION="Wispr Flow plugin: toggle app"
readonly ACTION="ilyazar.wispr-flow:toggle-app"
readonly STATE="__ilyazar_wispr_flow_bindings"
# Lock on this script itself: it ships with the checkout, so removing the
# plugin leaves no lock file behind in the runtime directory.
readonly LOCK_FILE="${BASH_SOURCE[0]}"

hyprctl_bin="${WISPR_FLOW_HYPRCTL_BIN:-hyprctl}"
jq_bin="${WISPR_FLOW_JQ_BIN:-jq}"

usage() {
  printf 'Usage: %s apply <shortcut> <owner>\n       %s remove <owner>\n' \
    "${0##*/}" "${0##*/}"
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

  case "${key,,}" in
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
    f[1-9] | f[12][0-9] | f3[0-5]) printf 'F%s' "${key:1}" ;;
    *) fail "unsupported key '$key'" ;;
  esac
}

normalize_shortcut() {
  local raw="$1" token="" modifier="" key=""
  local -a tokens=() modifiers=() normalized=()
  local -A seen=()

  raw="$(trim "$raw")"
  [[ -n "$raw" ]] || fail "shortcut cannot be empty"
  [[ "$raw" != +* && "$raw" != *+ ]] ||
    fail "shortcut contains an empty key"
  IFS='+' read -r -a tokens <<< "$raw"

  for token in "${tokens[@]}"; do
    token="$(trim "$token")"
    [[ -n "$token" ]] || fail "shortcut contains an empty key"

    case "${token^^}" in
      SUPER | META | WIN) modifier="SUPER" ;;
      CTRL | CONTROL) modifier="CTRL" ;;
      ALT) modifier="ALT" ;;
      SHIFT) modifier="SHIFT" ;;
      *)
        [[ -z "$key" ]] || fail "shortcut must contain exactly one main key"
        key="$(canonical_key "$token")"
        continue
        ;;
    esac

    [[ -z "${seen[$modifier]:-}" ]] || fail "$modifier is repeated"
    seen[$modifier]=1
  done

  [[ -n "$key" ]] || fail "shortcut needs a main key"
  for modifier in SUPER CTRL ALT SHIFT; do
    [[ -z "${seen[$modifier]:-}" ]] || modifiers+=("$modifier")
  done
  normalized=("${modifiers[@]}" "$key")
  local joined="${normalized[0]}"
  for token in "${normalized[@]:1}"; do
    joined+=" + $token"
  done
  printf '%s\n' "$joined"
}

modmask() {
  local shortcut="$1" mask=0
  [[ "$shortcut" != *SUPER* ]] || ((mask += 64))
  [[ "$shortcut" != *CTRL* ]] || ((mask += 4))
  [[ "$shortcut" != *ALT* ]] || ((mask += 8))
  [[ "$shortcut" != *SHIFT* ]] || ((mask += 1))
  printf '%s\n' "$mask"
}

lua_quote() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  printf '"%s"' "$value"
}

validate_owner() {
  [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]] || fail "invalid owner token"
}

check_conflict() {
  local shortcut="$1" bindings="" conflicts=""

  bindings="$("$hyprctl_bin" binds -j 2>/dev/null)" ||
    fail "cannot read Hyprland bindings"
  "$jq_bin" -e 'type == "array"' >/dev/null <<< "$bindings" ||
    fail "Hyprland returned invalid binding data"

  conflicts="$(
    # The jq program must remain literal shell text.
    # shellcheck disable=SC2016
    "$jq_bin" -r \
      --arg key "${shortcut##* + }" \
      --argjson mask "$(modmask "$shortcut")" \
      --arg description "$DESCRIPTION" '
        .[] |
        select(
          (.submap // "") == "" and
          .modmask == $mask and
          ((.key // "") | ascii_downcase) == ($key | ascii_downcase) and
          .description != $description
        ) |
        "\(.description // "unnamed binding") [\(.key)]"
      ' <<< "$bindings"
  )"
  [[ -z "$conflicts" ]] ||
    fail "shortcut already belongs to: ${conflicts//$'\n'/, }"
}

apply_binding() {
  local shortcut owner="$2" lua result
  validate_owner "$owner"
  shortcut="$(normalize_shortcut "$1")"
  check_conflict "$shortcut"

  lua="
local state = rawget(_G, $(lua_quote "$STATE"))
local keys = $(lua_quote "$shortcut")
local owner = $(lua_quote "$owner")
if type(state) == \"table\" and state.handle ~= nil then
  state.handle:unbind()
end
hl.unbind(keys)
local handle = hl.bind(keys, hl.dsp.global($(lua_quote "$ACTION")), {
  description = $(lua_quote "$DESCRIPTION")
})
if handle == nil then error(\"Wispr Flow could not create the binding\") end
rawset(_G, $(lua_quote "$STATE"), {
  handle = handle, keys = keys, owner = owner
})
"
  result="$("$hyprctl_bin" eval "$lua" 2>&1)" ||
    fail "Hyprland rejected the Wispr Flow binding: $result"
  [[ "$result" == "ok" ]] || fail "Hyprland binding update failed: $result"
  printf '==> Wispr Flow app binding applied: %s\n' "$shortcut"
}

remove_binding() {
  local owner="$1" lua result
  validate_owner "$owner"
  lua="
local state = rawget(_G, $(lua_quote "$STATE"))
if type(state) == \"table\" and state.owner == $(lua_quote "$owner") then
  if state.handle ~= nil then
    state.handle:unbind()
  end
  rawset(_G, $(lua_quote "$STATE"), nil)
end
"
  result="$("$hyprctl_bin" eval "$lua" 2>&1)" ||
    fail "Hyprland rejected the binding removal: $result"
  [[ "$result" == "ok" ]] || fail "Hyprland binding removal failed: $result"
  printf '==> Wispr Flow app binding disabled\n'
}

case "${1:-}" in
  apply)
    (($# == 3)) || { usage >&2; exit 2; }
    command -v "$hyprctl_bin" >/dev/null 2>&1 || fail "hyprctl is required"
    command -v "$jq_bin" >/dev/null 2>&1 || fail "jq is required"
    command -v flock >/dev/null 2>&1 || fail "flock is required"
    exec 9<"$LOCK_FILE"
    flock 9
    apply_binding "$2" "$3"
    ;;
  remove)
    (($# == 2)) || { usage >&2; exit 2; }
    command -v "$hyprctl_bin" >/dev/null 2>&1 || fail "hyprctl is required"
    command -v flock >/dev/null 2>&1 || fail "flock is required"
    exec 9<"$LOCK_FILE"
    flock 9
    remove_binding "$2"
    ;;
  -h | --help | help)
    usage
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
