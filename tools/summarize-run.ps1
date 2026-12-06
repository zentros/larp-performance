# Summarize a run's play.log.err: real-frame pacing against a target, GPU time,
# memory, and the heaviest GPU work when the run used -CardTimes.
#
#   powershell -NoProfile -File .\tools\summarize-run.ps1 -Log <path>\play.log.err [-TargetFps 30] [-SkipSeconds 30]
#
# Present-interval figures come in windows of about five seconds; the summary
# reports the median of the window medians and the worst window's p95, p99 and
# longest interval, so it is a close bound rather than an exact percentile.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$Log,
    [ValidateRange(1, 240)][double]$TargetFps = 30,
    # Leave out loading and shader warm-up at the start of the run.
    [ValidateRange(0, 3600)][double]$SkipSeconds = 30
)

$ErrorActionPreference = 'Stop'
$ansi = [regex]'\x1b\[[0-9;]*m'
$stamp = [regex]'^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d+)Z'
$presents = [regex]'times between presents over (\d+) frames: shortest ([\d.]+) ms, median ([\d.]+), 95th percentile ([\d.]+), 99th ([\d.]+), longest ([\d.]+)'
$frameLine = [regex]'([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) ms preparing.*?; ([\d.]+) ms on the GPU.*?\), (\d+) draws/frame'
$cardLine = [regex]"the card's time by what ran .*?graphics queue ([\d.]+) ms.*?compute queue ([\d.]+) ms.*?the heaviest as ms a frame \(stretches a frame, the longest stretch in ms\): (.*?); the draws of all pipelines"
$memLine = [regex]'memory: process (\d+) MB private'

$windows = @(); $frames = @(); $cards = @(); $mem = @()
$start = $null
foreach ($raw in [IO.File]::ReadLines((Get-Item -LiteralPath $Log).FullName)) {
    $line = $ansi.Replace($raw, '')
    $t = $stamp.Match($line)
    if (-not $t.Success) { continue }
    $time = [datetime]::Parse($t.Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture)
    if (-not $start) { $start = $time }
    if (($time - $start).TotalSeconds -lt $SkipSeconds) { continue }
    if (($m = $presents.Match($line)).Success) {
        $windows += [pscustomobject]@{
            Frames = [int]$m.Groups[1].Value; Median = [double]$m.Groups[3].Value
            P95 = [double]$m.Groups[4].Value; P99 = [double]$m.Groups[5].Value; Longest = [double]$m.Groups[6].Value
        }
    } elseif (($m = $frameLine.Match($line)).Success) {
        $frames += [pscustomobject]@{
            Ms = [double]$m.Groups[2].Value; Prep = [double]$m.Groups[3].Value
            Gpu = [double]$m.Groups[4].Value; Draws = [int]$m.Groups[5].Value
        }
    } elseif (($m = $cardLine.Match($line)).Success) {
        $cards += $m
    } elseif (($m = $memLine.Match($line)).Success) {
        $mem += [int]$m.Groups[1].Value
    }
}

function Get-Median([double[]]$values) {
    if (-not $values) { return [double]::NaN }
    $sorted = $values | Sort-Object
    $sorted[[math]::Floor(($sorted.Count - 1) / 2)]
}

$budget = 1000.0 / $TargetFps
Write-Host ("Target {0} FPS = {1:N1} ms per real frame; first {2} s of the log skipped" -f $TargetFps, $budget, $SkipSeconds)
if ($windows) {
    $medianOfMedians = Get-Median ($windows | ForEach-Object Median)
    $worst = $windows | Sort-Object P95 -Descending | Select-Object -First 1
    $hitch = ($windows | Measure-Object Longest -Maximum).Maximum
    $over = @($windows | Where-Object { $_.Median -gt $budget }).Count
    Write-Host ("Real frames: median {0:N1} ms ({1:N1} FPS); worst window p95 {2:N1} ms, p99 {3:N1} ms; worst hitch {4:N1} ms" -f `
        $medianOfMedians, (1000.0 / $medianOfMedians), $worst.P95, $worst.P99, $hitch)
    Write-Host ("Windows with a median over budget: {0} of {1}" -f $over, $windows.Count)
} else {
    Write-Host 'No present-interval lines found (is larp_gpu::host logged at info?).'
}
if ($frames) {
    Write-Host ("Per frame (median of windows): {0:N1} ms total, {1:N1} ms preparing, {2:N1} ms on the GPU, {3} draws" -f `
        (Get-Median ($frames | ForEach-Object Ms)), (Get-Median ($frames | ForEach-Object Prep)),
        (Get-Median ($frames | ForEach-Object Gpu)), [int](Get-Median ($frames | ForEach-Object Draws)))
}
if ($mem) {
    Write-Host ("Process private memory: {0} MB to {1} MB" -f ($mem | Measure-Object -Minimum).Minimum, ($mem | Measure-Object -Maximum).Maximum)
}
if ($cards) {
    $last = $cards[-1]
    Write-Host ("GPU time by what ran (last report): graphics queue {0} ms, compute queue {1} ms per frame. Heaviest:" -f `
        $last.Groups[1].Value, $last.Groups[2].Value)
    $last.Groups[3].Value -split '; ' | Select-Object -First 15 | ForEach-Object { Write-Host "  $_" }
} else {
    Write-Host 'No GPU-time breakdown in this log (run with -CardTimes for one).'
}
