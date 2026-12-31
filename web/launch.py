#!/usr/bin/env python3
"""Starts the browser of a web panel, and becomes it.

The browser keeps its data in a directory of its own, apart from any other browser. A
command that is not installed ends with status 127. With --join, the page opens in the
browser that already runs on that directory.
"""

import argparse
import ipaddress
import json
import os
import shutil
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp"))
EXTENSION_ID = "hfppheplcipgjpomeakpbhialfpmnneg"
PORTAL = "org.freedesktop.portal"
MISSING = 127


def site_pattern(host):
    """The match pattern for the pages of `host` and the hosts below it."""
    try:
        ipaddress.ip_address(host)
    except ValueError:
        return f"*://*.{host}/*"
    return f"*://{host}/*"


def site_scripts(extension, directories):
    """Copies the files for single sites into `extension` and returns their manifest entries."""
    found = {}
    for directory in directories:
        for path in sorted(directory.glob("*")):
            if path.suffix in (".css", ".js"):
                found.setdefault(path.name, []).append(path)

    entries = []
    for name, paths in sorted(found.items()):
        kind = Path(name).suffix[1:]
        copies = []
        for index, path in enumerate(paths):
            copy = f"sites/{index}-{name}"
            (extension / "sites").mkdir(exist_ok=True)
            shutil.copyfile(path, extension / copy)
            copies.append(copy)
        matches = [site_pattern(name.removesuffix(f".{kind}"))]
        entries.append({"matches": matches, kind: copies, "run_at": "document_start"})
    return entries


def write_extension(data, site_directories):
    """Puts the shell's extension, with the fixes for single sites, beside the browser's data."""
    extension = data / "minishell-extension"
    shutil.rmtree(extension, ignore_errors=True)
    shutil.copytree(HERE / "extension", extension)
    manifest = json.loads((extension / "manifest.json").read_text(encoding="utf-8"))
    manifest["content_scripts"] += site_scripts(extension, site_directories)
    (extension / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    return extension


def prepare_data(data):
    """Creates the browser's directory and lets the extension reach open-link.py."""
    preferences = data / "Default/Preferences"
    preferences.parent.mkdir(parents=True, exist_ok=True)
    # A new profile is told once to leave the title bar to the desktop.
    if not preferences.exists():
        preferences.write_text('{"browser":{"custom_chrome_frame":false}}', encoding="utf-8")
    hosts = data / "NativeMessagingHosts"
    hosts.mkdir(exist_ok=True)
    host = {
        "name": "minishell.links",
        "description": "Opens links in the desktop's browser",
        "path": str(HERE / "open-link.py"),
        "type": "stdio",
        "allowed_origins": [f"chrome-extension://{EXTENSION_ID}/"],
    }
    (hosts / "minishell.links.json").write_text(json.dumps(host), encoding="utf-8")


def filter_bus(profile):
    """Hides the desktop's file window from the browser, which would open behind the panel.

    The browser then shows its own, inside the panel. The filter ends with the browser,
    which holds the other end of its pipe.
    """
    address = os.environ.get("DBUS_SESSION_BUS_ADDRESS")
    if not address or not shutil.which("xdg-dbus-proxy"):
        return
    directory = RUNTIME / "minishell-web"
    directory.mkdir(mode=0o700, exist_ok=True)
    for old in directory.glob(f"{profile}.*"):
        if not Path(f"/proc/{old.suffix[1:]}").exists():
            old.unlink(missing_ok=True)
    bus = directory / f"{profile}.{os.getpid()}"
    ready, report = os.pipe()
    os.set_inheritable(ready, True)
    rules = [
        "--talk=org.freedesktop.Notifications",
        "--talk=org.freedesktop.secrets",
        "--talk=org.freedesktop.ScreenSaver",
        "--talk=ca.desrt.dconf",
        "--talk=org.gtk.vfs.*",
        "--own=org.mpris.MediaPlayer2.chromium.*",
        f"--call={PORTAL}.Desktop={PORTAL}.Settings.*",
        f"--call={PORTAL}.Desktop={PORTAL}.ScreenCast.*",
        f"--call={PORTAL}.Desktop={PORTAL}.Camera.*",
        f"--broadcast={PORTAL}.Desktop={PORTAL}.*",
    ]
    command = ["xdg-dbus-proxy", f"--fd={report}", address, str(bus), "--filter", *rules]
    subprocess.Popen(command, pass_fds=[report], stderr=subprocess.DEVNULL)
    os.close(report)
    if os.read(ready, 1):
        os.environ["DBUS_SESSION_BUS_ADDRESS"] = f"unix:path={bus}"


def desktop_setting(key):
    """A value of the desktop's interface settings, or an empty text."""
    try:
        command = ["gsettings", "get", "org.gnome.desktop.interface", key]
        result = subprocess.run(command, check=False, capture_output=True, text=True, timeout=2)
    except (OSError, subprocess.TimeoutExpired):
        return ""
    return result.stdout.strip().strip("'")


def dark_arguments():
    """Behind the filter the browser cannot ask whether the desktop is dark."""
    if desktop_setting("color-scheme") != "prefer-dark":
        return []
    os.environ["GTK_THEME"] = desktop_setting("gtk-theme") or "Adwaita:dark"
    return ["--force-dark-mode"]


def limited(command, gibibytes):
    """`command` in a systemd scope of its own, so its memory does not count as the shell's."""
    if gibibytes < 1 or not shutil.which("systemd-run") or not (RUNTIME / "systemd/private").is_socket():
        return command
    scope = ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice-inherit"]
    return [*scope, "-p", f"MemoryMax={gibibytes}G", "-p", "MemorySwapMax=0", "--", *command]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--browser", required=True)
    parser.add_argument("--data", required=True, type=Path)
    parser.add_argument("--url", required=True)
    parser.add_argument("--display", required=True, help="the shell's Wayland screen for the page")
    parser.add_argument("--memory", type=int, default=0)
    parser.add_argument("--sites", type=Path, action="append", default=[])
    parser.add_argument("--join", action="store_true")
    options, extra = parser.parse_known_args()

    browser = shutil.which(options.browser)
    if browser is None:
        raise SystemExit(MISSING)
    # A link that leaves the panel opens on the session's screen.
    os.environ["MINISHELL_SESSION_DISPLAY"] = os.environ.get("WAYLAND_DISPLAY", "")
    os.environ["WAYLAND_DISPLAY"] = options.display
    os.environ.pop("DISPLAY", None)
    command = [browser, f"--app={options.url}", f"--user-data-dir={options.data}", "--ozone-platform=wayland"]
    if not options.join:
        prepare_data(options.data)
        extension = write_extension(options.data, [HERE / "sites", *options.sites])
        filter_bus(options.data.name)
        command += ["--no-first-run", "--hide-crash-restore-bubble", f"--load-extension={extension}"]
        command = limited([*command, *dark_arguments(), *extra], options.memory)
    os.execvp(command[0], command)


if __name__ == "__main__":
    main()
