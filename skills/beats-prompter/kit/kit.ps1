<#
.SYNOPSIS
  Launcher for the beats prompter: a voice-following prompter and one-key recording kit for any PowerPoint talk.

.DESCRIPTION
  Import    Creates talk.json from a deck: slide titles, speaker notes as the script (or on-slide bullets as beats).
  Build     Turns talk.json into the prompter data and prints the time plan.
  Setup     One-time, guided: picks your screens, installs and configures OBS, signs the demo browser in (if you use one).
  Check     Preflight report.
  Prep      Starts everything for a rehearsal or a take: quiet mode, OBS, demo browser, slideshow, prompter.
  Test      Records 6 seconds with the real camera and mic and plays it back.
  Finish    Stops any recording, restores notifications, opens your recordings folder.
  Prompter  Opens only the prompter.
  Sync      (Re)starts the helper that keeps the prompter on the same slide as the slideshow.
  Quiet / Restore  Turn notification banners off / back on.

.EXAMPLE
  pwsh -File .\kit.ps1 -Action Setup
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Import', 'Build', 'Setup', 'Check', 'Prep', 'Prompter', 'Sync', 'Test', 'Finish', 'Blur', 'Quiet', 'Restore')]
    [string]$Action,

    # Blur: turn the camera background blur On or Off.
    [ValidateSet('On', 'Off')]
    [string]$State,

    # Import: deck to read (default: deckPath in config.json). -Force overwrites an existing talk.json.
    [string]$Deck,
    [switch]$Force,

    # Setup: skip the questions by passing the screen numbers (see Check for the numbering).
    [int]$StageScreen = 0,
    [int]$PrompterScreen = 0,
    [switch]$NonInteractive,
    [switch]$NoOpen
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$configPath = Join-Path $root 'config.json'
if (-not (Test-Path $configPath)) { throw "config.json not found: $configPath" }
$cfg = Get-Content $configPath -Raw | ConvertFrom-Json
$stateDir = Join-Path $root '.state'
$dndFile = Join-Path $stateDir 'dnd.json'
$toastKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'
$toastName = 'NOC_GLOBAL_SETTING_TOASTS_ENABLED'

. (Join-Path $root 'scripts\win.ps1')
. (Join-Path $root 'scripts\obs.ps1')
. (Join-Path $root 'scripts\talk.ps1')

$talkPath = Join-Path $root $(if ($cfg.PSObject.Properties['talkPath'] -and $cfg.talkPath) { $cfg.talkPath } else { 'talk.json' })
$talkJs = Join-Path $root 'prompter\talk.js'

function Expand([string]$p) { [Environment]::ExpandEnvironmentVariables($p) }

function Show-Result([string]$level, [string]$label, [string]$detail = '') {
    if ($level -eq 'ok') { $tag = 'PASS'; $color = 'Green' }
    elseif ($level -eq 'warn') { $tag = 'WARN'; $color = 'Yellow' }
    else { $tag = 'FAIL'; $color = 'Red' }
    Write-Host ("[{0}] " -f $tag) -ForegroundColor $color -NoNewline
    Write-Host $label -NoNewline
    if ($detail) { Write-Host "  $detail" -ForegroundColor DarkGray } else { Write-Host '' }
}

function Save-Config { $cfg | ConvertTo-Json -Depth 8 | Set-Content $configPath -Encoding UTF8 }

function Find-Edge {
    @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") |
        Where-Object { Test-Path $_ } | Select-Object -First 1
}

function Find-Obs {
    if ($cfg.obsPath -and (Test-Path (Expand $cfg.obsPath))) { return (Expand $cfg.obsPath) }
    @("$env:ProgramFiles\obs-studio\bin\64bit\obs64.exe", "$env:ProgramFiles\obs-studio\bin\arm64\obs64.exe", "${env:ProgramFiles(x86)}\obs-studio\bin\64bit\obs64.exe") |
        Where-Object { Test-Path $_ } | Select-Object -First 1
}

function Find-EdgeWindow([string]$ProfileDir, [int]$TimeoutSec = 15) {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $procs = Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like "*$ProfileDir*" -and $_.CommandLine -notlike '*--type=*' }
        foreach ($p in $procs) {
            $h = (Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue).MainWindowHandle
            if ($h -and $h -ne [IntPtr]::Zero) { return $h }
        }
        Start-Sleep -Milliseconds 400
    }
    return [IntPtr]::Zero
}

