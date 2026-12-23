#!/usr/bin/env bash
# Sanitised cache for the Claude status line. Keys are uat or pr only.
# Usage: scripts/status-cache.sh set <uat|pr> <value> | get <uat|pr>
# Values are stripped of control bytes, written atomically with 0600 inside a
# 0700 state directory, and symlinks are refused. No network.
set -u
exec python3 -B -I - "$@" <<'PY'
import os
import stat
import sys
import tempfile

CONTROL = set(range(0x00, 0x20)) | {0x7F} | set(range(0x80, 0xA0))


def clean(value):
    if isinstance(value, bytes):
        raw = value
    else:
        raw = str(value).encode("utf-8", "surrogatepass")
    out = bytearray()
    for byte in raw:
        if byte in CONTROL:
            continue
        out.append(byte)
    return out.decode("utf-8", "replace")


def fail(msg, code=1):
    sys.stderr.write(msg + "\n")
    raise SystemExit(code)


def is_link(path):
    try:
        return os.path.islink(path)
    except OSError:
        return True


def ensure_dir(path):
    if os.path.lexists(path):
        if is_link(path) or not os.path.isdir(path):
            fail("refusing symlink or non-directory state path")
        os.chmod(path, 0o700)
        return
    os.mkdir(path, 0o700)
    os.chmod(path, 0o700)


def main():
    args = sys.argv[1:]
    if len(args) < 2 or args[0] not in ("set", "get") or args[1] not in ("uat", "pr"):
        fail("usage: status-cache.sh set|get uat|pr [value]")
    action, key = args[0], args[1]
    base = os.environ.get("XDG_STATE_HOME") or os.path.join(
        os.path.expanduser("~"), ".local", "state"
    )
    state = os.path.join(base, "gnovoa")
    if not state.endswith("/gnovoa"):
        fail("invalid state directory")
    status_dir = os.path.join(state, "status")
    target = os.path.join(status_dir, key + ".txt")
    if action == "set":
        if len(args) < 3:
            fail("set needs a value")
        value = clean(" ".join(args[2:]))
        ensure_dir(state)
        ensure_dir(status_dir)
        if is_link(status_dir) or is_link(target):
            fail("refusing symlink")
        fd, tmp = tempfile.mkstemp(prefix=".status-", dir=status_dir)
        try:
            os.fchmod(fd, 0o600)
            with os.fdopen(fd, "wb") as handle:
                handle.write(value.encode("utf-8"))
            if is_link(target):
                os.unlink(tmp)
                fail("refusing symlink")
            os.replace(tmp, target)
            tmp = None
            os.chmod(target, 0o600)
            os.chmod(status_dir, 0o700)
        finally:
            if tmp and os.path.exists(tmp):
                try:
                    os.unlink(tmp)
                except OSError:
                    pass
    else:
        if is_link(state) or is_link(status_dir) or is_link(target):
            return
        try:
            data = open(target, "rb").read()
        except OSError:
            return
        sys.stdout.write(clean(data))


try:
    main()
except SystemExit:
    raise
except BaseException as exc:
    sys.stderr.write("status-cache error\n")
    raise SystemExit(1)
PY
