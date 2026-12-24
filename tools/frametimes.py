#!/usr/bin/env python3
"""Frame pacing per window from a Quickshell log.

Start the shell with QT_LOGGING_RULES="qt.scenegraph.time.renderloop=true"
and pass its log on stdin, each line prefixed with a millisecond or finer
timestamp such as "2026-11-21 20:19:15.123456". `qs log --log-times` keeps
only whole seconds, too coarse for frame intervals. Each window's frames are
grouped into bursts, runs of frames no more than --gap ms apart, such as one
drawer animation. For every burst it prints the frame count, the frame rate,
interval percentiles, the longest interval and the render thread's time.
"""

import argparse
import collections
import itertools
import re
import statistics
import sys
from datetime import datetime

LINE = re.compile(
    r"^(?P<time>\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3,6}).*?\[window (?P<window>0x[0-9a-f]+)\]"
    r"\[render thread [^\]]+\] syncAndRender: frame rendered in (?P<total>\d+)ms, "
    r"sync=(?P<sync>\d+), render=(?P<render>\d+), swap=(?P<swap>\d+)"
)


def percentile(values, fraction):
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, int(fraction * (len(ordered) - 1) + 0.5))]


def bursts(frames, gap):
    current = []
    for frame in frames:
        if current and (frame[0] - current[-1][0]).total_seconds() * 1000 > gap:
            yield current
            current = []
        current.append(frame)
    if current:
        yield current


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--gap", type=float, default=100, help="ms between frames that ends a burst")
    parser.add_argument("--min-frames", type=int, default=10, help="smallest burst to report")
    parser.add_argument("--refresh", type=float, default=144, help="display refresh rate in Hz")
    args = parser.parse_args()

    windows = collections.defaultdict(list)
    for line in sys.stdin:
        match = LINE.search(line)
        if match:
            stamp = datetime.strptime(match["time"], "%Y-%m-%d %H:%M:%S.%f")
            windows[match["window"]].append((stamp, int(match["total"]), int(match["render"])))

    budget = 1000 / args.refresh
    for window, frames in windows.items():
        for burst in bursts(frames, args.gap):
            span = (burst[-1][0] - burst[0][0]).total_seconds()
            if len(burst) < args.min_frames or span <= 0:
                continue
            intervals = [(b[0] - a[0]).total_seconds() * 1000 for a, b in itertools.pairwise(burst)]
            late = sum(1 for interval in intervals if interval > budget * 1.5)
            print(
                f"{window} {burst[0][0]:%H:%M:%S.%f}"[:-3]
                + f" frames={len(burst)} fps={(len(burst) - 1) / span:.0f}"
                + f" interval p50={percentile(intervals, 0.5):.1f} p95={percentile(intervals, 0.95):.1f}"
                + f" max={max(intervals):.0f}ms late={late}"
                + f" render mean={statistics.mean(f[2] for f in burst):.1f} max={max(f[2] for f in burst)}ms"
            )


if __name__ == "__main__":
    main()