function Test-SplitScreen { [int]$cfg.stage.screen -eq [int]$cfg.prompter.screen }

function Get-StageRegion {
    # The part of the screen that gets recorded. On a shared screen it is one half (16:9), at the top.
    $s = Get-KitScreen $cfg.stage.screen
    if (-not (Test-SplitScreen)) { return [pscustomobject]@{ X = $s.X; Y = $s.Y; Width = $s.Width; Height = $s.Height; Screen = $s } }
    $w = [int]($s.Width / 2)
    $h = [int]($w * 9 / 16)
    $x = if ($cfg.stage.slidesSide -eq 'left') { $s.X } else { $s.X + $s.Width - $w }
    [pscustomobject]@{ X = $x; Y = $s.Y; Width = $w; Height = $h; Screen = $s }
}

function Get-PrompterRegion {
    $s = Get-KitScreen $cfg.prompter.screen
    $h = [int]($s.Height * $cfg.prompter.heightPercent / 100)
    if (Test-SplitScreen) {
        # The other half of the shared screen, next to the slides and close to the camera.
        $half = [int]($s.Width / 2)
        $x = if ($cfg.stage.slidesSide -eq 'left') { $s.X + $s.Width - $half + 20 } else { $s.X + 20 }
        return [pscustomobject]@{ X = $x; Y = $s.Y + 20; Width = $half - 40; Height = $h; Screen = $s }
    }
    $w = [int]($s.Width * $cfg.prompter.widthPercent / 100)
    [pscustomobject]@{ X = $s.X + [int](($s.Width - $w) / 2); Y = $s.Y + 20; Width = $w; Height = $h; Screen = $s }
}

function Move-WindowVerified([IntPtr]$Handle, [int]$X, [int]$Y, [int]$Width, [int]$Height) {
    if ($Handle -eq [IntPtr]::Zero) { return $false }
    # Edge and PowerPoint can move their window again right after it opens, so check and retry.
    for ($i = 0; $i -lt 8; $i++) {
        Set-KitWindow $Handle $X $Y $Width $Height
        Start-Sleep -Milliseconds 800
        $r = Get-KitWindowRect $Handle
        if ($r.Width -gt 0 -and $r.Height -gt 0 -and [Math]::Abs($r.X - $X) -le 24 -and [Math]::Abs($r.Y - $Y) -le 24) { return $true }
    }
    return $false
}

function Find-SlideshowWindow([int]$TimeoutSec = 10) {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    do {
        foreach ($p in Get-Process -Name POWERPNT -ErrorAction SilentlyContinue) {
            foreach ($w in [KitWin]::Windows([uint32]$p.Id)) {
                $h, $t = $w -split '\|', 2
                if ($t -like 'PowerPoint Slide Show*') { return [IntPtr][int64]$h }
            }
        }
        Start-Sleep -Milliseconds 400
    } while ((Get-Date) -lt $deadline)
    return [IntPtr]::Zero
}

