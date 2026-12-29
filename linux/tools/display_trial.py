"""Display confirmation transaction, independent of the shell UI.

The compositor adapter must supply bounded, idempotent apply/restore and an
atomic persist callback. No monitor commands are wired until Stage 11C.2.
The watchdog must run outside Quickshell and be armed before live apply.
"""
import json
import math
import os
from pathlib import Path
import secrets
import stat
import time
from deploy import atomic_json, lock, read_json, state_file


class DisplayTrial:
    def __init__(self, directory, clock=time.monotonic):
        self.directory = Path(directory)
        self.directory.mkdir(mode=0o700, exist_ok=True)
        info = self.directory.lstat()
        if (not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid()
                or stat.S_IMODE(info.st_mode) != 0o700):
            raise ValueError("Unsafe display trial directory")
        self.path = self.directory / "display-trial.json"
        self.clock = clock

    def _read(self):
        return read_json(self.path)

    def _clear(self):
        state_file(self.path).unlink()

    def _restore(self, trial, restore):
        restore(trial["before"])
        self._clear()  # retain journal on restoration failure

    def begin(self, before, candidate, apply, restore, *, arm_watchdog, seconds=15):
        if not math.isfinite(seconds) or not 1 <= seconds <= 60:
            raise ValueError("Invalid display confirmation timeout")
        # Strict JSON copy prevents callers mutating the stored snapshots.
        before, candidate = [json.loads(json.dumps(x, allow_nan=False)) for x in (before, candidate)]
        with lock(self.directory):
            if self._read() is not None:
                raise ValueError("A display trial is already pending")
            trial = {"token": secrets.token_hex(16), "before": before,
                     "candidate": candidate, "deadline": self.clock() + seconds}
            atomic_json(self.path, trial)
            try:
                # Callback must establish that the separate watchdog is active.
                arm_watchdog(trial["token"])
                apply(candidate)
            except BaseException:
                self._restore(trial, restore)
                raise
            return trial["token"]

    def confirm(self, token, persist, restore):
        with lock(self.directory):
            trial = self._read()
            if not trial or trial["token"] != token:
                return False
            if self.clock() >= trial["deadline"]:
                self._restore(trial, restore)
                return False
            try:
                persist(trial["candidate"])
            except BaseException:
                self._restore(trial, restore)
                raise
            self._clear()
            return True

    def cancel(self, token, restore):
        with lock(self.directory):
            trial = self._read()
            if not trial or trial["token"] != token:
                return False
            self._restore(trial, restore)
            return True

    def expire(self, restore, token=None):
        with lock(self.directory):
            trial = self._read()
            if trial and (token is None or trial["token"] == token) and self.clock() >= trial["deadline"]:
                self._restore(trial, restore)
                return True
            return False

    def watch(self, token, restore, *, sleep=time.sleep):
        """Separate adapter process polls the journal, even if settings exits."""
        while True:
            try:
                trial = self._read()
                if not trial or trial["token"] != token:
                    return
                if self.expire(restore, token):
                    return
            except BlockingIOError:
                pass
            sleep(0.2)
