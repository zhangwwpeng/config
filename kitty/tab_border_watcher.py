# pyright: reportMissingImports=false
"""Show the window border only while the OS window has more than one tab.

kitty draws window borders per split and has no condition on the tab count, so
this watcher switches the border color to the terminal background while a
single tab is open and back to the accent color once a second tab appears.

`on_tab_bar_dirty` fires for far more than tab creation: every tab title
change counts too. And `set-colors` itself marks the tab bar dirty
(kitty/colors.py: patch_colors -> mark_tab_bar_dirty -> watcher), so calling it
unconditionally means a hot loop. Skip by comparing against the configured
border colour, not by memoising: a memo survives `load_config_file` (the
kitty_mod+u/y tabbar-position hotkeys reload all of kitty.conf), but the
reload resets active_border_color/inactive_border_color back to kitty.conf
values, so a memo-based watcher never re-applies after switching the tab bar
position - the border disappears and stays gone.

kitty >= 0.51 additionally needs `--configured`: without it, set-colors
silently ignores border colors.

"""

from typing import Any

from kitty.boss import Boss
from kitty.fast_data_types import get_options
from kitty.window import Window

BORDER_ON = "#6c6180"
BORDER_OFF = "#232922"


_applying = False


def _apply(boss: Boss, window: Window, tab_manager: Any) -> None:
    global _applying
    color = BORDER_ON if len(tab_manager.tabs) > 1 else BORDER_OFF
    current = get_options().active_border_color
    current = current.as_sharp.lower() if current else ""
    if _applying or current == color.lower():
        return
    _applying = True
    try:
        boss.call_remote_control(
            window,
            ("set-colors", "--all", "--configured", f"active_border_color={color}", f"inactive_border_color={color}"),
        )
    except Exception:
        # Retry naturally on the next tab-bar event: retrying from inside the
        # same dirty cycle turns a single failure into a hot loop.
        pass
    finally:
        _applying = False


def on_tab_bar_dirty(boss: Boss, window: Window, data: dict[str, Any]) -> None:
    tab_manager = data.get("tab_manager")
    if tab_manager is None:
        return
    _apply(boss, window, tab_manager)