function Invoke-Check {
    $fail = 0
    Write-Host "`nRecording kit preflight" -ForegroundColor Cyan

    $deck = Expand $cfg.deckPath
    if (Test-Path $deck) { Show-Result ok 'Deck found' $deck } else { Show-Result fail 'Deck not found (fix deckPath in config.json)' $deck; $fail++ }
    if (Test-Path $talkPath) {
        try {
            $deckCount = 0
            if (Test-Path $deck) { try { $deckCount = Get-DeckSlideCount $deck } catch { Write-Verbose $_.Exception.Message } }
            $r = Build-Talk -TalkPath $talkPath -OutPath $talkJs -DeckSlides $deckCount -Quiet
            Show-Result ok 'talk.json is valid' ("{0} slides, plan {1}" -f $r.Slides, (Format-Clock ($r.Seconds + $r.DemoSeconds)))
        } catch { Show-Result fail 'talk.json has a problem' $_.Exception.Message; $fail++ }
    } else { Show-Result fail 'talk.json not found' 'Run -Action Import to create it from your deck, or copy examples\quarterly-review\talk.json'; $fail++ }
    if (Find-Edge) { Show-Result ok 'Microsoft Edge found' } else { Show-Result fail 'Microsoft Edge not found'; $fail++ }
    if (Find-Obs) { Show-Result ok 'OBS Studio found' } else { Show-Result warn 'OBS Studio not found' 'Setup installs it' }
    if (Get-ObsConn) { Show-Result ok 'Setup has been run' } else { Show-Result warn 'Setup has not been run yet' 'Run the task "Kit: 0 Setup (start here)"' }

    $cam = Get-PnpDevice -Class Camera -Status OK -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -like "*$($cfg.devices.cameraContains)*" } | Select-Object -First 1
    if ($cam) { Show-Result ok 'Camera found' $cam.FriendlyName } else { Show-Result warn "No camera matching '$($cfg.devices.cameraContains)'" 'Plug it in or change devices.cameraContains' }
    $mic = Get-PnpDevice -Class AudioEndpoint -Status OK -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -like "*$($cfg.devices.micContains)*" } | Select-Object -First 1
    if ($mic) { Show-Result ok 'Microphone found' $mic.FriendlyName } else { Show-Result warn "No microphone matching '$($cfg.devices.micContains)'" 'Plug it in or change devices.micContains' }

    foreach ($s in Get-KitScreens) {
        $note = @()
        if ($s.Primary) { $note += 'primary' }
        if ($s.Index -eq [int]$cfg.stage.screen) { $note += '<- recorded (slides + demo)' }
        if ($s.Index -eq [int]$cfg.prompter.screen) { $note += '<- prompter (webcam)' }
        Show-Result ok ("Screen {0}" -f $s.Index) ("{0}x{1} at {2},{3} {4}" -f $s.Width, $s.Height, $s.X, $s.Y, ($note -join ' '))
    }
    if (Test-SplitScreen) { Show-Result ok 'Slides and prompter share one screen' "split: slides on the $($cfg.stage.slidesSide), prompter on the other half, so both are next to your camera. OBS records only the slides half" }
    if (@($cfg.demo.urls).Count -gt 0) { Show-Result ok 'Demo URLs configured' ($cfg.demo.urls -join ', ') } else { Show-Result ok 'No demo browser configured' 'Fine if your talk has no live demo' }
    foreach ($name in 'ms-teams', 'OUTLOOK', 'olk') {
        if (Get-Process -Name $name -ErrorAction SilentlyContinue) { Show-Result warn "$name is running" 'Quit it before you record' }
    }
    Write-Host ''
    return $fail
}

function Enable-Quiet {
    New-Item -ItemType Directory -Force $stateDir | Out-Null
    if (-not (Test-Path $dndFile)) {
        $prev = $null
        try { $prev = (Get-ItemProperty $toastKey -Name $toastName -ErrorAction Stop).$toastName } catch { Write-Verbose 'No previous toast value' }
        [pscustomobject]@{ hadValue = ($null -ne $prev); value = $prev } | ConvertTo-Json | Set-Content -Path $dndFile -Encoding UTF8
    }
    if (-not (Test-Path $toastKey)) { New-Item -Path $toastKey -Force | Out-Null }
    Set-ItemProperty -Path $toastKey -Name $toastName -Value 0 -Type DWord
    Show-Result ok 'Notification banners off' 'If one still appears, turn on Do Not Disturb with Win+N'
}

function Disable-Quiet {
    if (-not (Test-Path $dndFile)) { Show-Result warn 'Nothing to restore' 'Quiet mode was not enabled by this kit'; return }
    $state = Get-Content $dndFile -Raw | ConvertFrom-Json
    if ($state.hadValue) { Set-ItemProperty -Path $toastKey -Name $toastName -Value ([int]$state.value) -Type DWord }
    else { Remove-ItemProperty -Path $toastKey -Name $toastName -ErrorAction SilentlyContinue }
    Remove-Item $dndFile -Force
    Show-Result ok 'Notification banners restored'
}

