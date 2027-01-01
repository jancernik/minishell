"""Tests for the supervision of the lock screen, with stand-ins for every program it runs."""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "modules/lock/lock.sh"
DONE = 0
AGAIN = 1
GAVE_UP = 78
# Answers from files, and notes what it was asked to change.
HYPRCTL = """#!/usr/bin/env bash
case "$1" in
    locked) cat "$STATE/locked" ;;
    getoption) printf '{"option": "x", "bool": %s, "set": true }' "$(cat "$STATE/restore")" ;;
    eval)
        echo "$2" >>"$STATE/evals"
        [[ "$2" == *"= true"* ]] && echo true >"$STATE/restore" || echo false >"$STATE/restore"
        ;;
esac
"""


class LockTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.service = self.root / "service"
        self.instance = self.root / "run/hypr/test"
        for path in (self.root / "bin", self.service, self.instance):
            path.mkdir(parents=True)
        self.program("hyprctl", HYPRCTL)
        self.program("systemd-notify", '#!/usr/bin/env bash\necho "$1" >>"$STATE/notified"\n')
        self.write("locked", "false")
        self.write("restore", "false")
        # This test runs for as long as the compositor it stands in for.
        (self.instance / "hyprland.lock").write_text(f"{os.getpid()}\nwayland-1\n")
        self.environment = {
            "PATH": f"{self.root / 'bin'}:/usr/bin",
            "STATE": str(self.root),
            "XDG_RUNTIME_DIR": str(self.root / "run"),
            "RUNTIME_DIRECTORY": str(self.service),
            "HYPRLAND_INSTANCE_SIGNATURE": "test",
            "WAYLAND_DISPLAY": "wayland-1",
        }

    def program(self, name, text):
        path = self.root / "bin" / name
        path.write_text(text)
        path.chmod(0o755)

    def write(self, name, text):
        (self.root / name).write_text(text + "\n")

    def read(self, name):
        path = self.root / name
        return path.read_text().split("\n")[:-1] if path.exists() else []

    def call(self, *arguments):
        return subprocess.run(
            [SCRIPT, *arguments], env=self.environment, capture_output=True, text=True, timeout=20, check=False
        )

    def live(self, *steps):
        """One life of the lock program, which does `steps` and ends."""
        self.program("qs", "#!/usr/bin/env bash\nenv >>$STATE/env\n" + "\n".join(steps) + "\n")
        return self.call("--run").returncode

    def test_ends_once_the_session_is_open(self):
        code = self.live("echo true >$STATE/locked", f"{SCRIPT} --covered", "echo false >$STATE/locked")
        self.assertEqual(code, DONE)
        self.assertEqual(self.read("notified"), ["--ready"])

    def test_starts_again_while_the_session_is_locked(self):
        for end in ("exit 0", "exit 3", "kill -SEGV $$", "kill -TERM $$"):
            with self.subTest(end):
                self.write("locked", "false")
                (self.service / "covered").unlink(missing_ok=True)
                self.assertEqual(self.live("echo true >$STATE/locked", f"{SCRIPT} --covered", end), AGAIN)

    def test_starts_again_when_hyprland_does_not_answer(self):
        self.assertEqual(self.live(f"{SCRIPT} --covered", ": >$STATE/locked"), AGAIN)

    def test_takes_over_only_until_the_screens_are_covered(self):
        self.write("locked", "true")
        self.live("cp $STATE/restore $STATE/during", f"{SCRIPT} --covered", "cp $STATE/restore $STATE/after")
        self.assertEqual(self.read("during"), ["true"])
        self.assertEqual(self.read("after"), ["false"])

    def test_keeps_a_takeover_that_the_user_allows(self):
        self.write("locked", "true")
        self.write("restore", "true")
        self.live(f"{SCRIPT} --covered")
        self.assertEqual(self.read("evals"), [])

    def test_first_lock_leaves_the_takeover_alone(self):
        self.live("true")
        self.assertEqual(self.read("evals"), [])

    def test_runs_plainly_after_a_failure(self):
        self.live("echo true >$STATE/locked")
        self.assertNotIn("MINISHELL_LOCK_SAFE=1", self.read("env"))
        self.live("true")
        self.assertIn("MINISHELL_LOCK_SAFE=1", self.read("env"))
        self.assertIn("QT_QUICK_BACKEND=software", self.read("env"))

    def test_gives_up_when_nothing_was_ever_covered(self):
        self.assertEqual([self.live("exit 1") for _ in range(3)], [AGAIN, AGAIN, GAVE_UP])

    def test_never_gives_up_on_a_locked_session(self):
        self.write("locked", "true")
        self.assertEqual({self.live("exit 1") for _ in range(6)}, {AGAIN})

    def test_does_not_lock_again_after_the_session_was_opened_otherwise(self):
        self.live("echo true >$STATE/locked", f"{SCRIPT} --covered")
        self.write("locked", "false")
        self.assertEqual(self.live("touch $STATE/started"), DONE)
        self.assertFalse((self.root / "started").exists())

    def test_ends_with_the_compositor(self):
        ended = subprocess.Popen(["true"])
        ended.wait()
        (self.instance / "hyprland.lock").write_text(f"{ended.pid}\n")
        self.write("locked", "")
        self.assertEqual(self.live("exit 1"), DONE)

    def test_reports_life_only_while_locked(self):
        self.write("locked", "true")
        self.assertEqual(self.call("--alive").returncode, 0)
        self.assertEqual(self.read("notified"), ["WATCHDOG=1"])
        self.write("locked", "false")
        self.assertEqual(self.call("--alive").returncode, 1)
        self.assertEqual(self.read("notified"), ["WATCHDOG=1"])

    def test_fails_loudly_without_a_service(self):
        for name in ("qs", "notify-send"):
            self.program(name, '#!/usr/bin/env bash\necho "$@" >>"$STATE/$(basename "$0")"\n')
        for name in ("systemctl", "systemd-run"):
            self.program(name, "#!/usr/bin/env bash\nexit 1\n")
        result = self.call()
        self.assertEqual(result.returncode, 1)
        self.assertIn("did not start", result.stderr)
        self.assertIn("The screen is not locked", self.read("notify-send")[0])

    def test_waits_until_the_screens_are_covered(self):
        self.program("qs", "#!/usr/bin/env bash\n")
        self.program("systemd-run", '#!/usr/bin/env bash\necho "$@" >>"$STATE/started"\n')
        # The service needs two looks to start, and the session one more to be locked.
        self.program(
            "systemctl",
            """#!/usr/bin/env bash
[ "$2" = show ] || exit 0
echo >>"$STATE/looks"
case "$(wc -l <"$STATE/looks")" in
    1) echo inactive ;;
    2) echo activating ;;
    3) echo active ;;
    *)
        echo true >"$STATE/locked"
        echo active
        ;;
esac
""",
        )
        self.assertEqual(self.call().returncode, 0)
        self.assertEqual(len(self.read("looks")), 4)
        self.assertEqual(len(self.read("started")), 1)
        self.assertIn("--unit=minishell-lock-test", self.read("started")[0])


if __name__ == "__main__":
    unittest.main()
