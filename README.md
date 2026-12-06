# larp-performance

A performance-focused fork of [larp](https://github.com/gamingwithhomie/larp),
the compatibility layer that runs an Xbox Series title natively on Windows from
files the user supplies. This fork targets **low-end PCs**: 4–6 GB graphics
cards, laptop GPUs and 16 GB of RAM. The goal is steady real frame rates on that
hardware, not more features.

**This repository contains no game files, code or assets.** You need your own
copy of the game. It is not affiliated with or endorsed by the game's developer
or publisher, or by the upstream larp project.

---

## What this fork changes

Measured on an RTX 3050 Laptop GPU (4 GB) with 16 GB RAM, Series S profile,
1280×720 output, frame generation off, in the same heavy stretch of gameplay:

| | Upstream-based build | This fork |
|---|---|---|
| Real FPS in the heavy stretch | 4.7–5.3 | **13.4–13.5** |
| GPU time per frame there | 81–122 ms | **25–27 ms** |
| Real-frame median over a session | 11.1 FPS | **14.3 FPS** |
| Mission loading | ~2 min at under 1 FPS | **~30 s** |
| Graphics memory in use | 5.7 GB on a 4 GB card | bounded by the card's budget |

These figures come from single play sessions, not a controlled benchmark.
Your results will vary.

### Card memory on 4–6 GB cards
On a small card the layer's own copies of game memory filled the card while the
world loaded, before textures and render targets arrived. Windows then paged
whatever it chose into system memory, and every render pass slowed down. Below
a 6 GB budget the fork now:
- places copies only while use stays under 60% of the budget (was 80%),
- caps card-side copies at a sixth of the budget and mapped memory windows at a
  quarter (were fixed at 1 GB and 4 GB),
- keeps no empty 128 MB block of card memory as a spare.

`LARP_SMALL_CARD=1` or `0` forces the mode on or off.

### Barriers
Each texture transition the game asked for was recorded as a separate
full-pipeline barrier, so a call with ten transitions drained the GPU ten times.
The transitions of one call are now recorded as one barrier group, in the same
order.

### Faster launches
Every launch rebuilt the whole cached pipeline list, about 88,000 pipelines,
re-translating each pipeline's shaders only to find its compiled blob already on
disk. That took 2+ minutes at the menu. The fork remembers which pipelines are
already on disk (per GPU, driver and build) and skips them. Each one is made
from its blob at its first draw. The first launch of a new build still does the
full pass.

### Lookup cost
Address lookups for buffers that miss no longer walk the whole buffer map under
its lock.

---

## Quick start

1. Get a working upstream larp package (the FULL zip from the
   [upstream releases](https://github.com/gamingwithhomie/larp/releases)) and
   set it up as its README says (`configure.cmd`, point it at your game folder).
2. Build this fork (below) and replace `Larp\bin\larp.exe` with
   `target\release\larp.exe`.
3. Launch with `series-s.cmd`. On a 4 GB card, set `stream_budget = 2000` in
   `options.ini`.

For testing and measuring, use the low-end launcher instead. It keeps its own
saves, cache and per-run logs in a state folder:

```powershell
tools\run-low-end.cmd -LarpExe C:\path\to\Larp\bin\larp.exe -GameExe "C:\path\to\game\game_scarlett_master.exe" -StateDirectory C:\larp-low-end
```

| Option | What it does |
|---|---|
| `-StreamBudgetMB 2000` | Streamed texture budget. Too low and textures pop in and out; too high and the card overflows. 2000 suits a 4 GB card. |
| `-RenderScale 0.5` | Internal render scale under DLSS/FSR. 0.5 renders 640×360 for 720p output. Below about 0.45, lighting and shadows break up. |
| `-FrameGeneration 2x` | Generated frames between real ones (`off`, `2x`, `3x`, `4x`). Doubles displayed FPS; input still runs at the real frame rate. |
| `-FrameGenerator fsr` | `fsr` or `mvfg` on any card; `dlss` needs an RTX 40 series or newer. |
| `-Upscaler dlss` | `dlss` or `fsr`; default is the game's setting. |
| `-CardTimes` | Logs GPU time by pass and pipeline. Adds overhead, so leave it off when measuring frame rate. |

To summarize a run's log against a target frame rate:

```powershell
tools\summarize-run.cmd -Log C:\larp-low-end\logs\<run>\play.log.err -TargetFps 20
```

It prints the real-frame median, p95/p99, worst hitch, GPU and CPU time per
frame and memory use, plus the heaviest GPU passes when `-CardTimes` was on.

---

## Known issues

- **Lighting and shadows:** in some scenes light comes from the wrong direction
  and shadows flicker. The cause is not yet found.
- **Hitches:** streaming and loading spikes of 1–3 s still happen.
- **20 FPS is not reached yet** in heavy scenes on a 4 GB card.

## Planned

- Skip ray-tracing position copies for geometry that has not changed (3–5 ms per frame).
- Merge the ~200 command lists per frame into fewer submissions.
- Skip depth-texture twin copies when nothing was written.
- Narrow barrier synchronization to the stages that need it.

Each of these needs checking in the game, so each lands only after a test run.

---

## Building from source

Requirements: Windows 10/11 x64, Rust (the toolchain in `rust-toolchain.toml`),
Visual Studio 2022 C++ Build Tools and the Windows 10/11 SDK.

```powershell
cargo test -p larp-gpu --lib
cargo build --release -p larp
```

The executable is `target\release\larp.exe`. `cargo build --profile tracy -p larp --features tracy`
builds a profiling version for the [Tracy](https://github.com/wolfpld/tracy)
profiler.

Docs: [low-memory renderer design](docs/low-memory-renderer.md),
[low-end performance profile](docs/low-end-performance.md),
[environment variables](docs/environment-variables.md).

---

## Credits and license

This fork builds on the work of the upstream projects and their contributors:

- **[larp](https://github.com/gamingwithhomie/larp)** (Community Enhanced Fork)
  and its contributors and maintainers. See its README for the full list.
- **CNF** (`larp` commit `1c2a608`, `GPL-3.0-or-later`), the original base.
- **[VIctory](https://github.com/Marvisak/VIctory)** by Marvisak and contributors (`GPL-3.0-or-later`).
- **[Darner](https://github.com/tyr0nsur/Darner)** and contributors (`GPL-3.0-or-later`).
- **[XCL](https://github.com/ivall/xcl)** by ivall and contributors (`GPL-2.0-only`), as a behavioral reference.

Licensed under **GPL-3.0-or-later**. See [LICENSE](LICENSE).
