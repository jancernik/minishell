# Performance reference

Measured 2026-11-21 on three LG 2560 × 1440 monitors at 144 Hz, an RTX 4070 Ti with NVIDIA 620.73.04, Qt 6.12.0, Quickshell 0.3.2 and Hyprland 0.57.2.

## Method

Each configuration ran as the session's shell. After 20 s to settle, `tools/measure.py snapshot` sampled memory and 5 s of CPU. `tools/measure.py cycle` then opened and closed the indicator drawer 20 times on one monitor, with frame timing logged as described in [development.md](development.md#measuring). The blurred power modal was opened and closed, and IPC answers were timed for 12 s after it closed, to catch a stall. Screenshots with the drawer open were compared region by region.

## Results

| | Vulkan | OpenGL, threaded | OpenGL, threaded, dmabuf |
| --- | --- | --- | --- |
| video memory, idle | 1735 MiB | 436 MiB | 436 MiB |
| video memory, modal open | 1772 MiB | 529 MiB | 529 MiB |
| resident memory, idle | 2106 MiB | 963 MiB | 870 MiB |
| pinned driver memory, idle | 641 MiB | 96 MiB | 96 MiB |
| threads | 126 | 41 | 41 |
| CPU idle | 0.4 % | 0.2 % | 0.2 % |
| CPU per drawer open and close | 0.31 s | 0.31 s | 0.30 s |
| drawer animation, median fps | 145 | 145 | 145 |
| p95 frame interval | 7.2 ms | 7.1 ms | 7.2 ms |
| slowest IPC answer after the modal closed | 46 ms | 46 ms | 46 ms |

With the final defaults (OpenGL, threaded loop, dmabufs, idle modal hosts unmapped) the shell settled at 287 MiB of video memory, 834 MiB resident and 90 MiB pinned. A 12-minute soak as the session's shell repeated 84 times: open and close the indicator drawer, open and close the blurred power modal, show an OSD message, open and close the notification center. Threads (35), file descriptors (230) and video memory stayed level, no modal host stayed mapped while idle, and the slowest IPC answer after a modal closed took 207 ms. Resident memory rose from 834 to 920 MiB, most of it in one step between the 60th and 80th cycle; a longer soak is needed to tell heap growth from a leak.

Per window on OpenGL, a 64 × 64 surface adds about 2 MiB of video memory, 15 MiB resident and one render thread. Merging the twelve corner masks into six strips, one per screen edge, took the shell from 834 to 738 MiB resident, 35 to 29 threads and 230 to 181 file descriptors; video memory stayed at about 285 MiB. Screenshots of all twelve corners match the separate masks pixel for pixel.

Isolated windows: one 1 × 1 window costs 71 MiB of video memory with Vulkan and about 8 MiB with OpenGL; eight cost 555 MiB and 22 MiB. A hidden window releases its device.

The previous default, Vulkan, used 1708 MiB after three hours of use, with 21 Vulkan devices for the 21 mapped surfaces, and stayed level over that time. Idle, the shell draws nothing and uses no GPU time.

## Panel motion

Measured 2026-12-24 at 120 Hz on one 2560 × 1440 monitor with the GPU above and Qt 6.12.1. The previous and current motion ran in turns in the same test copy, three opens and closes at a time, with `liquid.motionDuration` at 450.

| | previous | current |
| --- | --- | --- |
| CPU per open and close, sound panel | 166 to 193 ms | 110 to 113 ms |
| CPU per open and close, notifications | 146 to 173 ms | 90 to 93 ms |
| GPU use while opening and closing | 10.4 % | 9.9 % |

Over 1206 frames of movement across all panels, the longest took 11.0 ms and none was late. Over 24 quick repeats, `QV4_GC_TIMELIMIT=0` kept the CPU cost between 97 and 110 ms. Without it one run stayed level and another rose from 102 to 237 ms.
