#!/usr/bin/env bash
# ==============================================================================
# Kitty Session Picker & Manager
# Inspired by Christian Arzu (linkarzu/dotfiles-latest)
#
# Features:
# - Lists live open sessions and saved session files in one unified fzf menu
# - Displays active session indicator, tab counts, and working directories
# - Vim-like Normal / Insert modes (Linkarzu style)
# - Interactive preview pane showing live session tabs or session file definitions
# - Actions:
#     Enter:  Switch to / launch selected session
#     d / C-d: Close running session (action close_session)
#     Esc:    Toggle mode / close overlay
# ==============================================================================

set -euo pipefail

SCRIPT_PATH="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/$(basename -- "${BASH_SOURCE[0]}")"

# ------------------------------------------------------------------------------
# Dependency Check
# ------------------------------------------------------------------------------
for cmd in fzf jq kitty; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    printf 'kitty-session-picker: error: required command not found: %s\n' "$cmd" >&2
    exit 1
  fi
done

# ------------------------------------------------------------------------------
# Locate Kitty Unix Socket
# ------------------------------------------------------------------------------
get_kitty_socket() {
  if [[ -n "${KITTY_LISTEN_ON:-}" ]]; then
    local sock_path="${KITTY_LISTEN_ON#unix:}"
    if [[ -S "$sock_path" ]]; then
      printf '%s\n' "$sock_path"
      return 0
    fi
  fi

  # Check standard Kitty socket locations for current user
  local s
  for s in "/tmp/kitty-${USER}-"* "/tmp/kitty-${USER}" /tmp/kitty-*; do
    if [[ -S "$s" ]]; then
      printf '%s\n' "$s"
      return 0
    fi
  done
  return 1
}

KITTY_SOCKET="$(get_kitty_socket || true)"
if [[ -z "$KITTY_SOCKET" ]]; then
  printf 'kitty-session-picker: error: no Kitty unix socket found in /tmp (remote control not enabled?)\n' >&2
  exit 1
fi

kitty_cmd() {
  kitty @ --to "unix:${KITTY_SOCKET}" "$@"
}

