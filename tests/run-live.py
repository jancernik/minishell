#!/usr/bin/env python3
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DRAWER_ID = "debug-liquid-drawer"
ISSUE_TERMS = ("error", "warn", "failed", "caused by", "cannot", "invalid", "unable", "referenceerror", "binding loop")


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def osd_overlay_mapped(monitor, pid):
    layers = json.loads(subprocess.check_output(["hyprctl", "layers", "-j"], text=True))
    return any(
        layer.get("namespace") == "minishell-osd" and layer.get("pid") == pid
        for layer in layers.get(monitor, {}).get("levels", {}).get("3", [])
    )


def corner_strips_placed(monitors, pid):
    """Each monitor gets one overlay strip along its top edge and one along its bottom edge."""
    layers = json.loads(subprocess.check_output(["hyprctl", "layers", "-j"], text=True))
    for monitor in monitors:
        strips = sorted(
            (layer["x"], layer["y"], layer["w"], layer["h"])
            for layer in layers.get(monitor["name"], {}).get("levels", {}).get("3", [])
            if layer.get("namespace") == "minishell-screen-corner" and layer.get("pid") == pid
        )
        x, y = monitor["x"], monitor["y"]
        width, height = round(monitor["width"] / monitor["scale"]), round(monitor["height"] / monitor["scale"])
        if strips != [(x, y, width, 64), (x, y + height - 64, width, 64)]:
            return False
    return True


def start_time(pid):
    line = Path(f"/proc/{pid}/stat").read_text()
    return int(line[line.rindex(")") + 2 :].split()[19])


def status_checks(temporary, project, pid, monitor, wait_osd):
    """Status files drive held readouts that follow their owner process."""
    directory = temporary / "runtime" / "minishell" / "osd"
    deadline = time.monotonic() + 3
    while not directory.is_dir() and time.monotonic() < deadline:
        time.sleep(0.05)
    require(directory.is_dir(), "The status file directory was not created")
    require(directory.stat().st_mode & 0o777 == 0o700, "The status file directory is not private")
    reader = directory / ".reader"
    deadline = time.monotonic() + 3
    while not reader.exists() and time.monotonic() < deadline:
        time.sleep(0.05)
    require(json.loads(reader.read_text()).get("pid") == pid, "The shell did not name itself as the status reader")
    path = directory / "job.json"

    def write(**fields):
        status = {"version": 1, "updatedAt": int(time.time() * 1000), "monitor": monitor, "holdMs": 900}
        status.update(fields)
        partial = directory / ".job.json.tmp"
        partial.write_text(json.dumps(status))
        partial.replace(path)

    def shown(value):
        return value["phase"] == 3

    def hidden(value):
        return value["phase"] == 0

    owner = subprocess.Popen(["sleep", "120"])
    try:
        started = start_time(owner.pid)
        write(pid=owner.pid, pidStart=started, held=True, text="Job running", icon="refresh")
        wait_osd(shown)
        time.sleep(1.3)
        wait_osd(shown)
        write(pid=owner.pid, pidStart=started, held=True, text="Job still running", icon="refresh")
        time.sleep(0.2)
        wait_osd(shown)

        # A shell reload rebuilds every view; the readout comes back from the file.
        shell = project / "shell.qml"
        shell.write_text(shell.read_text() + "\n")
        wait_osd(shown)

        write(pid=owner.pid, pidStart=started + 1, held=True, text="Reused PID", icon="refresh")
        wait_osd(hidden)
        write(pid=owner.pid, pidStart=started, held=True, text="Job running", icon="refresh")
        wait_osd(shown)
        owner.kill()
        owner.wait()
        wait_osd(hidden)

        write(pid=owner.pid, pidStart=started, held=False, text="Job done", icon="check")
        wait_osd(shown)
        wait_osd(hidden)
        write(pid=owner.pid, held=False, text="Old result", updatedAt=int(time.time() * 1000) - 5000)
        time.sleep(1.2)
        wait_osd(hidden)

        owner = subprocess.Popen(["sleep", "120"])
        write(pid=owner.pid, pidStart=start_time(owner.pid), held=True, text="Removed job", icon="refresh")
        wait_osd(shown)
        path.unlink()
        time.sleep(0.4)
        wait_osd(shown)
        wait_osd(hidden)
    finally:
        owner.kill()
        owner.wait()
        path.unlink(missing_ok=True)


