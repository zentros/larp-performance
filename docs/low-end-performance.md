# Low-end performance profile

The Windows launcher is an opt-in starting point for 4 GiB GPUs. It selects Series S,
requests 1280×720 output, disables frame generation, and uses a 2,000 MB game
streaming budget. With DLSS or FSR enabled, it requests a one-third linear render
scale. Upscaled frames are still game-rendered frames.

Run from the repository root with Windows PowerShell. Use absolute paths to a Larp
release and the game executable. The state directory contains the saves, settings,
cache, and per-run logs. Copy the existing release's `data` and `cache` folders into
it first to carry over saves and reuse the same build's caches. Pass `-Upscaler dlss`
on a supported NVIDIA GPU or `-Upscaler fsr` with the matching runtime installed.
Omit that switch to use the current game setting or environment override.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\run-low-end.ps1 `
    -LarpExe 'C:\path\to\Larp\bin\larp.exe' `
    -GameExe 'D:\path\to\game_scarlett_master.exe' `
    -StateDirectory 'C:\path\to\larp-low-end' -Upscaler dlss
```

## Benchmark plan

1. Warm the caches, load the same save, and capture at least 60 seconds along the
   same gameplay route with frame generation off in both runs. Keep camera and
   graphics settings fixed for the resolution comparison.
2. Compare the host FPS and GPU time, and the 95th-percentile time between
   presents, in `play.log.err`. Check the F9 panel for memory pressure. A 15 FPS
   floor corresponds to 66.7 ms per frame, and 20 FPS corresponds to 50 ms.
3. If the run still misses the target, test the upscaler and streaming budget
   individually. Use `-StreamBudgetMB` only when testing memory pressure. An
   excessively small budget can increase streaming churn.

## Starting observation

Existing gameplay logs from an RTX 3050 Laptop GPU with 4 GiB VRAM showed about
5–6 FPS after pipeline compilation settled. Many slow samples spent approximately
100–128 ms on the GPU and 4–10 ms preparing the frame. The run had FSR frame
generation enabled, a 3840×2160 swap chain at startup, and a 1920×1080 DLSS output
context. It already used the 2,000 MB streaming override. These are historical
observations and a controlled comparison is needed to measure any speedup.

## Initial 720p test

Larp 1.1.7 confirmed Series S, 1280×720 and frame generation off in the startup
log. Window telemetry briefly showed 16–18 FPS in the prologue. After a stall
during which the log reported a pipeline wait, samples recovered to 13–15 FPS
in the next prologue scene. GPU-wide memory use reached about 3.9 of 4 GiB.
This run did not establish a stable 15 FPS floor or a same-scene speedup.
