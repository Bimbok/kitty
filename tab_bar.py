# Custom tab bar for Kitty that draws the session name badge once before the first tab,
# followed by powerline tabs.
# Based on Linkarzu's tab_bar.py (Christian Arzu)
from kitty.fast_data_types import Screen, get_boss, get_options
from kitty.tab_bar import (DrawData, ExtraData, TabBarData, as_rgb,
                           color_as_int, draw_tab_with_powerline,
                           powerline_symbols)

LEFT_ROUND = "\ue0b6"   # 
RIGHT_ROUND = "\ue0b4"  # 

def current_session_name(os_window_id: int) -> str:
    tm = get_boss().os_window_map.get(os_window_id)
    if tm is None:
        return ""
    tab = tm.active_tab
    if tab is None:
        return ""
    return tab.active_session_name or tab.created_in_session_name


def draw_tab(
    draw_data: DrawData,
    screen: Screen,
    tab: TabBarData,
    before: int,
    max_tab_length: int,
    index: int,
    is_last: bool,
    extra_data: ExtraData,
) -> int:
    # Draw session name badge once, before the first tab
    if index == 1:
        sess_name = current_session_name(draw_data.os_window_id)
        bar_bg = as_rgb(color_as_int(draw_data.default_bg))

        if sess_name:
            orig = (
                screen.cursor.fg,
                screen.cursor.bg,
                screen.cursor.bold,
                screen.cursor.italic,
            )
            tab_bg = orig[1]

            opts = get_options()
            # Use color4 (accent blue/cyan) for session badge background
            sess_bg = as_rgb(color_as_int(getattr(opts, "color4", draw_data.default_bg)))
            sess_fg = as_rgb(color_as_int(draw_data.default_bg))

            # Left rounded cap against the tab bar background
            screen.cursor.fg = sess_bg
            screen.cursor.bg = as_rgb(color_as_int(draw_data.default_bg))
            screen.cursor.bold = False
            screen.cursor.italic = False
            screen.draw(LEFT_ROUND)

            screen.cursor.fg = sess_fg
            screen.cursor.bg = sess_bg
            screen.cursor.bold = True
            screen.cursor.italic = False
            screen.draw(f"  {sess_name} ")

            # Draw powerline separator from session badge to first tab
            screen.cursor.bold = False
            screen.cursor.fg = sess_bg
            screen.cursor.bg = tab_bg
            sym = powerline_symbols.get(draw_data.powerline_style, ("", ""))[0]
            screen.draw(sym)
            screen.draw(" ")

            screen.cursor.fg, screen.cursor.bg, screen.cursor.bold, screen.cursor.italic = orig
            before = screen.cursor.x

        else:
            # No session: round the left edge of the first tab itself
            orig = (
                screen.cursor.fg,
                screen.cursor.bg,
                screen.cursor.bold,
                screen.cursor.italic,
            )
            first_tab_bg = orig[1]

            screen.cursor.fg = first_tab_bg
            screen.cursor.bg = bar_bg
            screen.cursor.bold = False
            screen.cursor.italic = False
            screen.draw(LEFT_ROUND)

            screen.cursor.fg, screen.cursor.bg, screen.cursor.bold, screen.cursor.italic = orig
            before = screen.cursor.x

    return draw_tab_with_powerline(
        draw_data, screen, tab, before, max_tab_length, index, is_last, extra_data
    )
