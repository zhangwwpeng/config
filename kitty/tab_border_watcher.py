# pyright: reportMissingImports=false
"""Show window borders while any OS window in the instance has multiple tabs.

kitty draws window borders per split and has no condition on the tab count, so
this watcher uses the accent color across the instance when any OS window has
multiple tabs, and the terminal background otherwise.

During session startup, a new OS window can mark its tab bar dirty before
kitty adds its tab manager to the instance map. Include that manager in the
instance-wide decision.

Close watchers can run before kitty removes the closing tab or OS window.
Recompute once after the close, using the remaining instance layout.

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
from kitty.fast_data_types import add_timer, get_options
from kitty.window import Window

BORDER_ON = "#6c6180"
BORDER_OFF = "#232922"


_applying = False


def _apply(
    boss: Boss,
    window: Window | None,
    tab_manager: Any = None,
    *,
    closing_os_window_id: int | None = None,
) -> None:
    global _applying
    if _applying:
        return
    _applying = True
    try:
        tab_managers = boss.os_window_map
        os_window_id = getattr(tab_manager, "os_window_id", None)
        if os_window_id is not None and os_window_id not in tab_managers:
            tab_managers = {**tab_managers, os_window_id: tab_manager}
        has_multiple_tabs = any(
            len(manager.tabs) > 1
            for manager_id, manager in tab_managers.items()
            if manager_id != closing_os_window_id
        )
        color = BORDER_ON if has_multiple_tabs else BORDER_OFF
        options = get_options()
        if all(
            current is not None and current.as_sharp.lower() == color
            for current in (options.active_border_color, options.inactive_border_color)
        ):
            return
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
    try:
        _apply(boss, window, data.get("tab_manager"))
    except Exception:
        pass


def on_close(boss: Boss, window: Window, data: dict[str, Any]) -> None:
    try:
        reason = data.get("reason")
        if reason not in ("os_window", "window"):
            return
        closing_os_window_id = getattr(window, "os_window_id", None) if reason == "os_window" else None

        def reapply(_timer_id: int) -> None:
            try:
                _apply(boss, boss.active_window, closing_os_window_id=closing_os_window_id)
            except Exception:
                pass

        add_timer(reapply, 0.05, False)
    except Exception:
        pass
