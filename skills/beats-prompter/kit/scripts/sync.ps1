<#
.SYNOPSIS
  Keeps the prompter in step with the PowerPoint slideshow, and gives you global hotkeys.

.DESCRIPTION
  Started by "kit.ps1 -Action Prep" and stopped by "-Action Finish" (PID in .state\sync.pid).
  Every 200 ms it reads the slideshow position from PowerPoint and publishes it through OBS
  (BroadcastCustomEvent), which the prompter already listens to. It never starts PowerPoint
  and never touches the recording by itself.

  It also moves the slideshow when the prompter asks it to (auto-advance): every 150 ms it reads one OBS
  persistent-data slot, and a new "go to slide N" command is carried out only if the slideshow is still on
  the slide the prompter saw.

  Global hotkeys (work while the slideshow or any other window has focus):
    Ctrl+Alt+T  start take (timer + OBS recording)
    Ctrl+Alt+S  stop take (press twice, same as S S in the prompter)
    Ctrl+Alt+P  silent countdown for the current slide
    Ctrl+Alt+D  show or hide the demo storyboard
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$stateDir = Join-Path $root '.state'
$logFile = Join-Path $stateDir 'sync.log'
$statusFile = Join-Path $stateDir 'sync.status.json'
New-Item -ItemType Directory -Force $stateDir | Out-Null
Set-Content $logFile "sync started $(Get-Date -Format o) pid $PID" -Encoding UTF8

. (Join-Path $PSScriptRoot 'obs.ps1')

$cfg = Get-Content (Join-Path $root 'config.json') -Raw | ConvertFrom-Json
$deckName = Split-Path ([Environment]::ExpandEnvironmentVariables($cfg.deckPath)) -Leaf

Add-Type -Namespace KitSync -Name Keys -MemberDefinition '[DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vKey);'
$chords = [ordered]@{ T = 0x54; S = 0x53; P = 0x50; D = 0x44 }

function Write-SyncLog([string]$Text) { Add-Content $logFile "$(Get-Date -Format 'HH:mm:ss') $Text" -Encoding UTF8 }

function Test-Down([int]$Vk) { [KitSync.Keys]::GetAsyncKeyState($Vk) -lt 0 }

$script:nextConnect = 0
function Connect-Kit([long]$Now) {
    if ($Now -lt $script:nextConnect) { return $false }
    $c = Get-ObsConn
    if ($c -and (Get-Process -Name obs64 -ErrorAction SilentlyContinue) -and (Connect-Obs $c.url $c.password)) { $script:cmdSeen = $false; Write-SyncLog 'connected to OBS'; return $true }
    $script:nextConnect = $Now + 2000
    return $false
}

function Send-Kit([hashtable]$Data, [long]$Now) {
    if (-not $script:Obs -and -not (Connect-Kit $Now)) { return $false }
    try { [void](Invoke-Obs BroadcastCustomEvent @{ eventData = $Data }); return $true }
    catch { Write-SyncLog "send failed: $($_.Exception.Message)"; Disconnect-Obs; return $false }
}

$script:app = $null
function Get-ShowWindow {
    try {
        if (-not $script:app) { $script:app = New-Object -ComObject PowerPoint.Application }
        $count = $script:app.SlideShowWindows.Count
        for ($i = 1; $i -le $count; $i++) {
            $w = $script:app.SlideShowWindows.Item($i)
            if ($w.Presentation.Name -eq $deckName) { return $w }
        }
    } catch { $script:app = $null }
    return $null
}

function Get-Position {
    $w = Get-ShowWindow
    if (-not $w) { return $null }
    try { return @{ n = [int]$w.View.CurrentShowPosition; total = [int]$w.Presentation.Slides.Count } }
    catch { $script:app = $null; return $null }
}

