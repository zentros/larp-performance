# Launch a Series S session with a smaller output and no frame generation.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$LarpExe,
    [Parameter(Mandatory)][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$GameExe,
    [Parameter(Mandatory)][string]$StateDirectory,
    [ValidateRange(1, 3976)][int]$StreamBudgetMB = 2000,
    [ValidateSet('auto', 'dlss', 'fsr')][string]$Upscaler = 'auto'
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
    LARP_FRAME_GENERATION = 'off'
    LARP_FG_BACKEND = 'ngx'
    LARP_MFG_UNLOCKER = '0'
    LARP_DLSS_PATH = Join-Path $bin 'dlss'
    LARP_FSR_PATH = Join-Path $bin 'fsr'
    LARP_UPSCALER_SCALE = '0.333333'
}
if ($Upscaler -ne 'auto') {
    $settings.LARP_UPSCALER = $Upscaler
}
if (-not $env:LARP_LOG) {
    $settings.LARP_LOG = 'warn,larp_gpu::host=info,larp_gpu::pager=info,larp_gpu::dlss=info,larp_gpu::dlssfg=info'
}

$previous = @{}
$arguments = @('run', ('"{0}"' -f $game), '--execute', '--console',
    'series-s', '--stream-budget', $StreamBudgetMB, '--', '-skipToIIS')
try {
    foreach ($name in $settings.Keys) {
        $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
        [Environment]::SetEnvironmentVariable($name, $settings[$name], 'Process')
    }
    Write-Host "Low-end profile: Series S, 720p, frame generation off, ${StreamBudgetMB} MB streaming budget"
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
