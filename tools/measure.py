#!/usr/bin/env python3
"""Resource snapshot of a running minishell (Quickshell) instance.

Reads /proc, nvidia-smi and DRM fdinfo; it never changes the shell. `cycle`
also opens and closes a presentation through IPC to expose per-interaction
cost and growth.
"""

import argparse
import collections
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

CLOCK_TICKS = os.sysconf("SC_CLK_TCK")
REPO = Path(__file__).resolve().parent.parent


def find_pid(config_path):
    target = str(Path(config_path).resolve())
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            argv = (entry / "cmdline").read_bytes().split(b"\0")
        except OSError:
            continue
        args = [arg.decode(errors="replace") for arg in argv if arg]
        if not args or Path(args[0]).name not in ("qs", "quickshell"):
            continue
        if "ipc" in args[1:3]:
            continue
        for index, arg in enumerate(args):
            if arg == "-p" and index + 1 < len(args) and str(Path(args[index + 1]).resolve()) == target:
                return int(entry.name)
    return None


def status_fields(pid):
    fields = {}
    for line in Path(f"/proc/{pid}/status").read_text().splitlines():
        key, _, value = line.partition(":")
        if value.strip().endswith("kB"):
            fields[key] = int(value.split()[0])
    return fields


def rollup(pid):
    fields = {}
    for line in Path(f"/proc/{pid}/smaps_rollup").read_text().splitlines()[1:]:
        key, _, value = line.partition(":")
        fields[key] = int(value.split()[0])
    return fields


def threads(pid):
    names = collections.Counter()
    ticks = {}
    for task in Path(f"/proc/{pid}/task").iterdir():
        try:
            name = (task / "comm").read_text().strip()
            stat = (task / "stat").read_text()
        except OSError:
            continue
        names[name] += 1
        parts = stat[stat.rindex(")") + 2 :].split()
        ticks[task.name] = (name, int(parts[11]) + int(parts[12]))
    return names, ticks


def process_ticks(pid):
    stat = Path(f"/proc/{pid}/stat").read_text()
    parts = stat[stat.rindex(")") + 2 :].split()
    return int(parts[11]) + int(parts[12])


def nvidia_vram(pid):
    if not shutil.which("nvidia-smi"):
        return None
    output = subprocess.run(
        ["nvidia-smi", "--query-compute-apps=pid,used_memory", "--format=csv,noheader,nounits"],
        check=False,
        capture_output=True,
        text=True,
        timeout=10,
    ).stdout
    for line in output.splitlines():
        owner, _, used = line.partition(",")
        if owner.strip() == str(pid):
            return int(used)
    # Graphics-only clients are missing from the compute query.
    output = subprocess.run(["nvidia-smi"], check=False, capture_output=True, text=True, timeout=10).stdout
    for line in output.splitlines():
        parts = line.split()
        if str(pid) in parts and parts[-2].endswith("MiB"):
            return int(parts[-2][:-3])
        if str(pid) in parts and parts[-1].endswith("MiB|"):
            return int(parts[-1][:-4])
    return 0