# Auto-advance: the prompter stores {id, cmd, n, from} in OBS persistent data (slot kitcmd); this picks up each new id once.
# The id present when the connection is made is recorded and ignored, so an old command is never replayed.
$script:cmdId = $null
$script:cmdSeen = $false
function Read-KitCommand([long]$Now) {
    if (-not $script:Obs -and -not (Connect-Kit $Now)) { return $null }
    try {
        $r = Invoke-Obs GetPersistentData @{ realm = 'OBS_WEBSOCKET_DATA_REALM_GLOBAL'; slotName = 'kitcmd' } -AllowFail
    } catch { Write-SyncLog "command poll failed: $($_.Exception.Message)"; Disconnect-Obs; return $null }
    $v = if ($r) { $r.slotValue } else { $null }
    $id = if ($v) { [string]$v.id } else { $null }
    if ($null -eq $r) { return $null }
    if (-not $script:cmdSeen) { $script:cmdId = $id; $script:cmdSeen = $true; return $null }
    if (-not $id -or $id -eq $script:cmdId) { return $null }
    $script:cmdId = $id
    return $v
}

function Invoke-ShowCommand($Cmd) {
    $w = Get-ShowWindow
    if (-not $w) { Write-SyncLog "command $($Cmd.id) ignored: no slideshow of $deckName is running"; return }
    try {
        $total = [int]$w.Presentation.Slides.Count
        $here = [int]$w.View.CurrentShowPosition
        $to = [int]$Cmd.n
        if ($Cmd.cmd -ne 'goto' -or $to -lt 1 -or $to -gt $total) { Write-SyncLog "command $($Cmd.id) ignored: $($Cmd.cmd) $($Cmd.n) is not valid for $total slides"; return }
        # The slideshow must still be where the prompter saw it, so a slide you already changed by hand is never skipped.
        if ($Cmd.from -and [int]$Cmd.from -ne $here) { Write-SyncLog "command $($Cmd.id) ignored: slideshow is on slide $here, not $($Cmd.from)"; return }
        $w.View.GotoSlide($to)
        Write-SyncLog "auto-advance $here -> $to"
    } catch { Write-SyncLog "command failed: $($_.Exception.Message)"; $script:app = $null }
}

$clock = [Diagnostics.Stopwatch]::StartNew()
$lastPoll = -1000L; $lastSent = -10000L; $lastProc = -10000L; $lastCmdPoll = -1000L; $lastN = 0
$pptRunning = $false
$wasDown = @{}

try {
    while ($true) {
        $now = $clock.ElapsedMilliseconds

        foreach ($k in $chords.Keys) {
            $down = (Test-Down 0x11) -and (Test-Down 0x12) -and (Test-Down $chords[$k])
            if ($down -and -not $wasDown[$k]) { [void](Send-Kit @{ kit = 'cmd'; k = $k.ToLower() } $now); Write-SyncLog "hotkey $k" }
            $wasDown[$k] = $down
        }

        if ($pptRunning -and $now - $lastCmdPoll -ge 150) {
            $lastCmdPoll = $now
            $cmd = Read-KitCommand $now
            if ($cmd) { Invoke-ShowCommand $cmd; $lastPoll = -1000L }
        }

        if ($now - $lastPoll -ge 200) {
            $lastPoll = $now
            if ($now - $lastProc -ge 1000) {
                $lastProc = $now
                $pptRunning = [bool](Get-Process -Name POWERPNT -ErrorAction SilentlyContinue)
                if (-not $pptRunning) { $script:app = $null }
            }
            $pos = if ($pptRunning) { Get-Position } else { $null }
            if ($pos -and ($pos.n -ne $lastN -or $now - $lastSent -ge 2000)) {
                if (Send-Kit @{ kit = 'slide'; n = $pos.n; total = $pos.total } $now) {
                    if ($pos.n -ne $lastN) { Write-SyncLog "slide $($pos.n)" }
                    $lastN = $pos.n; $lastSent = $now
                    [ordered]@{ slide = $pos.n; total = $pos.total; at = (Get-Date -Format o); pid = $PID } | ConvertTo-Json -Compress | Set-Content $statusFile -Encoding UTF8
                }
            } elseif (-not $pos) { $lastN = 0 }
        }

        Start-Sleep -Milliseconds 40
    }
} finally {
    Disconnect-Obs
    Write-SyncLog 'sync stopped'
}
