#!/usr/bin/env bash
# Toggle Kitty's tab bar visibility to reclaim full terminal height.
set -euo pipefail

get_kitty_target() {
  if [[ -n "${KITTY_LISTEN_ON:-}" ]]; then
    printf '%s\n' "$KITTY_LISTEN_ON"
    return 0
  fi

  local s
  for s in "/tmp/kitty-${USER}-"* "/tmp/kitty-${USER}" /tmp/kitty-*; do
    if [[ -S "$s" ]]; then
      printf 'unix:%s\n' "$s"
      return 0
    fi
  done
  return 1
}

target="$(get_kitty_target || true)"
if [[ -z "$target" ]]; then
  printf 'toggle-tab-bar: error: no Kitty remote control socket found\n' >&2
  exit 1
fi

# Track toggle state per Kitty instance so restarts never leave a stale flag.
if [[ -n "${KITTY_PID:-}" ]]; then
  state_key="$KITTY_PID"
elif [[ "$target" == unix:* ]]; then
  state_key="${target##*/}"
else
  state_key="$PPID"
fi
state_file="/tmp/kitty-tab-bar-hidden-${state_key//[^a-zA-Z0-9._-]/_}"

if [[ -f "$state_file" ]]; then
  # Call load-config twice on restore: Kitty's apply_new_options() runs
  # tm.resize() before tm.apply_options() flips tab_bar_hidden, so a single
  # reload leaves the viewport at full height until the next resize/reload.
  kitten @ --to "$target" load-config --ignore-overrides
  kitten @ --to "$target" load-config --ignore-overrides
  rm -f "$state_file"
else
  kitten @ --to "$target" load-config --override tab_bar_style=hidden
  touch "$state_file"
fi
