#!/usr/bin/env python3
"""Opens one web address, handed over by the extension, in the desktop's browser."""

import json
import os
import shutil
import struct
import subprocess
import sys

length = struct.unpack("=I", sys.stdin.buffer.read(4))[0]
url = json.loads(sys.stdin.buffer.read(length)).get("url", "")
if url.startswith(("https://", "http://")):
    if shutil.which("systemd-run"):
        # The session starts it, so it does not land in the panel or in its memory limit.
        command = ["systemd-run", "--user", "--quiet", "--collect", "xdg-open", url]
        subprocess.run(command, check=False, stdout=subprocess.DEVNULL)
    else:
        environment = dict(os.environ, WAYLAND_DISPLAY=os.environ.get("MINISHELL_SESSION_DISPLAY", ""))
        streams = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL, "stdin": subprocess.DEVNULL}
        subprocess.Popen(["xdg-open", url], env=environment, start_new_session=True, **streams)
answer = b"{}"
sys.stdout.buffer.write(struct.pack("=I", len(answer)) + answer)
