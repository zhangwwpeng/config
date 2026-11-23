"""Log the Python stack when Kitty's main loop stops responding."""

import os
import sys
import threading
import time
from pathlib import Path

from kitty.fast_data_types import add_timer
from kitty.utils import log_error

LOG_PATH = Path(os.environ.get('KITTY_HANG_LOG', Path.home() / 'Library/Logs/kitty-hang.log'))
HEARTBEAT_INTERVAL = 0.25
STALL_SECONDS = 2.0
STACK_LIMIT = 32

_last_beat = time.monotonic()


def _heartbeat(timer_id: int | None) -> None:
    global _last_beat
    _last_beat = time.monotonic()


def _write(message: str) -> None:
    timestamp = time.strftime('%Y-%m-%d %H:%M:%S %z')
    flags = os.O_WRONLY | os.O_CREAT | os.O_APPEND | os.O_NOFOLLOW
    try:
        with os.fdopen(os.open(LOG_PATH, flags, 0o600), 'a', encoding='utf-8') as log:
            log.write(f'{timestamp} kitty[{os.getpid()}] {message}\n')
    except OSError as err:
        log_error(f'Kitty hang log: {err}')


def _watch(main_thread_id: int) -> None:
    reported_beat = None
    while True:
        time.sleep(HEARTBEAT_INTERVAL)
        beat = _last_beat
        elapsed = time.monotonic() - beat
        if beat == reported_beat or elapsed < STALL_SECONDS:
            continue
        frame = sys._current_frames().get(main_thread_id)
        if _last_beat != beat:
            continue
        reported_beat = beat
        lines = [f'main loop stalled for {elapsed:.2f}s (innermost frame first)']
        for _ in range(STACK_LIMIT):
            if frame is None:
                break
            code = frame.f_code
            lines.append(f'  {code.co_filename}:{frame.f_lineno} in {code.co_name}')
            frame = frame.f_back
        if len(lines) == 1:
            lines.append('  No Python frames. Use macOS sample for the native stack.')
        del frame
        _write('\n'.join(lines))


# Watcher modules are loaded on the main thread and cached for the process.
_write('hang watchdog started')
add_timer(_heartbeat, HEARTBEAT_INTERVAL, True)
threading.Thread(target=_watch, args=(threading.get_ident(),), name='kitty-hang-watchdog', daemon=True).start()