function Start-DemoBrowser {
    if (@($cfg.demo.urls).Count -eq 0) { return }
    $edge = Find-Edge
    $profile = Expand $cfg.demo.profileDir
    New-Item -ItemType Directory -Force $profile | Out-Null
    $stage = Get-StageRegion
    $edgeArgs = @("--user-data-dir=`"$profile`"", "--force-device-scale-factor=$($cfg.demo.scale)", '--no-first-run', '--no-default-browser-check', '--new-window') + @($cfg.demo.urls)
    $h = Find-EdgeWindow $profile 1
    if ($h -eq [IntPtr]::Zero) {
        Start-Process -FilePath $edge -ArgumentList $edgeArgs
        $h = Find-EdgeWindow $profile
    }
    if ($h -ne [IntPtr]::Zero) {
        if (Move-WindowVerified $h $stage.X $stage.Y $stage.Width $stage.Height) { Show-Result ok 'Demo browser ready' "separate profile, placed in the recorded area of screen $($stage.Screen.Index)" }
        else { Show-Result warn 'Demo browser opened' "It did not stay in the recorded area of screen $($stage.Screen.Index); drag it there" }
    } else { Show-Result warn 'Demo browser opened' 'Could not place it automatically; drag it to the recorded screen' }
}

function Start-Slideshow {
    $deck = Expand $cfg.deckPath
    if (-not (Test-Path $deck)) { Show-Result fail 'Deck not found' $deck; return }
    $stage = Get-StageRegion
    $h = Find-SlideshowWindow 1
    if ($h -eq [IntPtr]::Zero) {
        try {
            $app = New-Object -ComObject PowerPoint.Application
            $pres = $app.Presentations.Open($deck, -1, 0, 0)
            $pres.SlideShowSettings.ShowPresenterView = 0
            [void]$pres.SlideShowSettings.Run()
        } catch {
            Show-Result warn 'Could not start the slideshow automatically' "$($_.Exception.Message). Open the deck and press F5"
            return
        }
        $h = Find-SlideshowWindow
    }
    if ($h -eq [IntPtr]::Zero) { Show-Result warn 'Slideshow started' 'Could not find its window; check which screen it is on'; return }
    if (Move-WindowVerified $h $stage.X $stage.Y $stage.Width $stage.Height) { Show-Result ok 'Slideshow running' "in the recorded area of screen $($stage.Screen.Index). Esc ends it" }
    else { Show-Result warn 'Slideshow running' "It did not stay in the recorded area of screen $($stage.Screen.Index); drag it there" }
}

function Start-Prompter {
    $edge = Find-Edge
    $page = Join-Path $root 'prompter\index.html'
    $profile = Expand $cfg.prompter.profileDir
    New-Item -ItemType Directory -Force $profile | Out-Null
    $r = Get-PrompterRegion
    $x = $r.X; $y = $r.Y; $w = $r.Width; $h = $r.Height
    $scr = $r.Screen
    # Always reopen: an existing window keeps running its old copy of the page. Ask nicely, then end the profile's processes.
    $old = @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like "*$profile*" })
    if ($old.Count) {
        foreach ($o in $old | Where-Object { $_.CommandLine -notlike '*--type=*' }) { [void](Close-KitWindowByTitle $o.ProcessId '*') }
        $until = (Get-Date).AddSeconds(4)
        while ((Get-Date) -lt $until -and (Get-Process -Id $old.ProcessId -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 300 }
        foreach ($o in $old) { Stop-Process -Id $o.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 800
    }
    $hwnd = Find-EdgeWindow $profile 1
    if ($hwnd -eq [IntPtr]::Zero) {
        Start-Process -FilePath $edge -ArgumentList @("--user-data-dir=`"$profile`"", "--app=$(([System.Uri]$page).AbsoluteUri)", '--no-first-run', '--no-default-browser-check', '--use-fake-ui-for-media-stream', '--test-type')
        $hwnd = Find-EdgeWindow $profile
    }
    if ($hwnd -ne [IntPtr]::Zero) {
        if (Move-WindowVerified $hwnd $x $y $w $h) { Set-KitWindowTop $hwnd; Show-Result ok 'Prompter ready' "screen $($scr.Index), next to the slides and close to your camera" }
        else { Show-Result warn 'Prompter opened' "It did not stay on screen $($scr.Index); drag it under your camera" }
    }
    else { Show-Result warn 'Prompter opened' 'Could not place it automatically; drag it under your camera' }
}

