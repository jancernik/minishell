"""Tests for the start of a web panel's browser, with stand-ins for every program it runs."""

import json
import os
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

WEB = Path(__file__).resolve().parent.parent / "modules/web/browser"
RECORD = """#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
record = {"arguments": sys.argv, "environment": dict(os.environ)}
Path(os.environ["RECORD"], Path(sys.argv[0]).name).write_text(json.dumps(record))
"""
RUN_COMMAND = (
    RECORD
    + """
start = next(i for i, word in enumerate(sys.argv[1:], 1) if not word.startswith("-") and sys.argv[i - 1] != "-p")
os.execvp(sys.argv[start], sys.argv[start:])
"""
)


class LaunchTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.data = self.root / "data/chat"
        self.sites = self.root / "sites"
        for name in ("bin", "record", "sites", "run/systemd"):
            (self.root / name).mkdir(parents=True)
        self.add_program("a-browser")
        self.environment = {
            "PATH": f"{self.root / 'bin'}:/usr/bin",
            "HOME": str(self.root),
            "RECORD": str(self.root / "record"),
            "XDG_RUNTIME_DIR": str(self.root / "run"),
            "WAYLAND_DISPLAY": "session",
            "DISPLAY": ":7",
        }

    def add_program(self, name, text=RECORD):
        path = self.root / "bin" / name
        path.write_text(text)
        path.chmod(0o755)

    def record(self, name):
        path = self.root / "record" / name
        return json.loads(path.read_text()) if path.exists() else None

    def launch(self, *arguments, browser="a-browser", url="https://example.com/"):
        command = [sys.executable, WEB / "launch.py", "--browser", browser, "--data", self.data]
        command += ["--url", url, "--display", "nested", "--sites", self.sites, *arguments]
        return subprocess.run(command, env=self.environment, capture_output=True, text=True, timeout=20, check=False)

    def test_browser_draws_on_the_nested_screen(self):
        self.assertEqual(self.launch("--extra").returncode, 0)
        started = self.record("a-browser")
        self.assertIn("--app=https://example.com/", started["arguments"])
        self.assertIn(f"--user-data-dir={self.data}", started["arguments"])
        self.assertIn("--extra", started["arguments"])
        self.assertEqual(started["environment"]["WAYLAND_DISPLAY"], "nested")
        self.assertNotIn("DISPLAY", started["environment"])

    def test_addresses_are_written_in_ascii(self):
        addresses = {
            "https://münchen.example:8443/straße?q=ä%20b#c": (
                "https://xn--mnchen-3ya.example:8443/stra%C3%9Fe?q=%C3%A4%20b#c"
            ),
            "http://me:pw@10.0.0.2/a:b?x=$1&y=${z}": "http://me:pw@10.0.0.2/a:b?x=$1&y=${z}",
        }
        for url, written in addresses.items():
            self.launch(url=url)
            self.assertIn(f"--app={written}", self.record("a-browser")["arguments"])

    def test_missing_browser_has_its_own_status(self):
        self.assertEqual(self.launch(browser="no-such-browser").returncode, 127)
        self.assertFalse(self.data.exists())

    def test_data_is_private(self):
        self.launch()
        self.assertEqual(self.data.stat().st_mode & 0o777, 0o700)

    def test_joining_leaves_the_data_alone(self):
        self.launch("--join")
        self.assertFalse(self.data.exists())
        self.assertFalse(any("--load-extension" in word for word in self.record("a-browser")["arguments"]))

    def test_site_files_become_content_scripts(self):
        (self.sites / "example.com.css").write_text("a{}")
        (self.sites / "10.0.0.2.js").write_text("1")
        (self.sites / "not a site.css").write_text("a{}")
        (self.sites / ".#example.com.css").symlink_to("nowhere")
        (self.sites / "gone.com.css").symlink_to("nowhere")
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        manifest = json.loads((self.data / "minishell-extension/manifest.json").read_text())
        patterns = [pattern for script in manifest["content_scripts"] for pattern in script["matches"]]
        self.assertIn("*://*.example.com/*", patterns)
        self.assertIn("*://10.0.0.2/*", patterns)
        self.assertFalse(any("not a site" in pattern or "gone.com" in pattern for pattern in patterns))
        self.assertIn("not a site.css", result.stderr)
        self.assertIn("gone.com.css", result.stderr)

    def open_outside(self, name, argument):
        """Runs `name` as the browser would, and returns how the desktop's own was started."""
        self.launch()
        environment = {**self.record("a-browser")["environment"]}
        command = subprocess.run(
            ["sh", "-c", 'exec "$0" "$1"', name, argument], env=environment, timeout=20, check=False
        )
        self.assertEqual(command.returncode, 0)
        return self.record(name)

    def test_programs_of_the_browser_open_in_the_session(self):
        self.add_program("systemd-run", RUN_COMMAND)
        for name in ("xdg-open", "xdg-email"):
            self.add_program(name)
            opened = self.open_outside(name, "mailto:someone@example.com")
            self.assertEqual(opened["arguments"][1:], ["mailto:someone@example.com"])
            self.assertEqual(opened["environment"]["WAYLAND_DISPLAY"], "session")
            self.assertEqual(opened["environment"]["DISPLAY"], ":7")
            self.assertEqual(opened["environment"]["PATH"], self.environment["PATH"])

    def test_links_never_reach_the_session_with_its_variables_filled_in(self):
        self.add_program("systemd-run", RUN_COMMAND)
        self.add_program("xdg-open")
        self.launch()
        url = "https://example.com/?home=${HOME}&price=$$5"
        message = json.dumps({"url": url}).encode()
        subprocess.run(
            [WEB / "open-link.py"],
            input=struct.pack("=I", len(message)) + message,
            env=self.record("a-browser")["environment"],
            capture_output=True,
            timeout=20,
            check=True,
        )
        for _ in range(100):
            if self.record("xdg-open"):
                break
            subprocess.run(["sleep", "0.05"], check=True)
        self.assertIn("--expand-environment=no", self.record("systemd-run")["arguments"])
        self.assertEqual(self.record("xdg-open")["arguments"][1:], [url])

    def test_only_web_addresses_are_opened(self):
        self.add_program("systemd-run", RUN_COMMAND)
        self.add_program("xdg-open")
        message = json.dumps({"url": "file:///etc/passwd"}).encode()
        framed = struct.pack("=I", len(message)) + message
        environment = {**self.environment, "PATH": f"{self.root / 'bin'}:{os.environ['PATH']}"}
        subprocess.run([WEB / "open-link.py"], input=framed, env=environment, capture_output=True, check=True)
        self.assertIsNone(self.record("xdg-open"))


if __name__ == "__main__":
    unittest.main()
