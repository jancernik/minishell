#!/usr/bin/env python3
"""Opens one web address, handed over by the extension, in the desktop's browser."""

import json
import struct
import subprocess
import sys
from pathlib import Path

length = struct.unpack("=I", sys.stdin.buffer.read(4))[0]
url = json.loads(sys.stdin.buffer.read(length)).get("url", "")
if url.startswith(("https://", "http://")):
    command = [Path(__file__).resolve().parent / "bin/xdg-open", url]
    streams = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL, "stdin": subprocess.DEVNULL}
    subprocess.Popen(command, start_new_session=True, **streams)
answer = b"{}"
sys.stdout.buffer.write(struct.pack("=I", len(answer)) + answer)