function Stop-SlideSync {
    $pidFile = Join-Path $stateDir 'sync.pid'
    if (-not (Test-Path $pidFile)) { return }
    $id = [int](Get-Content $pidFile -Raw)
    $p = Get-Process -Id $id -ErrorAction SilentlyContinue
    if ($p -and $p.ProcessName -like 'pwsh*') { Stop-Process -Id $id -Force }
    Remove-Item $pidFile -Force
}

function Start-SlideSync {
    Stop-SlideSync
    New-Item -ItemType Directory -Force $stateDir | Out-Null
    Remove-Item (Join-Path $stateDir 'sync.status.json') -Force -ErrorAction SilentlyContinue
    $pwsh = (Get-Process -Id $PID).Path
    $script = Join-Path $root 'scripts\sync.ps1'
    $p = Start-Process -FilePath $pwsh -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$script`"") -WindowStyle Hidden -PassThru
    Set-Content (Join-Path $stateDir 'sync.pid') $p.Id
    Start-Sleep -Seconds 2
    if ($p.HasExited) { Show-Result warn 'Slide sync did not start' 'See .state\sync.log. The prompter still works; change its slide with the arrow keys' }
    else { Show-Result ok 'Prompter follows the slideshow' 'Ctrl+Alt+T / S / P / D also work from the slideshow window' }
}

function Start-ObsReady {
    Start-ObsApp -WithProfile
    if (-not (Wait-ObsConnection)) { Show-Result fail 'OBS did not answer' 'Open OBS, or run Setup again'; return $false }
    $scenes = @((Invoke-Obs GetSceneList).scenes | ForEach-Object { $_.sceneName })
    if ($scenes -contains 'Stage') {
        Show-Result ok 'OBS ready' "scene 'Stage', prompter can start and stop recording"
        if ($cfg.camera.backgroundBlur) {
            if (Set-ObsCameraBlur $true) { Show-Result ok 'Camera background blur on' 'AI effect; turn off with the task "Kit: Camera blur off"' }
            else { Show-Result warn 'Background blur is on in config.json but the plugin is not loaded' 'Run Setup, then restart OBS' }
        } else { [void](Set-ObsCameraBlur $false) }
        if (Initialize-ObsCameraPrivacy) { Show-Result ok 'Camera is off' 'it switches on when the take starts, and off when it stops' }
    } else { Show-Result warn 'OBS has no Stage scene' 'Run Setup again'; return $false }
    return $true
}

function Get-ObsRecordingState {
    $s = Invoke-Obs GetRecordStatus
    return $s
}

function Invoke-Blur {
    if (-not $State) { throw 'Use -State On or -State Off.' }
    if (-not (Get-ObsConn)) { throw 'Run Setup first.' }
    $cfg.camera.backgroundBlur = ($State -eq 'On')
    Save-Config
    if (-not (Start-ObsReady)) { exit 1 }
    if (Set-ObsCameraBlur $cfg.camera.backgroundBlur) { Show-Result ok "Camera background blur $($State.ToLower())" }
    else { Show-Result warn 'Blur filter unavailable' 'The OBS Background Removal plugin is not loaded. Run Setup, then restart OBS' }
    Disconnect-Obs
}

function Invoke-Setup {
    Write-Host "`nRecording kit setup" -ForegroundColor Cyan
    $f = Invoke-Check
    if ($f -gt 0) { Write-Host 'Fix the FAIL items above, then run Setup again.' -ForegroundColor Red; exit 1 }

    # 1. OBS
    if (-not (Find-Obs)) {
        Write-Host 'Installing OBS Studio with winget...' -ForegroundColor Cyan
        winget install --id OBSProject.OBSStudio -e --accept-package-agreements --accept-source-agreements
        if (-not (Find-Obs)) { throw 'OBS is still not found after the install. Install it manually, then run Setup again.' }
    }
    Show-Result ok 'OBS Studio installed'

    # 2. Screens
    $screens = @(Get-KitScreens)
    if ($StageScreen -gt 0 -and $PrompterScreen -gt 0) {
        $cfg.stage.screen = $StageScreen; $cfg.prompter.screen = $PrompterScreen
    } elseif ($screens.Count -ge 2 -and -not $NonInteractive) {
        Write-Host "`nA number is flashing on each screen for 5 seconds..." -ForegroundColor Cyan
        Show-KitScreenNumbers 5
        $defStage = ($screens | Where-Object Primary | Select-Object -First 1).Index
        $defPrompt = ($screens | Where-Object { $_.Index -ne $defStage } | Select-Object -First 1).Index
        $a = Read-Host "Which screen do you present from (slides and demo, recorded)? [$defStage]"
        $b = Read-Host "Which screen is your webcam on? The prompter goes there; if it is the same screen as your slides, the screen is split in two halves [$defPrompt]"
        $cfg.stage.screen = if ($a) { [int]$a } else { $defStage }
        $cfg.prompter.screen = if ($b) { [int]$b } else { $defPrompt }
    } elseif ($screens.Count -eq 1) {
        $cfg.stage.screen = 1; $cfg.prompter.screen = 1
        Show-Result warn 'Only one screen' 'The prompter will be on the recorded screen. Use a second screen if you can'
    }
    foreach ($n in $cfg.stage.screen, $cfg.prompter.screen) { if ($n -lt 1 -or $n -gt $screens.Count) { throw "Screen $n does not exist. You have $($screens.Count)." } }
    Save-Config
    Show-Result ok 'Screens saved' "recorded: screen $($cfg.stage.screen), prompter: screen $($cfg.prompter.screen)"

    # 3. OBS
    if ($cfg.camera.backgroundBlur) {
        if (Install-ObsBlurPlugin) {
            Show-Result ok 'Background blur plugin installed' 'OBS Background Removal 2.1.0 (signed, hash-checked)'
            if (Get-Process -Name obs64 -ErrorAction SilentlyContinue) { throw 'The blur plugin was just installed. Close OBS completely (tray icon > Exit), then run Setup again.' }
        } else { Show-Result ok 'Background blur plugin present' }
    }
    if (Get-Process -Name obs64 -ErrorAction SilentlyContinue) {
        if (-not ((Get-ObsConn) -and (Wait-ObsConnection 30))) {
            throw 'OBS is already open without the kit settings. Close OBS completely (including the tray icon), then run Setup again.'
        }
    } else {
        Initialize-ObsFiles
        Start-ObsApp
        if (-not (Wait-ObsConnection 60)) { throw 'OBS did not answer on its WebSocket port. Start OBS once manually, then run Setup again.' }
    }
    Initialize-ObsSetup -StageScreen (Get-KitScreen $cfg.stage.screen)
    Disconnect-Obs

    # 4. Demo browser sign-in (only when demo.urls is set)
    if (-not $NonInteractive -and @($cfg.demo.urls).Count -gt 0) {
        Start-DemoBrowser
        Read-Host "`nSign in to anything your demo needs in the browser window that just opened, then press Enter here" | Out-Null
    }

    Write-Host "`nSetup complete." -ForegroundColor Green
    Write-Host '  Next: run "Kit: 1 Test recording" to check your camera and mic, then "Kit: 2 Prep session".'
}