# ------------------------------------------------------------------------------
# Preview Handler (Called by fzf --preview)
# ------------------------------------------------------------------------------
if [[ "${1:-}" == "--preview" ]]; then
  item_type="${2:-}"
  target="${3:-}"
  session_name="${4:-}"

  c_bold=$'\033[1m'
  c_cyan=$'\033[1;36m'
  c_green=$'\033[1;32m'
  c_yellow=$'\033[1;33m'
  c_dim=$'\033[90m'
  c_reset=$'\033[0m'

  if [[ "$item_type" == "running" ]]; then
    printf '%b● Live Session: %b%s%b\n\n' "$c_green" "$c_bold" "$session_name" "$c_reset"

    # Query windows in this session
    kitty_cmd ls 2>/dev/null | jq -r --arg sname "$session_name" '
      def is_match:
        if $sname == "(default)" then (.session_name == null or .session_name == "")
        else .session_name == $sname end;

      [
        .[] as $os
        | $os.tabs[] as $tab
        | {
            id: $tab.id,
            title: $tab.title,
            is_active: $tab.is_active,
            windows: [
              $tab.windows[]?
              | select(is_match)
              | {
                  title: .title,
                  cwd: (.env.PWD // .cwd // ""),
                  cmd: ((.foreground_processes[0]?.cmdline | join(" ")) // .cmdline[0] // "")
                }
            ]
          }
        | select(.windows | length > 0)
      ]
      | if length == 0 then "No active windows found."
        else
          .[]
          | "Tab: " + .title + (if .is_active then " [active]" else "" end) + "\n" +
            ( .windows | map("  └─ " + .title + " (" + .cwd + ")" + (if .cmd != "" then " → " + .cmd else "" end)) | join("\n") )
        end
    '

    # If there is also a saved session file, preview its head
    sess_file="$HOME/.config/kitty/sessions/${session_name}.kitty-session"
    if [[ -f "$sess_file" ]]; then
      printf '\n%b--- Session File: %s ---%b\n' "$c_dim" "$(basename "$sess_file")" "$c_reset"
      head -n 25 "$sess_file"
    fi
    exit 0
  fi

  if [[ "$item_type" == "saved" ]]; then
    printf '%b📁 Saved Session File: %b%s%b\n' "$c_yellow" "$c_bold" "$session_name" "$c_reset"
    printf '%bPath: %s%b\n\n' "$c_dim" "$target" "$c_reset"
    if [[ -f "$target" ]]; then
      cat -n "$target" | head -n 60
    else
      printf 'File not found: %s\n' "$target"
    fi
    exit 0
  fi

  printf 'No preview available.\n'
  exit 0
fi

# ------------------------------------------------------------------------------
# Auto-close Unused Blank Startup Tabs
# ------------------------------------------------------------------------------
close_blank_initial_tabs() {
  local blank_tab_ids=()
  mapfile -t blank_tab_ids < <(kitty_cmd ls 2>/dev/null | jq -r '
    [
      .[] as $os
      | $os.tabs[] as $tab
      | select(
          ($tab.windows | length == 1) and
          ($tab.windows[0].session_name == null or $tab.windows[0].session_name == "") and
          ($tab.windows[0].at_prompt == true or $tab.windows[0].title == "~") and
          (($tab.windows[0].foreground_processes | length) <= 1)
        )
      | $tab.id
    ] | .[]
  ')

  for tid in "${blank_tab_ids[@]}"; do
    [[ -n "$tid" ]] || continue
    kitty_cmd close-tab --match "id:${tid}" >/dev/null 2>&1 || true
  done
}

# ------------------------------------------------------------------------------
# Build Session Menu Rows
# ------------------------------------------------------------------------------
build_menu_rows() {
  local sessions_dir="$HOME/.config/kitty/sessions"
  local open_json=""
  open_json="$(kitty_cmd ls 2>/dev/null || echo '[]')"

  # Extract live sessions TSV (only actual named sessions, exactly like Linkarzu)
  local live_tsv=""
  live_tsv="$(printf '%s' "$open_json" | jq -r '
    [
      .[] as $os
      | $os.tabs[] as $tab
      | $tab.windows[]?
      | select(.session_name != null and .session_name != "")
      | {
          session_name: .session_name,
          pwd: (.env.PWD // .cwd // ""),
          is_active: (($os.is_focused // false) and ($tab.is_focused // false) and (.is_focused // false)),
          last_focused_at: (.last_focused_at // 0),
          tab_id: $tab.id
        }
    ]
    | group_by(.session_name)
    | map({
        session_name: .[0].session_name,
        raw_name: .[0].session_name,
        is_active: (map(.is_active) | any),
        last_focused_at: (map(.last_focused_at) | max),
        pwd: .[0].pwd,
        tab_count: (map(.tab_id) | unique | length)
      })
    | sort_by(-.last_focused_at)
    | .[]
    | [.session_name, .raw_name, (.is_active|tostring), (.last_focused_at|tostring), (.tab_count|tostring), .pwd]
    | @tsv
  ')"

  declare -A seen_sessions=()

  # Colors for menu lines
  local c_reset=$'\033[0m'
  local c_bold=$'\033[1m'
  local c_active=$'\033[1;32m'
  local c_running=$'\033[1;36m'
  local c_saved=$'\033[1;33m'
  local c_dim=$'\033[90m'

  # 1. Output Live Sessions
  if [[ -n "$live_tsv" ]]; then
    while IFS=$'\t' read -r display_name raw_name is_active last_focused tab_count cwd; do
      [[ -z "$display_name" ]] && continue
      seen_sessions["$raw_name"]=1
      seen_sessions["$display_name"]=1

      local badge
      local name_color
      if [[ "$is_active" == "true" ]]; then
        badge="${c_active}● ACTIVE ${c_reset}"
        name_color="${c_active}"
      else
        badge="${c_running}○ RUNNING${c_reset}"
        name_color="${c_running}"
      fi

      local short_cwd="${cwd/#$HOME/~}"
      local tabs_label="${c_dim}${tab_count} tab(s)${c_reset}"
      local pretty
      printf -v pretty '%b %b%-18s%b  %-18b %b%s%b' "$badge" "$name_color$c_bold" "$display_name" "$c_reset" "$tabs_label" "$c_dim" "$short_cwd" "$c_reset"

      # TSV format: type \t target \t session_name \t pretty_display
      printf 'running\t%s\t%s\t%s\n' "$raw_name" "$display_name" "$pretty"
    done <<< "$live_tsv"
  fi

  # 2. Output Saved Sessions from disk (not currently running)
  if [[ -d "$sessions_dir" ]]; then
    for s_file in "$sessions_dir"/*.kitty-session; do
      [[ -f "$s_file" ]] || continue
      local fname
      fname="$(basename "$s_file" .kitty-session)"

      # Skip if already listed as a running session
      if [[ -n "${seen_sessions[$fname]:-}" ]]; then
        continue
      fi

      local start_cwd
      start_cwd="$(sed -nE 's/^[[:space:]]*cd[[:space:]]+//p' "$s_file" | head -n1 | sed -E 's/^"(.*)"$/\1/')"
      [[ -n "$start_cwd" ]] || start_cwd="(configured directory)"
      local short_start_cwd="${start_cwd/#$HOME/~}"

      local badge="${c_saved}+ SAVED  ${c_reset}"
      local pretty
      printf -v pretty '%b %b%-18s%b  %-18b %b%s%b' "$badge" "$c_bold" "$fname" "$c_reset" "${c_dim}[saved]${c_reset}" "$c_dim" "$short_start_cwd" "$c_reset"

      printf 'saved\t%s\t%s\t%s\n' "$s_file" "$fname" "$pretty"
    done
  fi
}

# ------------------------------------------------------------------------------
# Modal Interactive Loop (Vim normal / insert modes)
# ------------------------------------------------------------------------------
mode="insert"

while true; do
  menu_lines="$(build_menu_rows || true)"
  if [[ -z "$menu_lines" ]]; then
    printf 'No Kitty sessions or saved session files found.\n' >&2
    exit 0
  fi

  fzf_out=""
  fzf_rc=0

  if [[ "$mode" == "normal" ]]; then
    # Normal Mode: vim navigation (j/k), d to close, enter to open, i to insert
    set +e
    fzf_out="$(
      printf '%s\n' "$menu_lines" | fzf \
        --ansi --reverse --height=100% \
        --no-clear \
        --with-nth=4 \
        --delimiter=$'\t' \
        --prompt='Kitty Sessions [NORMAL] > ' \
        --header='j/k: Move · Enter: Switch · d: Close session · i: Insert mode · Esc: Quit' \
        --expect=enter,d,i,esc,q \
        --disabled \
        --bind 'j:down,k:up' \
        --bind 'enter:accept,d:accept,i:accept' \
        --bind 'esc:abort,q:abort' \
        --preview="\"${SCRIPT_PATH}\" --preview {1} {2} {3}" \
        --preview-window='right,45%,wrap,border-left'
    )"
    fzf_rc=$?
    set -e
  else
    # Insert Mode: type to filter, enter to open, esc to normal mode, ctrl-d to close
    set +e
    fzf_out="$(
      printf '%s\n' "$menu_lines" | fzf \
        --ansi --reverse --height=100% \
        --no-clear \
        --with-nth=4 \
        --delimiter=$'\t' \
        --prompt='Kitty Sessions [INSERT] > ' \
        --header='Type to filter · Enter: Switch · Ctrl-D: Close session · Esc: Normal mode' \
        --expect=enter,ctrl-d,esc \
        --bind 'enter:accept,ctrl-d:accept' \
        --bind 'esc:abort' \
        --preview="\"${SCRIPT_PATH}\" --preview {1} {2} {3}" \
        --preview-window='right,45%,wrap,border-left'
    )"
    fzf_rc=$?
    set -e
  fi

  if [[ $fzf_rc -ne 0 && -z "$fzf_out" ]]; then
    key="esc"
    selected_row=""
  else
    key="$(printf '%s\n' "$fzf_out" | head -n1)"
    selected_row="$(printf '%s\n' "$fzf_out" | sed -n '2p' || true)"
  fi

  item_type=""
  target=""
  session_name=""
  if [[ -n "$selected_row" ]]; then
    item_type="$(printf '%s' "$selected_row" | awk -F'\t' '{print $1}')"
    target="$(printf '%s' "$selected_row" | awk -F'\t' '{print $2}')"
    session_name="$(printf '%s' "$selected_row" | awk -F'\t' '{print $3}')"
  fi

  # Mode toggling
  if [[ "$mode" == "insert" && "$key" == "esc" ]]; then
    mode="normal"
    continue
  fi

  if [[ "$mode" == "normal" && ("$key" == "esc" || "$key" == "q") ]]; then
    exit 0
  fi

  if [[ "$mode" == "normal" && "$key" == "i" ]]; then
    mode="insert"
    continue
  fi

  if [[ -z "$item_type" || -z "$target" ]]; then
    if [[ "$mode" == "normal" ]]; then
      exit 0
    fi
    mode="normal"
    continue
  fi

  # Action: Close session
  if [[ "$key" == "d" || "$key" == "ctrl-d" ]]; then
    if [[ "$item_type" == "running" ]]; then
      kitty_cmd action close_session "$session_name" >/dev/null 2>&1 || true
    fi
    continue
  fi

  # Action: Switch to or launch session
  if [[ "$key" == "enter" ]]; then
    if [[ "$item_type" == "running" ]]; then
      kitty_cmd action goto_session "$target"
    else
      # Saved session file: goto_session loads the file and focuses it
      kitty_cmd action goto_session "$target"
    fi
    # Automatically close any initial blank terminal left over from Kitty startup
    close_blank_initial_tabs
    exit 0
  fi

  if [[ "$mode" == "insert" ]]; then
    mode="normal"
    continue
  fi

  exit 0
done
