<#
.SYNOPSIS
    Measures the release version and fails if it is over a budget of budgets.json. Shows a window for about 40 seconds, but
    never takes the focus, and uses settings of its own.
#>
param([Parameter(Mandatory)] [string] $Exe)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$budgets = Get-Content "$root/budgets.json" -Raw | ConvertFrom-Json
$Exe = (Resolve-Path $Exe).Path
$folder = "$root/build/bench"
Remove-Item $folder -Recurse -Force -ErrorAction Ignore
New-Item -ItemType Directory -Force $folder | Out-Null

function Start-Program([string[]] $Arguments) {
    Start-Process $Exe (@('--data', "`"$folder`"", '--quiet') + $Arguments) -PassThru
}
function Get-Usage($Process) {
    $Process.Refresh()
    if ($Process.HasExited) { throw "The program ended by itself with $($Process.ExitCode)." }
    @{ memory = $Process.PrivateMemorySize64 / 1MB; cpu = $Process.TotalProcessorTime.TotalSeconds }
}
$out = "$folder/out.txt"
$process = Start-Process $Exe '--bench', '--data', "`"$folder`"" -PassThru -Wait -RedirectStandardOutput $out
if ($process.ExitCode -ne 0) { throw "The program ended with $($process.ExitCode)." }
$times = Get-Content $out -Raw | ConvertFrom-Json
if ($times.apps -lt 1) { throw 'No apps were found, so nothing real was measured.' }

# A long history with a large image as the newest
$history = "$folder/history"
New-Item -ItemType Directory -Force "$history/clipboard" | Out-Null
$now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$lines = [Text.StringBuilder]::new()
foreach ($i in 1..3000) { [void]$lines.Append("{""id"":$i,""at"":$($now - 4000 + $i),""kind"":""text"",""bytes"":240,""hash"":""$('{0:x}' -f $i)"",""text"":""$("clip $i ".PadRight(240, 'x'))""}`n") }
Add-Type -AssemblyName System.Drawing
$image = [Drawing.Bitmap]::new(3840, 2160)
$image.Save("$history/clipboard/3001.png", [Drawing.Imaging.ImageFormat]::Png)
$image.Dispose()
$bytes = (Get-Item "$history/clipboard/3001.png").Length
[void]$lines.Append("{""id"":3001,""at"":$now,""kind"":""image"",""bytes"":$bytes,""hash"":""abc"",""width"":3840,""height"":2160}`n")
[IO.File]::WriteAllText("$history/clipboard/index.jsonl", $lines)

# Hidden, with results, and in the clipboard, after they have settled. At the same time: processor time is counted for each
# of them alone
$hidden = Start-Program @()
$shown = Start-Program @('--show', '--type', 're')
$clips = Start-Process $Exe '--data', "`"$history`"", '--quiet', '--show', '--view', 'clipboard' -PassThru
try {
    Start-Sleep 6
    $before = (Get-Usage $hidden), (Get-Usage $shown), (Get-Usage $clips)
    $clock = [Diagnostics.Stopwatch]::StartNew()
    Start-Sleep 20
    $after = (Get-Usage $hidden), (Get-Usage $shown), (Get-Usage $clips)
    $idle = 0..2 | ForEach-Object { ($after[$_].cpu - $before[$_].cpu) / $clock.Elapsed.TotalSeconds * 100 }
} finally {
    $hidden, $shown, $clips | Where-Object { -not $_.HasExited } | ForEach-Object { $_.Kill() }
}

$measured = [ordered]@{
    hidden_mb              = $after[0].memory
    results_mb             = $after[1].memory
    clipboard_mb           = $after[2].memory
    idle_percent_of_a_core = ($idle | Measure-Object -Maximum).Maximum
    open_ms                = $times.open_ms
    frame_ms               = $times.frame_ms
    program_mb             = (Get-Item $Exe).Length / 1MB
}
$over = @()
foreach ($name in $measured.Keys) {
    $is_over = $measured[$name] -gt $budgets.$name
    if ($is_over) { $over += $name }
    '{0,-24}{1,10:n2}  of {2,6}  {3}' -f $name, $measured[$name], $budgets.$name, ($is_over ? 'OVER' : 'ok') | Out-Host
}
'{0,-24}{1,10:n2}  (no budget: a search in {2} apps)' -f 'search_ms', $times.search_ms, $times.apps | Out-Host
$measured | ConvertTo-Json | Set-Content "$root/build/bench.json"
if ($over) { throw "Over budget: $($over -join ', ')" }
