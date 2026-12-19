<div align="center">

# Kitty Configuration

Minimalist, Wayland-tuned [Kitty](https://sw.kovidgoyal.net/kitty/) terminal configuration featuring dynamic theming, Monaspice Nerd Font ligatures, a custom session-isolated powerline tab bar, and a modal `fzf` session manager.

![Display](https://img.shields.io/badge/Display-Wayland-ffb77e?style=flat-square&labelColor=19120c)
![Shell](https://img.shields.io/badge/Shell-Fish-e3c0a6?style=flat-square&labelColor=19120c)
![Font](https://img.shields.io/badge/Font-Monaspice_NF-c5cb96?style=flat-square&labelColor=19120c)
![Branch](https://img.shields.io/badge/Branch-arch-ffb77e?style=flat-square&labelColor=19120c)

[Preview](#preview) | [Overview](#overview) | [Palette](#active-color-palette) | [Session Manager](#session-manager) | [Structure](#repository-structure) | [Keybindings](#keybindings) | [Installation](#installation)

---

## Preview

<img src="./Sample/preview.jpg" alt="Kitty configuration preview" width="100%" />

<sub>Kitty running Neovim (LazyVim), Fyzenor with Kitty Graphics previews, and cava under Wayland.</sub>

---

## Overview

| Area | Configuration |
| :---: | :---: |
| **Typography** | `MonaspiceNe Nerd Font` (regular/bold) and `MonaspiceRn Nerd Font` (italic/bold italic) at `14.0pt` with `+calt`, `+liga`, and `+ss01..+ss09` |
| **Cell Tuning** | `cell_height 112%`, `underline_position -1`, `underline_thickness 150%`, `disable_ligatures cursor` |
| **Cursor & Scroll** | Block cursor (no blink), smooth cursor trail (`trail 2`, decay `0.1 0.7`), `pixel_scroll`, `momentum_scroll 0.96`, `10000` scrollback lines |
| **Window & Glass** | `1400x800` default size, `1.5px` minimal borders, `10px` radius, `8px` margin (`0px` single window), `14px` padding, `0.65` opacity, blur enabled |
| **Tab Bar** | Bottom-aligned custom rounded powerline bar (`tab_bar.py`) with per-session isolation (`session:~`) and active session badge |
| **Wayland & Shell** | `linux_display_server wayland`, `sync_to_monitor yes`, `repaint_delay 6`, `input_delay 1`, Fish shell, `nvim` editor |
| **Remote Control** | `allow_remote_control yes` listening on `unix:/tmp/kitty-${USER}` for live session management |
| **Behavior** | `copy_on_select yes`, `strip_trailing_spaces smart`, audio/visual bells disabled, URL hover underline |

---

## Active Color Palette

Loaded via `include colors.conf` and designed to swap cleanly with dynamically generated palettes.

| Role | Hex | Notes |
| :---: | :---: | :---: |
| **Background** | `#19120c` | Primary surface and tab bar background |
| **Foreground / Cursor** | `#efdfd6` | Primary text and block cursor |
| **Accent (`color4`)** | `#ffb77e` | Active border, URL highlight, session badge background |
| **Active Tab** | `#ffdcc3` / `#6c3a07` | Foreground / background |
| **Inactive Tab** | `#d6c3b6` / `#51443b` | Foreground / background |
| **Selection** | `#422c1a` / `#e3c0a6` | Foreground / background |
| **Error / Red (`color1`)** | `#ffb4ab` | Bright red accent |
| **Green (`color2`)** | `#c5cb96` | Muted green accent |

---

## Session Manager

`scripts/kitty-session-picker.sh` provides a tmux-like session switcher inside a Kitty overlay, inspired by Christian Arzu's (`linkarzu`) workflow.

| Feature | Behavior |
| :---: | :---: |
| **Unified List** | Combines live open sessions (`ACTIVE` / `RUNNING`) and saved `*.kitty-session` files |
| **Live Preview** | Right-hand preview pane displays active tabs, working directories, commands, or session file contents |
| **Modal Interface** | Opens in `NORMAL` mode (`j`/`k` navigate, `Enter` switch/launch, `d` close, `i` filter, `q`/`Esc` quit); in `INSERT` mode, type to filter, `Ctrl + D` closes, `Esc` returns to `NORMAL` |
| **Tab Isolation** | `tab_bar_filter session:~` keeps tabs scoped strictly to the currently active session |
| **Clean Handoff** | Automatically closes unused blank startup tabs after switching to a session |
| **Requirements** | `fzf`, `jq`, and `kitty` with remote control socket enabled |

---

## Repository Structure

| Path | Description |
| :---: | :---: |
| `kitty.conf` | Main configuration (fonts, rendering, opacity, tab bar, keybinds, session aliases) |
| `colors.conf` | Active color definitions included by `kitty.conf` |
| `tab_bar.py` | Custom Python tab bar rendering the session name badge and powerline tabs |
| `scripts/kitty-session-picker.sh` | Interactive `fzf` + `jq` modal session picker and closer |
| `scripts/toggle-tab-bar.sh` | Toggles tab bar visibility (`hidden` / configured) for full-height terminal mode |
| `sessions/` | Saved `*.kitty-session` workspace definitions (`cp`, `fyzenor`, `kitty-config`, `koala`, `lazy-bimbok`, `mini-portfolio`, `nebula-panda`, `pcp`, `pingu`, `start`, `tide-island`, `vigilo`) |
| `Sample/preview.jpg` | Current README preview screenshot |

---

## Keybindings

| Binding | Action |
| :---: | :---: |
| `Ctrl + Shift + F5` | Reload `kitty.conf` without restarting |
| `Ctrl + Shift + =` / `Ctrl + Shift + -` | Increase / decrease font size by `1.5` |
| `Ctrl + Shift + Backspace` | Reset font size to default |
| `Ctrl + Shift + S` | Paste from primary selection |
| `Alt + H / J / K / L` | Navigate neighboring windows (Vim-style) |
| `Ctrl + Left / Right` | Resize window narrower / wider (`3`) |
| `Ctrl + Up / Down` | Resize window taller / shorter (`2`) |
| `Alt + T` | Open new tab in current working directory |
| `Alt + W` | Close current tab |
| `Alt + 1..0` | Jump to tab `1` through `10` |
| `Ctrl + Shift + B` | Toggle tab bar visibility (full terminal height) |
| `kitty_mod + G` or `Ctrl + Space` then `S` | Launch interactive session picker overlay |
| `kitty_mod + /` or `Ctrl + Space` then `/` | Toggle previous / alternate session |
| `Ctrl + Space` then `N` | Open native Kitty `goto_session` browser |

---

## Dependencies

| Category | Packages |
| :---: | :---: |
| **Core** | `kitty`, `fish`, `nvim` |
| **Fonts** | `MonaspiceNe Nerd Font`, `MonaspiceRn Nerd Font` |
| **Session Picker** | `fzf`, `jq` |

---

## Installation

Back up any existing Kitty configuration and clone the `arch` branch into `~/.config/kitty`.

</div>

```bash
mv ~/.config/kitty ~/.config/kitty.old
git clone -b arch https://github.com/Bimbok/kitty.git ~/.config/kitty
```

<div align="center">

Ensure the helper scripts are executable and reload Kitty if it is already running.

</div>

```bash
chmod +x ~/.config/kitty/scripts/*.sh
kitty @ load-config
```

<div align="center">

---

## Notes

| Item | Detail |
| :---: | :---: |
| **Startup Session** | `startup_session` is currently commented out in `kitty.conf`; uncomment to boot directly into a session |
| **Custom Shaders** | `custom_shaders cursor-trail-lightning` is kept commented out for optional experimentation |
| **Color Updates** | `colors.conf` is generated dynamically by [Bimbok/matugen](https://github.com/Bimbok/matugen) (`pkill -SIGUSR1 kitty`) |

---

[Kitty Documentation](https://sw.kovidgoyal.net/kitty/conf/) | [Tab Bar API](https://sw.kovidgoyal.net/kitty/conf/#opt-kitty.tab_bar_style)

</div>