function Invoke-Test {
    $conn = Get-ObsConn
    if (-not $conn) { throw 'Run Setup first.' }
    if (-not (Start-ObsReady)) { exit 1 }
    Write-Host 'Recording 6 seconds. Say a few words and look at the camera...' -ForegroundColor Cyan
    [void](Set-ObsCameraActive $true)
    Start-Sleep -Seconds 2
    [void](Invoke-Obs StartRecord)
    Start-Sleep -Seconds 6
    $res = Invoke-Obs StopRecord
    [void](Set-ObsCameraActive $false)
    Start-Sleep -Seconds 2
    $path = $res.outputPath
    if ($path -and (Test-Path $path) -and (Get-Item $path).Length -gt 0) {
        Show-Result ok 'Test recording saved' ("{0} ({1:N0} KB)" -f $path, ((Get-Item $path).Length / 1KB))
        if (-not $NoOpen) { Start-Process $path }
    } else { Show-Result fail 'No recording file was produced' "$path" }
    Disconnect-Obs
}

function Invoke-Finish {
    Stop-SlideSync
    $conn = Get-ObsConn
    if ($conn -and (Get-Process -Name obs64 -ErrorAction SilentlyContinue) -and (Connect-Obs $conn.url $conn.password)) {
        $st = Get-ObsRecordingState
        if ($st.outputActive) { $r = Invoke-Obs StopRecord; Show-Result ok 'Recording stopped' $r.outputPath } else { Show-Result ok 'No recording running' }
        if (Set-ObsCameraActive $false) { Show-Result ok 'Camera off' }
        Disconnect-Obs
    }
    Disable-Quiet
    if (Get-Process -Name POWERPNT -ErrorAction SilentlyContinue) {
        try {
            $app = New-Object -ComObject PowerPoint.Application
            foreach ($sw in @($app.SlideShowWindows)) { $sw.View.Exit() }
            $deckName = Split-Path (Expand $cfg.deckPath) -Leaf
            foreach ($p in @($app.Presentations)) { if ($p.Name -eq $deckName) { $p.Close() } }
            Show-Result ok 'Slideshow closed'
        } catch { Show-Result warn 'Could not close the slideshow' $_.Exception.Message }
    }
    $dir = Expand $cfg.obs.recordDir
    $latest = if (Test-Path $dir) { Get-ChildItem $dir -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1 }
    if ($latest) {
        Show-Result ok 'Latest recording' ("{0} ({1:N0} MB)" -f $latest.FullName, ($latest.Length / 1MB))
        if (-not $NoOpen) { Start-Process explorer.exe -ArgumentList "/select,`"$($latest.FullName)`"" }
    }
}

function Invoke-Build {
    $count = 0
    $deckFile = Expand $cfg.deckPath
    if (Test-Path $deckFile) { try { $count = Get-DeckSlideCount $deckFile } catch { Write-Verbose $_.Exception.Message } }
    [void](Build-Talk -TalkPath $talkPath -OutPath $talkJs -DeckSlides $count)
}

switch ($Action) {
    'Import' {
        $src = if ($Deck) { $Deck } else { Expand $cfg.deckPath }
        $r = Import-Deck -DeckPath $src -TalkPath $talkPath -Force:$Force
        Show-Result ok 'talk.json created' ("{0} slides: {1} with a script from notes, {2} with beats from on-slide text" -f $r.Slides, $r.FromNotes, $r.FromBullets)
        Write-Host "  Edit $talkPath (add say, beats, cue, seconds), then run -Action Build." -ForegroundColor DarkGray
    }
    'Build' { Invoke-Build }
    'Setup' { Invoke-Setup }
    'Check' { $f = Invoke-Check; if ($f -gt 0) { exit 1 } }
    'Quiet' { Enable-Quiet }
    'Restore' { Disable-Quiet }
    'Prompter' { Invoke-Build; Start-Prompter }
    'Sync' { Start-SlideSync }
    'Test' { Invoke-Test }
    'Blur' { Invoke-Blur }
    'Finish' { Invoke-Finish }
    'Prep' {
        $f = Invoke-Check
        if ($f -gt 0) { Write-Host 'Fix the FAIL items above, then run Prep again.' -ForegroundColor Red; exit 1 }
        if (-not (Get-ObsConn)) { Show-Result fail 'Setup has not been run' 'Run the task "Kit: 0 Setup (start here)" first'; exit 1 }
        Invoke-Build
        Enable-Quiet
        $obsOk = Start-ObsReady
        Disconnect-Obs
        Start-DemoBrowser
        Start-Slideshow
        Start-Prompter
        # Leave the slideshow in front of the demo browser so a take starts on slide 1, not on the portal.
        $sh = Find-SlideshowWindow 2
        if ($sh -ne [IntPtr]::Zero) { Set-KitWindowTop $sh }
        Start-SlideSync
        Write-Host "`nReady." -ForegroundColor Cyan
        Write-Host '  1. Quit Teams and Outlook if they are open.'
        Write-Host '  2. Click the slideshow once, then run it with the arrow keys or your clicker. The prompter follows.'
        Write-Host '  3. Ctrl+Alt+T starts the take (timer AND OBS recording), from any window. Ctrl+Alt+S twice stops it.'
        Write-Host '     Ctrl+Alt+P is the silent countdown, Ctrl+Alt+D shows the demo storyboard (if the slide has one).'
        Write-Host '  4. The take log saves itself. Then run "Kit: 4 Finish".'
        if (-not $obsOk) { Write-Host '  (OBS is not ready, so T will only start the timer.)' -ForegroundColor Yellow }
    }
}