def drm_memory(pid):
    """Per-client DRM memory from fdinfo, for drivers that report it."""
    totals = collections.Counter()
    seen = set()
    for info in Path(f"/proc/{pid}/fdinfo").iterdir():
        try:
            text = info.read_text()
        except OSError:
            continue
        fields = dict(line.split(":", 1) for line in text.splitlines() if ":" in line)
        client = fields.get("drm-client-id", "").strip()
        if not client or client in seen:
            continue
        seen.add(client)
        for key, value in fields.items():
            if key.startswith(("drm-total-", "drm-resident-")):
                amount, *unit = value.split()
                scale = {"KiB": 1, "MiB": 1024, "GiB": 1024 * 1024}.get(unit[0] if unit else "KiB", 1)
                totals[key] += int(amount) * scale
    return {key: value // 1024 for key, value in totals.items()}


def snapshot(pid, cpu_seconds):
    start_ticks = process_ticks(pid)
    _, start_threads = threads(pid)
    time.sleep(cpu_seconds)
    end_ticks = process_ticks(pid)
    names, end_threads = threads(pid)
    status = status_fields(pid)
    summary = rollup(pid)
    busiest = sorted(
        ((end - start_threads.get(tid, (name, end))[1], name) for tid, (name, end) in end_threads.items()), reverse=True
    )[:3]
    return {
        "pid": pid,
        "uptimeSeconds": round(time.time() - Path(f"/proc/{pid}").stat().st_mtime),
        "vramMiB": nvidia_vram(pid),
        "drmMiB": drm_memory(pid),
        "rssMiB": status.get("VmRSS", 0) // 1024,
        "peakRssMiB": status.get("VmHWM", 0) // 1024,
        "pssMiB": summary.get("Pss", 0) // 1024,
        "anonMiB": status.get("RssAnon", 0) // 1024,
        "pinnedShmemMiB": status.get("RssShmem", 0) // 1024,
        "threads": sum(names.values()),
        "renderThreads": names.get("QSGRenderThread", 0),
        # NVIDIA starts one "[vkps] Update" thread per Vulkan device.
        "vulkanDevices": names.get("[vkps] Update", 0),
        "fds": len(os.listdir(f"/proc/{pid}/fd")),
        "cpuPercent": round(100 * (end_ticks - start_ticks) / CLOCK_TICKS / cpu_seconds, 2),
        "cpuSampleSeconds": cpu_seconds,
        "busiestThreads": [{"name": name, "ticks": ticks} for ticks, name in busiest if ticks],
    }


def ipc(config_path, *args):
    return subprocess.run(
        ["qs", "ipc", "-p", str(config_path), "call", *args], check=False, capture_output=True, text=True, timeout=10
    ).stdout.strip()


def cycle(config_path, pid, presentation, monitor, count, hold):
    before = snapshot(pid, 1)
    start_ticks = process_ticks(pid)
    started = time.monotonic()
    for _ in range(count):
        ipc(config_path, "liquid", "openPresentationOn", presentation, monitor)
        time.sleep(hold)
        ipc(config_path, "liquid", "closePresentationOn", presentation, monitor)
        time.sleep(hold)
    elapsed = time.monotonic() - started
    cpu = (process_ticks(pid) - start_ticks) / CLOCK_TICKS
    time.sleep(2)
    after = snapshot(pid, 1)
    return {
        "presentation": presentation,
        "monitor": monitor,
        "cycles": count,
        "cpuSecondsPerCycle": round(cpu / count, 4),
        "cpuPercentDuringCycles": round(100 * cpu / elapsed, 1),
        "rssDeltaMiB": after["rssMiB"] - before["rssMiB"],
        "vramDeltaMiB": (after["vramMiB"] or 0) - (before["vramMiB"] or 0),
        "fdDelta": after["fds"] - before["fds"],
        "threadDelta": after["threads"] - before["threads"],
        "before": before,
        "after": after,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--path", default=str(REPO), help="config path the instance was started with")
    parser.add_argument("--pid", type=int)
    sub = parser.add_subparsers(dest="command")
    snap = sub.add_parser("snapshot")
    snap.add_argument("--cpu-seconds", type=float, default=10)
    cyc = sub.add_parser("cycle")
    cyc.add_argument("--presentation", default="shell-indicators")
    cyc.add_argument("--monitor", default="")
    cyc.add_argument("--count", type=int, default=20)
    cyc.add_argument("--hold", type=float, default=0.8)
    args = parser.parse_args()

    pid = args.pid or find_pid(args.path)
    if pid is None:
        sys.exit(f"no running instance for {args.path}")
    if args.command == "cycle":
        result = cycle(args.path, pid, args.presentation, args.monitor, args.count, args.hold)
    else:
        result = snapshot(pid, getattr(args, "cpu_seconds", 10))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
