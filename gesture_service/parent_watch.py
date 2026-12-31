"""Notices when the game that started this app has ended, even if it crashed."""

import os
import sys
import time

CHECK_EVERY_S = 1.0
_SYNCHRONIZE = 0x00100000
_STILL_RUNNING = 0x102  # WAIT_TIMEOUT: the process has not finished


class GameWatch:
    def __init__(self, pid: int):
        """pid 0 = nothing to watch (started by hand)."""
        self._pid = pid
        self._checked_at = 0.0
        self._running = True
        self._handle = None
        if pid and sys.platform == "win32":
            import ctypes

            self._kernel = ctypes.WinDLL("kernel32", use_last_error=True)
            self._kernel.OpenProcess.restype = ctypes.c_void_p
            self._kernel.WaitForSingleObject.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
            # Holding the handle means the number can never be mistaken for a newer program.
            self._handle = self._kernel.OpenProcess(_SYNCHRONIZE, False, pid)

    def is_running(self) -> bool:
        if not self._pid:
            return True
        if time.monotonic() - self._checked_at >= CHECK_EVERY_S:
            self._checked_at = time.monotonic()
            self._running = self._ask()
        return self._running

    def _ask(self) -> bool:
        if sys.platform == "win32":
            return bool(self._handle) and self._kernel.WaitForSingleObject(self._handle, 0) == _STILL_RUNNING
        try:
            os.kill(self._pid, 0)
        except ProcessLookupError:
            return False
        except PermissionError:
            pass
        return True