def hotplug_checks(monitor_names, state):
    """Adds, removes and flaps a headless output; every monitor keeps routing to its own surfaces.

    The session's shell sees the output too, so this runs only with --hotplug.
    """
    name = "MSTEST"

    def hyprctl(*arguments):
        subprocess.run(["hyprctl", *arguments], check=False, capture_output=True)

    def wait_for(predicate, message):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            if predicate():
                return
            time.sleep(0.05)
        raise AssertionError(message)

    def routed(monitor):
        current = state("shell-osd", monitor)
        return current.get("monitor") == monitor and current.get("surfacesOnMonitor") == 3

    def settled():
        return all(routed(monitor) for monitor in monitor_names)

    try:
        hyprctl("output", "create", "headless", name)
        wait_for(lambda: routed(name) and settled(), "A new output did not get its own surfaces")
        hyprctl("output", "remove", name)
        wait_for(lambda: not state("shell-osd", name) and settled(), "A removed output left its surfaces routed")
        hyprctl("output", "create", "headless", name)
        wait_for(lambda: routed(name), "The output did not return")
        hyprctl("output", "remove", name)
        hyprctl("output", "create", "headless", name)
        wait_for(lambda: routed(name) and settled(), "A flapping output confused routing")
    finally:
        hyprctl("output", "remove", name)


def write_config(
    directory,
    duration,
    edge="right",
    alignment="start",
    stress=False,
    solid=False,
    morph_radius=32,
    backdrop_opacity=0.38,
    modal_dismiss=True,
    modal_edge="right",
    modal_alignment="center",
):
    config_dir = directory / "minishell"
    config_dir.mkdir(parents=True, exist_ok=True)
    target = config_dir / "config.toml"
    pending = config_dir / "config.toml.pending"
    pending.write_text(
        f"""
version = 1

[bar]
solidBackground = {str(solid).lower()}

[debug]
liquidModalDismiss = {str(modal_dismiss).lower()}
liquidModalEdge = "{modal_edge}"
liquidModalAlignment = "{modal_alignment}"
liquidCard = false
liquidStress = {str(stress).lower()}
liquidStressCount = 10
liquidDrawerEdge = "{edge}"
liquidDrawerAlignment = "{alignment}"
liquidCardPosition = "center"

[liquid]
motionDuration = {duration}
morphRadius = {morph_radius}
backdropOpacity = {backdrop_opacity}
""".strip()
        + "\n"
    )
    pending.replace(target)


