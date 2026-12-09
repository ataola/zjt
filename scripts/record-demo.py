#!/usr/bin/env python3
"""Record a command in a PTY and write an asciinema v2 cast.

Maintainer tool: used to regenerate docs/demo.cast.

Usage: python3 scripts/record-demo.py <out.cast> <command> [args...]
"""
import json
import os
import pty
import select
import subprocess
import sys
import time


def main():
    if len(sys.argv) < 3:
        raise SystemExit("usage: record-demo.py <out.cast> <command> [args...]")
    out_path, cmd = sys.argv[1], sys.argv[2:]
    master, slave = pty.openpty()
    proc = subprocess.Popen(cmd, stdin=slave, stdout=slave, stderr=slave, close_fds=True)
    os.close(slave)
    start = time.time()
    events = []
    while True:
        ready, _, _ = select.select([master], [], [], 0.1)
        if ready:
            try:
                data = os.read(master, 65536)
            except OSError:
                break
            if not data:
                break
            events.append([round(time.time() - start, 3), "o", data.decode("utf-8", "replace")])
        elif proc.poll() is not None:
            break
    try:
        proc.wait(timeout=5)
    except Exception:
        proc.kill()
    header = {
        "version": 2,
        "width": 100,
        "height": 32,
        "timestamp": int(start),
        "env": {"SHELL": "/bin/bash", "TERM": "xterm-256color"},
    }
    with open(out_path, "w", encoding="utf-8") as fh:
        fh.write(json.dumps(header) + "\n")
        for ev in events:
            fh.write(json.dumps(ev, ensure_ascii=False) + "\n")
    print("%s: %d events, %d bytes" % (out_path, len(events), os.path.getsize(out_path)))


if __name__ == "__main__":
    main()