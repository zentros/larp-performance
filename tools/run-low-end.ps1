# Launch a Series S session at 1280x720, frame generation off unless asked for.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$LarpExe,
    [Parameter(Mandatory)][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$GameExe,
    [Parameter(Mandatory)][string]$StateDirectory,
    [ValidateRange(1, 3976)][int]$StreamBudgetMB = 2000,
    [ValidateSet('auto', 'dlss', 'fsr')][string]$Upscaler = 'auto',
    # Linear render scale under DLSS/FSR. 0.5 renders 640x360 for 720p output.
    # Lower scales leave lighting and temporal effects too few pixels to
    # resolve (0.333 gave 432x240 and flashing, splotchy lighting).
    [ValidateRange(0.34, 1.0)][double]$RenderScale = 0.5,
    # Generated pictures between the game's frames. Real frames are still
    # what -CardTimes and the frame line measure.
    [ValidateSet('off', '2x', '3x', '4x')][string]$FrameGeneration = 'off',
    # What generates them: fsr and mvfg run on any card, dlss needs an RTX 40
    # or newer.
    [ValidateSet('fsr', 'mvfg', 'dlss')][string]$FrameGenerator = 'fsr',
    # Sum the GPU's time by pass and pipeline (LARP_CARD_TIMES) and log the
    # heaviest next to each frame line. Costs a few timestamps per list.
    [switch]$CardTimes,
    # Let a Tracy build wait this many seconds for tracy-capture to connect.
    [ValidateRange(0, 600)][int]$TracyWaitSeconds = 0
)

$ErrorActionPreference = 'Stop'
$larp = (Get-Item -LiteralPath $LarpExe).FullName
$game = (Get-Item -LiteralPath $GameExe).FullName
$state = (New-Item -ItemType Directory -Force -Path $StateDirectory).FullName
$bin = Split-Path -Parent $larp
$logName = 'low-end-{0:yyyyMMdd-HHmmssfff}-{1}' -f (Get-Date), $PID
$logs = New-Item -ItemType Directory -Force -Path (Join-Path $state "logs\$logName")

$settings = @{
    LARP_CACHE_DIR = Join-Path $state 'cache'
    LARP_DATA_DIR = Join-Path $state 'data'
    LARP_NATIVE_OUTPUT = '1280x720'
    LARP_FRAME_GENERATION = $FrameGeneration
    LARP_FRAME_GENERATOR = $FrameGenerator
    LARP_FG_BACKEND = 'ngx'
    LARP_MFG_UNLOCKER = '0'
    LARP_DLSS_PATH = Join-Path $bin 'dlss'
    LARP_FSR_PATH = Join-Path $bin 'fsr'
    LARP_UPSCALER_SCALE = $RenderScale.ToString([Globalization.CultureInfo]::InvariantCulture)
}
if ($Upscaler -ne 'auto') {
    $settings.LARP_UPSCALER = $Upscaler
}
if ($CardTimes) {
    $settings.LARP_CARD_TIMES = '1'
}
if ($TracyWaitSeconds -gt 0) {
    $settings.LARP_TRACY_WAIT = "$TracyWaitSeconds"
}
if (-not $env:LARP_LOG) {
    $log = 'warn,larp_gpu::host=info,larp_gpu::pager=info,larp_gpu::dlss=info,larp_gpu::dlssfg=info,larp_gpu::shadow=info,larp_gpu::copystat=debug'
    if ($CardTimes) {
        $log += ',larp_gpu::cardzones=info,larp_gpu::framewaits=info,larp_gpu::tablefill=info,larp_gpu::descriptor=info'
    }
    $settings.LARP_LOG = $log
}

$previous = @{}
$arguments = @('run', ('"{0}"' -f $game), '--execute', '--console',
    'series-s', '--stream-budget', $StreamBudgetMB, '--', '-skipToIIS')
try {
    foreach ($name in $settings.Keys) {
        $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
        [Environment]::SetEnvironmentVariable($name, $settings[$name], 'Process')
    }
    $fg = if ($FrameGeneration -eq 'off') { 'off' } else { "$FrameGeneration ($FrameGenerator)" }
    Write-Host "Low-end profile: Series S, 1280x720, render scale $RenderScale, frame generation $fg, ${StreamBudgetMB} MB streaming budget"
    Write-Host "Run logs: $($logs.FullName)"
    $process = Start-Process -FilePath $larp -ArgumentList $arguments -WorkingDirectory $state -PassThru `
        -RedirectStandardOutput (Join-Path $logs.FullName 'play.log') `
        -RedirectStandardError (Join-Path $logs.FullName 'play.log.err')
} finally {
    foreach ($name in $previous.Keys) {
        [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
    }
}
$null = $process.Handle
$process.WaitForExit()
exit $process.ExitCode