def isolated_runtime(directory):
    """Environment for a private XDG_RUNTIME_DIR that still reaches the session.

    Quickshell's instance and IPC files and minishell's status files then stay
    apart from the session's shell, while Hyprland and PipeWire work as usual.
    Hyprland's instance directory is linked under a one-letter name, since its
    full name would push socket paths past the 108 bytes Unix sockets allow.
    """
    real = Path(os.environ["XDG_RUNTIME_DIR"])
    directory.mkdir(mode=0o700)
    for name in ("pipewire-0", "pipewire-0-manager", "bus"):
        if (real / name).exists():
            (directory / name).symlink_to(real / name)
    (directory / "hypr").mkdir()
    (directory / "hypr" / "h").symlink_to(real / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"])
    return {
        "XDG_RUNTIME_DIR": str(directory),
        "HYPRLAND_INSTANCE_SIGNATURE": "h",
        "WAYLAND_DISPLAY": str(real / os.environ.get("WAYLAND_DISPLAY", "wayland-0")),
    }


def runtime(debug, duration, monitors):
    monitor_names = [monitor["name"] for monitor in monitors]
    # Inside the session's runtime directory, so Unix socket paths stay short.
    with tempfile.TemporaryDirectory(prefix="minishell-live-", dir=os.environ["XDG_RUNTIME_DIR"]) as directory:
        temporary = Path(directory)
        project = temporary / "project"
        config_home = temporary / "config"
        state_home = temporary / "state"
        shutil.copytree(
            ROOT,
            project,
            ignore=shutil.ignore_patterns(".git", ".pi", "pi-session-*.html", "__pycache__", ".ruff_cache"),
        )
        write_config(config_home, duration)

        # The session's own shell keeps running. This instance gets its own
        # configuration, state and runtime directory, no global shortcuts and
        # no notification server.
        env = os.environ.copy()
        env["XDG_CONFIG_HOME"] = str(config_home)
        env["XDG_STATE_HOME"] = str(state_home)
        env["MINISHELL_ISOLATED"] = "1"
        env.update(isolated_runtime(temporary / "runtime"))
        if debug:
            env["MINISHELL_DEBUG"] = "1"
        else:
            env.pop("MINISHELL_DEBUG", None)

        log_path = temporary / "runtime.log"
        with log_path.open("w+") as log:
            process = subprocess.Popen(
                ["qs", "--no-duplicate", "-p", str(project)], env=env, stdout=log, stderr=subprocess.STDOUT, text=True
            )
            try:

                def call(*arguments):
                    result = subprocess.run(
                        ["qs", "ipc", "-p", str(project), "call", "liquid", *arguments],
                        check=False,
                        env=env,
                        text=True,
                        capture_output=True,
                    )
                    require(result.returncode == 0, f"IPC {' '.join(arguments)} failed: {result.stderr}")
                    return result.stdout.strip()

                def preview(*arguments):
                    result = subprocess.run(
                        ["qs", "ipc", "-p", str(project), "call", "debug", *map(str, arguments)],
                        env=env,
                        text=True,
                        capture_output=True,
                        check=False,
                    )
                    require(result.returncode == 0, f"OSD IPC {' '.join(map(str, arguments))} failed: {result.stderr}")
                    return result.stdout.strip()

                def external(*arguments):
                    result = subprocess.run(
                        ["qs", "ipc", "-p", str(project), "call", "osd", *map(str, arguments)],
                        env=env,
                        text=True,
                        capture_output=True,
                        check=False,
                    )
                    require(result.returncode == 0, f"OSD IPC {' '.join(map(str, arguments))} failed: {result.stderr}")
                    return result.stdout.strip()

                # Empty while a reload replaces the IPC targets.
                def state(identifier, monitor):
                    output = call("stateOn", identifier, monitor)
                    try:
                        return json.loads(output or "{}")
                    except json.JSONDecodeError:
                        return {}

                def wait_state(identifier, monitor, predicate, timeout=3):
                    deadline = time.monotonic() + timeout
                    latest = {}
                    while time.monotonic() < deadline:
                        latest = state(identifier, monitor)
                        if latest and predicate(latest):
                            return latest
                        time.sleep(0.01)
                    modals = {name: state("debug-liquid-modal-drawer", name) for name in monitor_names}
                    raise AssertionError(f"Timed out waiting for {identifier}: {latest}; modal hosts: {modals}")

                deadline = time.monotonic() + 6
                while time.monotonic() < deadline:
                    if process.poll() is not None:
                        break
                    try:
                        if state("shell-osd", monitor_names[0]):
                            break
                    except (AssertionError, json.JSONDecodeError):
                        pass
                    time.sleep(0.05)
                require(process.poll() is None, "Quickshell exited during startup")
                deadline = time.monotonic() + 3
                while not corner_strips_placed(monitors, process.pid) and time.monotonic() < deadline:
                    time.sleep(0.05)
                require(corner_strips_placed(monitors, process.pid), "Screen corner strips are missing or misplaced")

                monitor = monitor_names[0]
                osd_id = "shell-osd"
                osd = state(osd_id, monitor)
                require(osd and not osd["presented"], "OSD was not registered closed on its monitor")
                require(not osd_overlay_mapped(monitor, process.pid), "Idle OSD overlay remained mapped")
                require(external("text", "  \n ") == "false", "Blank script request was accepted")
                require(external("request", "{") == "false", "Invalid JSON script request was accepted")
                require(
                    external("messageOn", "Script", "check", "missing-monitor") == "false",
                    "Script request accepted an unknown monitor",
                )
                require(not state(osd_id, monitor)["presented"], "Invalid script request changed the OSD")
                require(external("text", "From a script") == "true", "Plain script message was rejected")
                focused = json.loads(call("state", osd_id) or "{}")
                require(focused.get("presented"), "Plain script message did not appear on the focused monitor")
                wait_state(osd_id, focused["monitor"], lambda value: value["phase"] == 3)
                require(external("message", "Script message") == "true", "Iconless script message was rejected")
                iconless = wait_state(
                    osd_id,
                    focused["monitor"],
                    lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 56,
                )
                require(
                    external("messageIcon", "Script message", "bell") == "true", "Script icon shortcut was rejected"
                )
                with_icon = wait_state(
                    osd_id,
                    focused["monitor"],
                    lambda value: (
                        value["phase"] == 3 and value["contentRect"]["width"] > iconless["contentRect"]["width"]
                    ),
                )
                require(
                    with_icon["contentRect"]["width"] > iconless["contentRect"]["width"],
                    "Iconless message retained icon padding",
                )
                call("closePresentationOn", osd_id, focused["monitor"])
                wait_state(osd_id, focused["monitor"], lambda value: value["phase"] == 0)
                require(
                    external("messageOn", "Backup complete", "check", monitor) == "true",
                    "Script icon message was rejected",
                )
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 56)
                script_level = json.dumps(
                    {
                        "kind": "level",
                        "key": "upload",
                        "label": "Upload",
                        "value": 72,
                        "icon": "refresh",
                        "monitor": monitor,
                    }
                )
                require(external("request", script_level) == "true", "Script level was rejected")
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 54)
                call("closePresentationOn", osd_id, monitor)
                wait_state(osd_id, monitor, lambda value: value["phase"] == 0)
                held_level = json.dumps(
                    {
                        "kind": "level",
                        "key": "transfer",
                        "label": "Transfer",
                        "value": 37,
                        "hold": True,
                        "holdMs": 900,
                        "monitor": monitor,
                    }
                )
                require(external("request", held_level) == "true", "Held script level was rejected")
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 54)
                time.sleep(0.98)
                require(state(osd_id, monitor)["presented"], "Held level timed out before unlock")
                require(
                    external("unlockOn", "wrong-key", monitor) == "false"
                    and external("dismissOn", "wrong-key", monitor) == "false",
                    "Wrong script key controlled a held OSD",
                )
                transient = json.dumps(
                    {"text": "Short interruption", "icon": "bell", "monitor": monitor, "holdMs": 500}
                )
                require(external("request", transient) == "true", "Transient script message was rejected")
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 56)
                require(
                    external("unlockOn", "transfer", monitor) == "true",
                    "Could not unlock a held level during interruption",
                )
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 54)
                wait_state(osd_id, monitor, lambda value: value["phase"] == 0)
                held_message = json.dumps({"key": "backup", "text": "Working", "hold": True, "monitor": monitor})
                require(external("request", held_message) == "true", "Held script message was rejected")
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3)
                require(external("dismissOn", "backup", monitor) == "true", "Could not dismiss a held script message")
                wait_state(osd_id, monitor, lambda value: value["phase"] == 0)
                if len(monitor_names) > 1:
                    other = monitor_names[1]
                    targeted = json.dumps({"text": "Other monitor", "monitor": other})
                    require(external("request", targeted) == "true", "Targeted script message was rejected")
                    wait_state(osd_id, other, lambda value: value["phase"] == 3)
                    require(not state(osd_id, monitor)["presented"], "Script OSD leaked onto another monitor")
                    call("closePresentationOn", osd_id, other)
                    wait_state(osd_id, other, lambda value: value["phase"] == 0)
                if not debug:
                    status_checks(
                        temporary,
                        project,
                        process.pid,
                        monitor,
                        lambda predicate: wait_state(osd_id, monitor, predicate),
                    )
                    if "--hotplug" in sys.argv:
                        hotplug_checks(monitor_names, state)
                    targets = subprocess.run(
                        ["qs", "ipc", "-p", str(project), "show"], env=env, text=True, capture_output=True, check=False
                    ).stdout
                    require("target debug" not in targets.splitlines(), "Production mode exposes the debug IPC target")
                    require(not state(osd_id, monitor)["presented"], "Debug OSD preview opened in production mode")
                    require(not state(DRAWER_ID, monitor), "Debug drawer exists in production mode")
                    return

                linked = state("debug-liquid-linked-drawer", monitor)
                require(linked and not linked["presented"], "Linked drawer was not registered closed on its monitor")

                require(
                    preview("previewLevel", "volume", 47, "missing-monitor") == "false",
                    "OSD preview accepted an unknown monitor",
                )
                require(not state(osd_id, monitor)["presented"], "Unknown monitor request changed another OSD")
                require(preview("previewLevel", "volume", 47, monitor) == "true", "Volume preview was rejected")
                level = wait_state(osd_id, monitor, lambda value: value["phase"] == 3)
                scene_width = monitors[0]["width"] / monitors[0]["scale"]
                scene_height = monitors[0]["height"] / monitors[0]["scale"]
                require(
                    level["inputRegionCount"] == 0 and level["paintedShapeCount"] == 1,
                    f"OSD used an input region or extra shapes: {level}",
                )
                deadline = time.monotonic() + 2
                while time.monotonic() < deadline and not osd_overlay_mapped(monitor, process.pid):
                    time.sleep(0.02)
                require(osd_overlay_mapped(monitor, process.pid), "OSD did not map on the overlay layer")
                require(
                    level["contentRect"]["width"] == 264
                    and level["contentRect"]["height"] == 54
                    and level["contentRect"]["y"] == scene_height - 54
                    and level["contentRect"]["x"] == (scene_width - 264) / 2,
                    f"OSD did not attach at the bottom center: {level}",
                )
                held_message = json.dumps(
                    {"key": "background", "text": "Processing", "hold": True, "holdMs": 500, "monitor": monitor}
                )
                require(external("request", held_message) == "true", "Background OSD request was rejected")
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 56)
                require(
                    preview("previewLevel", "volume", 48, monitor) == "true",
                    "Volume preview could not interrupt a held OSD",
                )
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 54)
                wait_state(
                    osd_id,
                    monitor,
                    lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 56,
                    timeout=4,
                )
                require(
                    external("dismissOn", "background", monitor) == "true",
                    "Held OSD did not return after volume timeout",
                )
                wait_state(osd_id, monitor, lambda value: value["phase"] == 0)
                require(
                    external("messageOn", "Script between devices", "bell", monitor) == "true",
                    "Script request could not replace a volume readout",
                )
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3 and value["contentRect"]["height"] == 56)
                require(
                    preview("previewDevice", "output", "Built-in speakers", monitor) == "true",
                    "Device preview was rejected",
                )
                device = wait_state(
                    osd_id,
                    monitor,
                    lambda value: (
                        value["phase"] == 3
                        and value["contentRect"]["width"] != 264
                        and value["contentRect"]["height"] == 56
                    ),
                )
                require(
                    device["contentRect"]["x"] == (scene_width - device["contentRect"]["width"]) / 2,
                    f"OSD resize moved off center: {device}",
                )
                require(
                    preview("previewDevice", "output", "USB headset", monitor) == "true",
                    "Second output preview was rejected",
                )
                cycled = wait_state(
                    osd_id,
                    monitor,
                    lambda value: (
                        value["phase"] == 3 and value["contentRect"]["width"] != device["contentRect"]["width"]
                    ),
                )
                require(
                    cycled["contentRect"]["x"] == (scene_width - cycled["contentRect"]["width"]) / 2,
                    f"OSD cycling lost its centered frame: {cycled}",
                )
                require(
                    preview("previewDevice", "input", "USB microphone", monitor) == "true",
                    "Input preview after output was rejected",
                )
                wait_state(osd_id, monitor, lambda value: value["phase"] == 3)
                call("closePresentationOn", osd_id, monitor)
                wait_state(osd_id, monitor, lambda value: value["phase"] == 0)
                if len(monitor_names) > 1:
                    other = monitor_names[1]
                    require(
                        preview("previewLevel", "brightness", 61, other) == "true",
                        "Targeted second-monitor preview was rejected",
                    )
                    wait_state(osd_id, other, lambda value: value["phase"] == 3)
                    require(not state(osd_id, monitor)["presented"], "OSD preview leaked onto another monitor")
                    call("closePresentationOn", osd_id, other)
                    wait_state(osd_id, other, lambda value: value["phase"] == 0)

                gallery_id = "debug-ui-components"
                gallery = state(gallery_id, monitor)
                require(gallery and not gallery["presented"], "UI gallery was not registered closed")
                call("openPresentationOn", gallery_id, monitor)
                gallery = wait_state(gallery_id, monitor, lambda value: value["phase"] == 3)
                require(
                    gallery["paintedShapeCount"] == 1 and gallery["inputRegionCount"] == 2,
                    f"UI gallery consumed unexpected slots: {gallery}",
                )
                require(
                    preview("previewLevel", "brightness", 72, monitor) == "true", "Gallery and OSD could not coexist"
                )
                with_gallery = wait_state(osd_id, monitor, lambda value: value["phase"] == 3)
                require(
                    with_gallery["paintedShapeCount"] == 1 and with_gallery["inputRegionCount"] == 0,
                    f"OSD added an input region over the gallery: {with_gallery}",
                )
                require(
                    gallery["paintedShapeCount"] + with_gallery["paintedShapeCount"] == 2,
                    "Gallery and OSD consumed unexpected shape slots",
                )
                call("closePresentationOn", osd_id, monitor)
                wait_state(osd_id, monitor, lambda value: value["phase"] == 0)
                deadline = time.monotonic() + 2
                while time.monotonic() < deadline and osd_overlay_mapped(monitor, process.pid):
                    time.sleep(0.02)
                require(not osd_overlay_mapped(monitor, process.pid), "Closed OSD overlay remained mapped")
                call("closePresentationOn", gallery_id, monitor)
                wait_state(gallery_id, monitor, lambda value: value["phase"] == 0)

                call("openPresentationOn", DRAWER_ID, monitor)
                if duration > 0:
                    opening = wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 2)
                    require(opening["currentRect"] != opening["targetRect"], "Drawer skipped its opening animation")

                drawer = wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 3)
                require(drawer["duration"] == duration, f"Configured duration was not applied: {drawer}")
                require(
                    drawer["targetRect"]["width"] > drawer["contentRect"]["width"],
                    "Drawer frame did not bleed beyond its content viewport",
                )
                require(
                    drawer["targetRect"]["x"] == drawer["contentRect"]["x"],
                    "Right drawer moved its content viewport while bleeding",
                )
                require(drawer["paintedShapeCount"] == 1, "Unexpected painted shape count")
                require(drawer["inputRegionCount"] == 2, "Unexpected input region count")
                call("closePresentationOn", DRAWER_ID, monitor)
                if duration > 0:
                    closing = wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 5)
                    require(closing["currentRect"] != closing["closedRect"], "Drawer skipped its closing animation")
                wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 0 and not value["presented"])

                call("togglePresentationOn", DRAWER_ID, monitor)
                wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 3)
                call("togglePresentationOn", DRAWER_ID, monitor)
                wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 0)

                modal_id = "debug-liquid-modal-drawer"
                modal = state(modal_id, monitor)
                require(modal and modal["modal"] and not modal["presented"], "Modal drawer was not registered idle")
                call("openPresentationOn", modal_id, monitor)
                modal = wait_state(modal_id, monitor, lambda value: value["phase"] == 3)
                require(
                    modal["modalInputActive"] and modal["paintedShapeCount"] == 1,
                    f"Modal input/paint did not activate: {modal}",
                )

                def modal_layers(name):
                    layers = json.loads(subprocess.check_output(["hyprctl", "layers", "-j"], text=True))
                    levels = layers.get(name, {}).get("levels", {})
                    return [
                        layer
                        for level in levels.values()
                        for layer in level
                        if layer.get("namespace") == "minishell-modal" and layer.get("pid") == process.pid
                    ]

                # Every modal host maps while any modal is open: the power menu's
                # and, in debug builds, the preview's.
                hosts = 2 if debug else 1
                for name in monitor_names:
                    require(
                        len(modal_layers(name)) == hosts and state(modal_id, name)["modalInputActive"],
                        f"Modal backdrop did not capture {name}",
                    )
                require(
                    modal["contentRect"]["x"] + modal["contentRect"]["width"]
                    == monitors[0]["width"] / monitors[0]["scale"],
                    "Modal preview detached from the right display edge",
                )
                if duration > 0:
                    scene_width = monitors[0]["width"] / monitors[0]["scale"]
                    scene_height = monitors[0]["height"] / monitors[0]["scale"]
                    for edge in ("top", "bottom", "left", "right"):
                        for alignment in ("start", "center", "end"):
                            write_config(config_home, duration, modal_edge=edge, modal_alignment=alignment)

                            def docked(value):
                                rect = value["contentRect"]
                                frame = value["targetRect"]
                                horizontal = edge in ("top", "bottom")
                                span = scene_width - rect["width"] if horizontal else scene_height - rect["height"]
                                position = {"start": 0, "center": span / 2, "end": span}[alignment]
                                aligned = abs((rect["x"] if horizontal else rect["y"]) - position) < 1
                                if edge == "top":
                                    return aligned and rect["y"] == 0 and frame["y"] < 0
                                if edge == "bottom":
                                    return (
                                        aligned
                                        and rect["y"] + rect["height"] == scene_height
                                        and frame["y"] + frame["height"] > scene_height
                                    )
                                if edge == "left":
                                    return aligned and rect["x"] == 0 and frame["x"] < 0
                                return (
                                    aligned
                                    and rect["x"] + rect["width"] == scene_width
                                    and frame["x"] + frame["width"] > scene_width
                                )

                            wait_state(modal_id, monitor, lambda value: value["phase"] == 3 and docked(value))
                    write_config(config_home, duration)
                    wait_state(
                        modal_id,
                        monitor,
                        lambda value: (
                            value["phase"] == 3
                            and value["contentRect"]["x"] + value["contentRect"]["width"] == scene_width
                        ),
                    )
                write_config(config_home, duration, backdrop_opacity=0)
                transparent_modal = wait_state(modal_id, monitor, lambda value: value["backdropOpacity"] == 0)
                require(transparent_modal["modalInputActive"], "Invisible modal backdrop lost outside input")
                write_config(config_home, duration)
                wait_state(modal_id, monitor, lambda value: value["backdropOpacity"] == 0.38)
                write_config(config_home, duration, modal_dismiss=False)
                sticky = wait_state(modal_id, monitor, lambda value: not value["dismissOnOutsideClick"])
                require(sticky["modalInputActive"], "Persistent modal lost its backdrop input")
                write_config(config_home, duration)
                wait_state(modal_id, monitor, lambda value: value["dismissOnOutsideClick"])

                call("closePresentationOn", modal_id, monitor)
                wait_state(modal_id, monitor, lambda value: value["phase"] == 0 and not value["modalInputActive"])
                deadline = time.monotonic() + 2
                while any(modal_layers(name) for name in monitor_names) and time.monotonic() < deadline:
                    time.sleep(0.02)
                require(
                    all(not modal_layers(name) for name in monitor_names),
                    "Idle modal overlay kept a full-screen layer mapped",
                )

                for _ in range(3):
                    call("openPresentationOn", modal_id, monitor)
                    wait_state(modal_id, monitor, lambda value: value["phase"] == 3)
                    call("closePresentationOn", modal_id, monitor)
                    wait_state(modal_id, monitor, lambda value: value["phase"] == 0 and not value["modalInputActive"])
                deadline = time.monotonic() + 2
                while any(modal_layers(name) for name in monitor_names) and time.monotonic() < deadline:
                    time.sleep(0.02)
                require(
                    all(not modal_layers(name) for name in monitor_names),
                    "Closing the modal repeatedly left an overlay mapped",
                )

                current_monitors = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True))
                focused = next((item["name"] for item in current_monitors if item.get("focused")), None)
                if focused in monitor_names:
                    # The instance learns of focus changes, such as the modal's
                    # keyboard focus ending, through Hyprland events, which can
                    # trail hyprctl's answer.
                    deadline = time.monotonic() + 2
                    while time.monotonic() < deadline:
                        if json.loads(call("state", DRAWER_ID) or "{}").get("monitor") == focused:
                            break
                        time.sleep(0.05)
                    call("openPresentationOn", DRAWER_ID, "")
                    wait_state("debug-liquid-drawer", focused, lambda value: value["phase"] == 3)
                    for other in monitor_names:
                        if other != focused:
                            require(
                                not state("debug-liquid-drawer", other)["presented"],
                                "Focused IPC mirrored to another monitor",
                            )
                    call("closePresentationOn", DRAWER_ID, "")
                    wait_state("debug-liquid-drawer", focused, lambda value: value["phase"] == 0)

                if len(monitor_names) > 1:
                    call("openPresentationOn", DRAWER_ID, monitor)
                    wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 3)
                    call("openPresentationOn", DRAWER_ID, monitor_names[1])
                    routed = wait_state("debug-liquid-drawer", monitor_names[1], lambda value: value["phase"] == 3)
                    require(
                        routed["monitor"] == monitor_names[1] and routed["presented"], "Explicit monitor routing failed"
                    )
                    require(
                        state("debug-liquid-drawer", monitor)["presented"], "Opening a second monitor closed the first"
                    )
                    call("closePresentationOn", DRAWER_ID, monitor_names[1])
                    wait_state("debug-liquid-drawer", monitor_names[1], lambda value: value["phase"] == 0)
                    require(
                        state("debug-liquid-drawer", monitor)["presented"], "Closing a second monitor closed the first"
                    )
                    call("closePresentationOn", DRAWER_ID, monitor)
                    wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 0)

                    call("openPresentationOn", modal_id, monitor)
                    call("openPresentationOn", modal_id, monitor_names[1])
                    wait_state(modal_id, monitor, lambda value: value["phase"] == 3)
                    wait_state(modal_id, monitor_names[1], lambda value: value["phase"] == 3)
                    call("closePresentationOn", modal_id, monitor)
                    wait_state(modal_id, monitor, lambda value: value["phase"] == 0)
                    require(state(modal_id, monitor_names[1])["presented"], "Modal dismissal leaked across monitors")
                    require(
                        all(state(modal_id, name)["modalInputActive"] for name in monitor_names),
                        "Closing one modal uncovered another monitor",
                    )
                    call("closePresentationOn", modal_id, monitor_names[1])
                    wait_state(modal_id, monitor_names[1], lambda value: value["phase"] == 0)

                if duration > 0:
                    scene_width = monitors[0]["width"] / monitors[0]["scale"]
                    scene_height = monitors[0]["height"] / monitors[0]["scale"]
                    content_width = drawer["contentRect"]["width"]
                    content_height = drawer["contentRect"]["height"]
                    edge_bleed = drawer["targetRect"]["width"] - content_width
                    call("openPresentationOn", DRAWER_ID, monitor)
                    wait_state("debug-liquid-drawer", monitor, lambda value: value["phase"] == 3)

                    def parked_on_edge(value, edge):
                        rect = value["closedRect"]
                        if edge == "top":
                            return rect["y"] + rect["height"] <= 0
                        if edge == "right":
                            return rect["x"] >= scene_width
                        if edge == "bottom":
                            return rect["y"] >= scene_height
                        return rect["x"] + rect["width"] <= 0

                    def parked_at_distance(value, edge, distance):
                        rect = value["closedRect"]
                        target = value["targetRect"]
                        if edge == "top":
                            return rect["y"] == -target["height"] - distance
                        if edge == "left":
                            return rect["x"] == -target["width"] - distance
                        return rect["x"] == scene_width + distance

                    for solid in (False, True):
                        write_config(config_home, duration, solid=solid)
                        base = wait_state(
                            "debug-liquid-drawer",
                            monitor,
                            lambda value: (
                                value["phase"] == 3
                                and value["paintedShapeCount"] == (2 if solid else 1)
                                and (value["contentRect"]["y"] > 0) == solid
                            ),
                        )
                        top_boundary = base["contentRect"]["y"] if solid else 0
                        if solid:
                            bar_height = top_boundary
                        for edge in ("top", "right", "bottom", "left"):
                            for alignment in ("start", "center", "end"):
                                write_config(config_home, duration, edge, alignment, solid=solid)
                                if edge in ("top", "bottom"):
                                    x = {
                                        "start": 0,
                                        "center": (scene_width - content_width) / 2,
                                        "end": scene_width - content_width,
                                    }[alignment]
                                    y = top_boundary if edge == "top" else (scene_height - content_height)
                                else:
                                    x = 0 if edge == "left" else (scene_width - content_width)
                                    y = {
                                        "start": top_boundary,
                                        "center": (scene_height - content_height) / 2,
                                        "end": scene_height - content_height,
                                    }[alignment]
                                changed = wait_state(
                                    "debug-liquid-drawer",
                                    monitor,
                                    lambda value: (
                                        value["phase"] == 3
                                        and value["paintedShapeCount"] == (2 if solid else 1)
                                        and abs(value["contentRect"]["x"] - x) < 1
                                        and abs(value["contentRect"]["y"] - y) < 1
                                        and parked_on_edge(value, edge)
                                    ),
                                )
                                rect = changed["contentRect"]
                                require(
                                    0 <= rect["x"] <= scene_width - rect["width"]
                                    and 0 <= rect["y"] <= scene_height - rect["height"],
                                    f"Off-screen content for {edge}/{alignment}: {rect}",
                                )
                                if edge == "top" or (edge in ("left", "right") and alignment == "start"):
                                    frame_top = changed["targetRect"]["y"]
                                    require(
                                        frame_top == (top_boundary if solid else -edge_bleed),
                                        f"Incorrect frame bleed for {edge}/{alignment} with solid={solid}: {changed}",
                                    )

                    for solid in (False, True):
                        top_boundary = bar_height if solid else 0
                        for edge, alignment in (("top", "center"), ("left", "start"), ("right", "start")):
                            write_config(config_home, duration, edge, alignment, solid=solid, morph_radius=0)
                            changed = wait_state(
                                "debug-liquid-drawer",
                                monitor,
                                lambda value: (
                                    value["phase"] == 3
                                    and value["paintedShapeCount"] == (2 if solid else 1)
                                    and value["contentRect"]["y"] == top_boundary
                                    and value["targetRect"]["y"] == (top_boundary if solid else -edge_bleed)
                                    and parked_at_distance(value, edge, 4)
                                ),
                            )
                            require(
                                changed["contentRect"]["y"] == top_boundary,
                                f"Wrong zero-contact boundary for {edge}: {changed}",
                            )

                    write_config(config_home, duration, stress=True)
                    stressed = wait_state("debug-liquid-drawer", monitor, lambda value: value["paintedShapeCount"] == 8)
                    require(stressed["inputRegionCount"] == 2, "Stress shapes changed the drawer input mask")
                    call("openPresentationOn", modal_id, monitor)
                    modal_stressed = wait_state(modal_id, monitor, lambda value: value["phase"] == 3)
                    chrome_stressed = wait_state(
                        "debug-liquid-drawer", monitor, lambda value: value["paintedShapeCount"] == 7
                    )
                    require(
                        chrome_stressed["paintedShapeCount"] + modal_stressed["paintedShapeCount"] == 8,
                        "Modal exceeded the per-monitor shape capacity",
                    )
                    call("closePresentationOn", modal_id, monitor)
                    wait_state("debug-liquid-drawer", monitor, lambda value: value["paintedShapeCount"] == 8)
                    require(
                        preview("previewDevice", "output", "Speakers", monitor) == "true",
                        "Stress OSD preview was rejected",
                    )
                    osd_stressed = wait_state(
                        osd_id, monitor, lambda value: value["phase"] == 3 and value["paintedShapeCount"] == 1
                    )
                    chrome_stressed = wait_state(
                        "debug-liquid-drawer", monitor, lambda value: value["paintedShapeCount"] == 7
                    )
                    require(
                        chrome_stressed["paintedShapeCount"] + osd_stressed["paintedShapeCount"] == 8,
                        "OSD exceeded the per-monitor shape capacity",
                    )
                    call("openPresentationOn", modal_id, monitor)
                    modal_stressed = wait_state(modal_id, monitor, lambda value: value["phase"] == 3)
                    chrome_stressed = wait_state(
                        "debug-liquid-drawer", monitor, lambda value: value["paintedShapeCount"] == 6
                    )
                    require(
                        chrome_stressed["paintedShapeCount"]
                        + modal_stressed["paintedShapeCount"]
                        + osd_stressed["paintedShapeCount"]
                        == 8,
                        "OSD and modal exceeded the per-monitor shape capacity",
                    )
                    call("closePresentationOn", modal_id, monitor)
                    wait_state("debug-liquid-drawer", monitor, lambda value: value["paintedShapeCount"] == 7)
                    call("closePresentationOn", osd_id, monitor)
                    wait_state(osd_id, monitor, lambda value: value["phase"] == 0)
                    wait_state("debug-liquid-drawer", monitor, lambda value: value["paintedShapeCount"] == 8)
                    write_config(config_home, duration)
                    wait_state("debug-liquid-drawer", monitor, lambda value: value["paintedShapeCount"] == 1)
            finally:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
                log.flush()
                lines = log_path.read_text().splitlines()
                issues = [
                    line
                    for line in lines
                    if any(term in line.lower() for term in ISSUE_TERMS)
                    and "host portal" not in line.lower()
                    # Quickshell's own packaging, which the shell cannot change.
                    and "Quickshell was built against Qt" not in line
                    # QtWayland's text-input-v3 bookkeeping when focus leaves a surface.
                    and "QWaylandTextInputv3::disableSurface" not in line
                    and not (
                        debug
                        and duration > 0
                        and "LiquidSurface shader capacity " in line
                        and " exceeded; unpainted shapes:" in line
                    )
                ]
                if sys.exc_info()[0] is None:
                    require(not issues, "Runtime issues:\n" + "\n".join(issues[-30:]))
                elif issues:
                    print("Runtime diagnostics:\n" + "\n".join(issues[-15:]), file=sys.stderr)


def main():
    require(shutil.which("qs") is not None, "qs not found")
    require(shutil.which("hyprctl") is not None, "hyprctl not found")
    monitors = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True))
    require(monitors, "No Hyprland monitors found")

    runtime(False, 0, monitors)
    runtime(True, 180, monitors)
    runtime(True, 0, monitors)
    print("live liquid checks: 3 passed")


if __name__ == "__main__":
    main()
