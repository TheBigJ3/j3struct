"""Runs one render at a time across every agent on this Mac: takes an exclusive lock, runs the command, releases it.
A second caller waits until the first finishes. Wrap every Blender render or bake in it, background or through the
bridge: /opt/homebrew/anaconda3/bin/python3 modeler/tools/render_lock.py -- <command ...>
As a module: `with render_lock.held(): ...`. The lock is the file LOCK; a crashed holder releases it as it exits.
"""
import contextlib
import fcntl
import subprocess
import sys
import time

LOCK = "/tmp/slash-render.lock"


@contextlib.contextmanager
def held():
    with open(LOCK, "w") as handle:
        start = time.time()
        try:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            print("render_lock: another render is running, waiting", file=sys.stderr, flush=True)
            fcntl.flock(handle, fcntl.LOCK_EX)
            print("render_lock: waited %.0f s" % (time.time() - start), file=sys.stderr, flush=True)
        try:
            yield
        finally:
            fcntl.flock(handle, fcntl.LOCK_UN)


def main():
    args = sys.argv[1:]
    if args[:1] == ["--"]:
        args = args[1:]
    if not args:
        sys.exit("usage: render_lock.py -- <command ...>")
    with held():
        sys.exit(subprocess.call(args))


if __name__ == "__main__":
    main()
