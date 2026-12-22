#!/usr/bin/env python3
"""Silent iTerm2 terminal-state writer for Claude Code hooks.

Usage: terminal-state.py <working|waiting|done|blocked>
State comes only from argv. The Claude session_id is read from hook JSON on
stdin and used as a sanitised tab-state filename. Nothing is written to stdout
or stderr and the process always exits 0.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

STATES = {
    "working": ("working", "#56B4E9", "\u25d0", "working"),
    "waiting": ("waiting", "#E69F00", "\u25b2", "waiting"),
    "done": ("done", "#009E73", "\u2714", "done"),
    "blocked": ("error", "#D55E00", "\u25a0", "blocked"),
}
SID_RE = re.compile(r"^[A-Za-z0-9-]{1,64}$")
TEXT_COLOR = "#D5D9E0"


def state_root():
    base = os.environ.get("XDG_STATE_HOME")
    if not base:
        base = os.path.join(os.path.expanduser("~"), ".local", "state")
    return os.path.join(base, "gnovoa")


def is_link(path):
    try:
        return os.path.islink(path)
    except OSError:
        return True


def safe_dir(path, mode=0o700):
    if os.path.lexists(path):
        if is_link(path) or not os.path.isdir(path):
            return False
        try:
            os.chmod(path, mode)
        except OSError:
            return False
        return True
    try:
        os.mkdir(path, mode)
        os.chmod(path, mode)
        return True
    except OSError:
        return False


def read_session_id():
    try:
        raw = sys.stdin.buffer.read(65537)
        if not raw or len(raw) > 65536:
            return None
        data = json.loads(raw.decode("utf-8", "strict"))
        if not isinstance(data, dict):
            return None
        sid = data.get("session_id")
        if not isinstance(sid, str) or not SID_RE.match(sid):
            return None
        return sid
    except Exception:
        return None


def write_tab_file(state, sid):
    root = state_root()
    tabs = os.path.join(root, "tabs")
    if not safe_dir(root) or not safe_dir(tabs):
        return
    target = os.path.join(tabs, sid)
    if is_link(target):
        return
    tmp_path = None
    try:
        fd, tmp_path = tempfile.mkstemp(prefix=".tab-", dir=tabs)
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "w", encoding="ascii") as handle:
            handle.write(state)
        if is_link(target):
            os.unlink(tmp_path)
            tmp_path = None
            return
        os.replace(tmp_path, target)
        tmp_path = None
        os.chmod(target, 0o600)
    except Exception:
        if tmp_path:
            try:
                os.unlink(tmp_path)
            except OSError:
                pass


def find_it2():
    home = os.path.expanduser("~")
    for candidate in (
        os.path.join(home, ".config", "iterm2", "it2"),
        "/Applications/iTerm.app/Contents/Resources/utilities/it2",
    ):
        if os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return candidate
    return shutil.which("it2")


def call_it2(args):
    it2 = find_it2()
    if not it2:
        return
    try:
        subprocess.run(
            [it2] + args,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=2,
            check=False,
        )
    except Exception:
        pass


def update_iterm(state):
    status, color, symbol, word = STATES[state]
    session = os.environ.get("ITERM_SESSION_ID", "")
    session_args = []
    if session and re.match(r"^[A-Za-z0-9:._-]{1,128}$", session):
        session_args = ["--session", session]
    call_it2(
        ["session", "set-var", "user.tabTitle", symbol]
        + session_args
    )
    call_it2(
        [
            "session",
            "set-status",
            "--status",
            status,
            "--dot-color",
            color,
            "--text-color",
            TEXT_COLOR,
            "--detail",
            word,
        ]
        + session_args
    )


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in STATES:
        return
    state = sys.argv[1]
    sid = read_session_id()
    if sid is None:
        return
    write_tab_file(state, sid)
    update_iterm(state)


try:
    main()
except BaseException:
    pass
sys.exit(0)
