@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Optimized OBS - Embrix Services

set "OBS_BITRATE=6000"
set "OBS_FPS=60"

set "OBS_VER=31.0.0"
set "OBS_URL=https://github.com/obsproject/obs-studio/releases/download/31.0.0/OBS-Studio-31.0.0-Windows-Installer.exe"
set "OBS_SHA=786DBF97F558A9190A30D6C86D7215DFBDCB9D2AAABB8000E3610B2BE19F3F89"
set "OBS_SETUP=%TEMP%\OBS-Studio-%OBS_VER%-Installer.exe"
set "HOTKEY_FILE=%TEMP%\embrix-obs-hotkey.txt"
set "OBS_SELF=%~f0"
set "PS=powershell.exe -NoLogo -NoProfile"

fltmc >nul 2>&1
if not errorlevel 1 goto isadmin
if /I "%~1"=="ELEVATED" goto noadmin
%PS% -Command "$q=[string][char]34; $a='/d /c '+$q+$q+$env:OBS_SELF+$q+' ELEVATED '+$q+$env:APPDATA+$q+' '+$q+[Environment]::GetFolderPath('Desktop')+$q+' '+$q+[Environment]::GetFolderPath('Startup')+$q+$q; try{Start-Process -FilePath $env:ComSpec -ArgumentList $a -Verb RunAs -ErrorAction Stop}catch{exit 1}"
if errorlevel 1 goto noadmin
exit /b 0

:noadmin
echo.
echo   Admin rights are needed to install OBS. Run this file again and click Yes.
echo.
pause
exit /b 1

:isadmin
set "USER_APPDATA=%~2"
set "USER_DESKTOP=%~3"
set "USER_STARTUP=%~4"
mode con cols=84 lines=36 >nul 2>&1
for /f %%A in ('echo prompt $E^| cmd') do set "E=%%A"
set "BG=48;2;20;18;23m"
set "P=%E%[38;2;244;160;185;%BG%"
set "W=%E%[38;2;246;237;242;%BG%"
set "M=%E%[38;2;167;156;166;%BG%"
set "D=%E%[38;2;110;62;80;%BG%"
set "R=%E%[38;2;255;107;129;%BG%"

call :header "PREPARING"

:checkrunning
tasklist 2>nul | findstr /I /B "obs64.exe obs32.exe" >nul
if errorlevel 1 goto removeold
echo %P%   +  %W%OBS is running. %M%Close it from the system tray to continue...
:waitclose
ping -n 3 127.0.0.1 >nul
tasklist 2>nul | findstr /I /B "obs64.exe obs32.exe" >nul
if not errorlevel 1 goto waitclose

:removeold
echo %P%   +  %W%Checking for old OBS installations
set "OBS_STEP=remove"
call :runps
if errorlevel 1 goto failremove
ping -n 2 127.0.0.1 >nul

call :header "REPLAY LENGTH"
echo %W%   How long should the replay buffer clip?
echo.
echo %P%     [1]  %W%30 seconds
echo %P%     [2]  %W%60 seconds
echo %P%     [3]  %W%90 seconds
echo %P%     [4]  %W%120 seconds
echo.
echo %M%   Press 1, 2, 3 or 4%P%
choice /C 1234 /N >nul
set "PICK=%ERRORLEVEL%"
set "RB_SEC="
if "%PICK%"=="1" set "RB_SEC=30"
if "%PICK%"=="2" set "RB_SEC=60"
if "%PICK%"=="3" set "RB_SEC=90"
if "%PICK%"=="4" set "RB_SEC=120"
if not defined RB_SEC goto cancelled

call :header "SAVE REPLAY HOTKEY"
echo %W%   Press the key or combo you want to save replays with.
echo %M%   For example Ctrl+F10. Press a different one to change it.
echo.
set "OBS_HOTKEY="
set "OBS_HOTKEY_TEXT="
set "OBS_STEP=hotkey"
del /q "%HOTKEY_FILE%" >nul 2>&1
call :runps
if errorlevel 1 goto failhotkey
for /f "usebackq tokens=1,2 delims=|" %%A in ("%HOTKEY_FILE%") do set "OBS_HOTKEY_TEXT=%%A" & set "OBS_HOTKEY=%%B"
del /q "%HOTKEY_FILE%" >nul 2>&1
if not defined OBS_HOTKEY goto failhotkey

call :header "INSTALLING"
echo %M%   Replay length   %W%%RB_SEC% seconds
echo %M%   Save hotkey     %W%%OBS_HOTKEY_TEXT%
echo.
echo %P%   +  %W%Downloading OBS Studio %OBS_VER% %M%(about 149 MB)%P%
curl.exe -L --fail --retry 3 --progress-bar -o "%OBS_SETUP%" "%OBS_URL%"
if errorlevel 1 goto faildownload

echo %P%   +  %W%Verifying download
%PS% -Command "$s=[Security.Cryptography.SHA256]::Create(); $f=[IO.File]::OpenRead($env:OBS_SETUP); $h=[BitConverter]::ToString($s.ComputeHash($f)).Replace('-',''); $f.Close(); if($h -ne $env:OBS_SHA){exit 1}"
if errorlevel 1 goto failhash

echo %P%   +  %W%Installing OBS Studio
%PS% -Command "try{$p=Start-Process -FilePath $env:OBS_SETUP -ArgumentList '/S' -Wait -PassThru -ErrorAction Stop; exit $p.ExitCode}catch{exit 1}"
if errorlevel 1 goto failinstall
del /q "%OBS_SETUP%" >nul 2>&1
call :findobs
if not defined OBS_EXE goto failinstall

echo %P%   +  %W%Applying settings
echo.
set "OBS_STEP=config"
call :runps
if errorlevel 1 goto failconfig
ping -n 4 127.0.0.1 >nul

call :header "SETUP COMPLETE"
echo %W%   OBS is opening now.
echo.
echo %P%     1  %W%Add a Game Capture source.
echo %P%     2  %W%Press %P%%OBS_HOTKEY_TEXT% %W%to save the last %RB_SEC% seconds.
echo.
echo %M%   OBS now starts with Windows, hidden in the tray, with the
echo %M%   replay buffer running.
echo.
echo %M%   If the OBS setup wizard opens, press Cancel, or it will
echo %M%   overwrite these settings.
echo.
echo %D%   ------------------------------------------------------------------------------
echo %P%   embrix.cc   %M%Press any key to close%P%
set "OBS_STEP=launch"
call :runps
pause >nul
exit /b 0

:header
echo %P%%E%[2J%E%[3J%E%[H
echo %P%  %E%[48;2;20;18;23m      %E%[48;2;255;232;238m  %P%
echo %P%  %E%[48;2;20;18;23m      %E%[48;2;255;232;238m  %E%[48;2;20;18;23m          %E%[48;2;255;232;238m        %E%[48;2;20;18;23m  %E%[48;2;255;232;238m  %E%[48;2;20;18;23m      %E%[48;2;255;232;238m  %E%[48;2;20;18;23m  %E%[48;2;255;232;238m      %E%[48;2;20;18;23m    %E%[48;2;255;232;238m      %E%[48;2;20;18;23m    %E%[48;2;255;232;238m      %E%[48;2;20;18;23m  %E%[48;2;255;232;238m  %E%[48;2;20;18;23m      %E%[48;2;255;232;238m  %P%
echo %P%  %E%[48;2;20;18;23m    %E%[48;2;255;232;238m  %E%[48;2;244;160;185m    %E%[48;2;20;18;23m        %E%[48;2;250;196;212m  %E%[48;2;20;18;23m        %E%[48;2;250;196;212m    %E%[48;2;20;18;23m  %E%[48;2;250;196;212m    %E%[48;2;20;18;23m  %E%[48;2;250;196;212m  %E%[48;2;20;18;23m    %E%[48;2;250;196;212m  %E%[48;2;20;18;23m  %E%[48;2;250;196;212m  %E%[48;2;20;18;23m    %E%[48;2;250;196;212m  %E%[48;2;20;18;23m    %E%[48;2;250;196;212m  %E%[48;2;20;18;23m      %E%[48;2;250;196;212m  %E%[48;2;20;18;23m  %E%[48;2;250;196;212m  %P%
echo %P%  %E%[48;2;228;134;160m      %E%[48;2;244;160;185m        %E%[48;2;20;18;23m    %E%[48;2;244;160;185m      %E%[48;2;20;18;23m    %E%[48;2;244;160;185m  %E%[48;2;20;18;23m  %E%[48;2;244;160;185m  %E%[48;2;20;18;23m  %E%[48;2;244;160;185m  %E%[48;2;20;18;23m  %E%[48;2;244;160;185m      %E%[48;2;20;18;23m    %E%[48;2;244;160;185m      %E%[48;2;20;18;23m      %E%[48;2;244;160;185m  %E%[48;2;20;18;23m        %E%[48;2;244;160;185m  %P%
echo %P%  %E%[48;2;20;18;23m    %E%[48;2;165;71;95m  %E%[48;2;205;112;143m    %E%[48;2;20;18;23m        %E%[48;2;222;128;155m  %E%[48;2;20;18;23m        %E%[48;2;222;128;155m  %E%[48;2;20;18;23m      %E%[48;2;222;128;155m  %E%[48;2;20;18;23m  %E%[48;2;222;128;155m  %E%[48;2;20;18;23m    %E%[48;2;222;128;155m  %E%[48;2;20;18;23m  %E%[48;2;222;128;155m  %E%[48;2;20;18;23m  %E%[48;2;222;128;155m  %E%[48;2;20;18;23m      %E%[48;2;222;128;155m  %E%[48;2;20;18;23m      %E%[48;2;222;128;155m  %E%[48;2;20;18;23m  %E%[48;2;222;128;155m  %P%
echo %P%  %E%[48;2;20;18;23m      %E%[48;2;205;112;143m  %E%[48;2;20;18;23m          %E%[48;2;188;92;120m        %E%[48;2;20;18;23m  %E%[48;2;188;92;120m  %E%[48;2;20;18;23m      %E%[48;2;188;92;120m  %E%[48;2;20;18;23m  %E%[48;2;188;92;120m      %E%[48;2;20;18;23m    %E%[48;2;188;92;120m  %E%[48;2;20;18;23m    %E%[48;2;188;92;120m  %E%[48;2;20;18;23m  %E%[48;2;188;92;120m      %E%[48;2;20;18;23m  %E%[48;2;188;92;120m  %E%[48;2;20;18;23m      %E%[48;2;188;92;120m  %P%
echo %P%  %E%[48;2;20;18;23m      %E%[48;2;205;112;143m  %P%
echo.
echo %W%   Optimized OBS   %D%/   %M%Performance, Perfected.
echo %D%   ------------------------------------------------------------------------------
echo.
echo %P%   %~1
echo.
exit /b 0

:runps
%PS% -Command "$t=[IO.File]::ReadAllText($env:OBS_SELF); $m='#PS'+'CONFIG#'; & ([scriptblock]::Create($t.Substring($t.LastIndexOf($m)+$m.Length)))"
exit /b %ERRORLEVEL%

:findobs
set "OBS_EXE="
for %%K in ("HKLM\SOFTWARE\OBS Studio" "HKLM\SOFTWARE\WOW6432Node\OBS Studio") do for /f "tokens=2,*" %%A in ('reg query %%K /ve 2^>nul ^| find "REG_SZ"') do if exist "%%B\bin\64bit\obs64.exe" set "OBS_EXE=%%B\bin\64bit\obs64.exe"
if not defined OBS_EXE if exist "%ProgramFiles%\obs-studio\bin\64bit\obs64.exe" set "OBS_EXE=%ProgramFiles%\obs-studio\bin\64bit\obs64.exe"
exit /b 0

:failhotkey
echo.
echo %R%   Could not read a hotkey.
goto failed
:failremove
echo.
echo %R%   The old OBS installation could not be removed.
echo %M%   Uninstall it from Windows Settings, then run this file again.
goto failed
:faildownload
echo.
echo %R%   Download failed. %M%Check your internet connection and try again.
goto failed
:failhash
del /q "%OBS_SETUP%" >nul 2>&1
echo.
echo %R%   The download does not match the official file, so it was deleted.
goto failed
:failinstall
echo.
echo %R%   OBS was not installed. %M%The installer reported a problem.
goto failed
:failconfig
echo.
echo %R%   Settings could not be applied. %M%See the message above.
goto failed
:cancelled
echo.
echo %M%   Cancelled.
:failed
echo.
echo %M%   Press any key to close%P%
pause >nul
exit /b 1

#PSCONFIG#
$ErrorActionPreference = 'Stop'
$esc = [string][char]27
$bg = '48;2;20;18;23m'
$pink = "${esc}[38;2;244;160;185;$bg"
$white = "${esc}[38;2;246;237;242;$bg"
$muted = "${esc}[38;2;167;156;166;$bg"
$red = "${esc}[38;2;255;107;129;$bg"
function Write-Row([string]$Label, [string]$Value) { Write-Host "$muted   $($Label.PadRight(16))$white$Value" }

if ($env:OBS_STEP -eq 'launch') {
    $desktop = $env:USER_DESKTOP
    if (-not $desktop) { $desktop = [Environment]::GetFolderPath('Desktop') }
    try {
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $desktop + '\OBS Replay.lnk"')
        exit 0
    } catch {
        Write-Host "$red   Could not open OBS. Use the OBS Replay shortcut on your desktop."
        exit 1
    }
}

if ($env:OBS_STEP -eq 'remove') {
    function Get-ObsFolders {
        $dirs = @()
        foreach ($k in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node', 'HKCU:\SOFTWARE') {
            $u = Get-ItemProperty -LiteralPath "$k\Microsoft\Windows\CurrentVersion\Uninstall\OBS Studio" -ErrorAction SilentlyContinue
            if ($u -and $u.UninstallString) { $dirs += Split-Path $u.UninstallString.Trim('"') }
            $d = Get-ItemProperty -LiteralPath "$k\OBS Studio" -ErrorAction SilentlyContinue
            if ($d -and $d.'(default)') { $dirs += $d.'(default)' }
        }
        foreach ($b in $env:ProgramFiles, ${env:ProgramFiles(x86)}) { if ($b) { $dirs += Join-Path $b 'obs-studio' } }
        $dirs | ForEach-Object { $_.TrimEnd('\') } | Select-Object -Unique | Where-Object {
            (Test-Path -LiteralPath (Join-Path $_ 'bin/64bit/obs64.exe')) -or (Test-Path -LiteralPath (Join-Path $_ 'bin/32bit/obs32.exe'))
        }
    }
    function Test-SteamObs {
        foreach ($k in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node') {
            if (Test-Path -LiteralPath "$k\Microsoft\Windows\CurrentVersion\Uninstall\Steam App 1905180") { return $true }
        }
        return $false
    }
    try {
        $dirs = @(Get-ObsFolders)
        $steam = Test-SteamObs
        if ($dirs.Count -eq 0 -and -not $steam) {
            Write-Host "$muted      None found"
            exit 0
        }
        foreach ($d in $dirs) {
            $un = Join-Path $d 'uninstall.exe'
            if (-not (Test-Path -LiteralPath $un)) { throw "No uninstaller found in $d" }
            Write-Host "$muted      Removing $d"
            Start-Process -FilePath $un -ArgumentList '/S' -Wait
            $limit = (Get-Date).AddSeconds(120)
            while ((@(Get-ObsFolders) -contains $d) -or (Test-Path -LiteralPath $un)) {
                if ((Get-Date) -gt $limit) { throw "Timed out removing $d" }
                Start-Sleep -Seconds 1
            }
            Start-Sleep -Seconds 2
        }
        if ($steam) {
            Start-Process -FilePath 'explorer.exe' -ArgumentList 'steam://uninstall/1905180'
            Write-Host "$muted      Steam version found. Confirm the uninstall in Steam..."
            $limit = (Get-Date).AddMinutes(5)
            while (Test-SteamObs) {
                if ((Get-Date) -gt $limit) { throw 'Timed out waiting for Steam' }
                Start-Sleep -Seconds 2
            }
        }
        Write-Host "$muted      Removed. Scenes and settings were kept."
        exit 0
    } catch {
        Write-Host "$red      $($_.Exception.Message)"
        exit 1
    }
}

if ($env:OBS_STEP -eq 'hotkey') {
    $special = @{
        Insert = 'INSERT'; Delete = 'DELETE'; Home = 'HOME'; End = 'END'
        PageUp = 'PAGEUP'; PageDown = 'PAGEDOWN'; Pause = 'PAUSE'; Spacebar = 'SPACE'
        Multiply = 'NUMASTERISK'; Add = 'NUMPLUS'; Subtract = 'NUMMINUS'; Divide = 'NUMSLASH'; Decimal = 'NUMPERIOD'
    }
    $text = ''
    $key = ''
    [Console]::TreatControlCAsInput = $true
    try {
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        Write-Host "$muted   Hotkey   ${pink}waiting for a key..." -NoNewline
        while ($true) {
            $k = [Console]::ReadKey($true)
            $n = $k.Key.ToString()
            if ($n -eq 'Enter') { if ($key) { break } else { continue } }
            $new = ''
            if ($n -match '^([A-Z]|F([1-9]|1[0-9]|2[0-4]))$') { $new = $n }
            elseif ($n -match '^D([0-9])$') { $new = $Matches[1] }
            elseif ($n -match '^NumPad([0-9])$') { $new = 'NUM' + $Matches[1] }
            elseif ($special.ContainsKey($n)) { $new = $special[$n] }
            $mods = @()
            if ($k.Modifiers -band [ConsoleModifiers]::Control) { $mods += 'Ctrl' }
            if ($k.Modifiers -band [ConsoleModifiers]::Alt) { $mods += 'Alt' }
            if ($k.Modifiers -band [ConsoleModifiers]::Shift) { $mods += 'Shift' }
            $show = ''
            if (-not $new) { $show = "${red}That key is not supported, try another" }
            elseif ($new -match '^([A-Z0-9]|SPACE)$' -and $mods.Count -eq 0) { $show = "${red}Hold Ctrl, Alt or Shift with that key" }
            if ($show) { $key = ''; $text = '' }
            else {
                $key = $new
                $text = (@($mods) + $new) -join '+'
                $show = "$white$text   ${muted}Press ENTER to confirm"
            }
            Write-Host "`r$muted   Hotkey   $show${esc}[K" -NoNewline
        }
    } catch { exit 1 } finally { [Console]::TreatControlCAsInput = $false }
    Write-Host ''
    [IO.File]::WriteAllText($env:HOTKEY_FILE, $text + '|OBS_KEY_' + $key)
    exit 0
}

function Set-Ini([string]$Path, [string]$Section, [Collections.IDictionary]$Values) {
    $lines = New-Object Collections.Generic.List[string]
    if (Test-Path -LiteralPath $Path) { foreach ($l in [IO.File]::ReadAllLines($Path)) { $lines.Add($l) } }
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq "[$Section]") { $start = $i; break } }
    if ($start -lt 0) {
        if ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -ne '') { $lines.Add('') }
        $lines.Add("[$Section]")
        $start = $lines.Count - 1
    }
    foreach ($key in $Values.Keys) {
        $entry = $key + '=' + $Values[$key]
        $done = $false
        $i = $start + 1
        while ($i -lt $lines.Count -and -not $lines[$i].TrimStart().StartsWith('[')) {
            if ($lines[$i].Split('=')[0].Trim() -eq $key) { $lines[$i] = $entry; $done = $true; break }
            $i++
        }
        if (-not $done) { $lines.Insert($start + 1, $entry) }
    }
    [IO.File]::WriteAllLines($Path, $lines, (New-Object Text.UTF8Encoding($false)))
}

try {
    $appData = $env:USER_APPDATA
    if (-not $appData) { $appData = $env:APPDATA }
    $root   = Join-Path $appData 'obs-studio'
    $global = Join-Path $root 'global.ini'
    $user   = Join-Path $root 'user.ini'
    [void][IO.Directory]::CreateDirectory($root)

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    foreach ($f in $global, $user) {
        if (Test-Path -LiteralPath $f) { Copy-Item -LiteralPath $f -Destination "$f.$stamp.bak" }
    }

    if ((Test-Path -LiteralPath $global) -and -not (Test-Path -LiteralPath $user)) {
        Copy-Item -LiteralPath $global -Destination $user
    }

    $app = [ordered]@{ BrowserHWAccel = 'false'; Pre31Migrated = 'true' }
    $hasVersion = (Test-Path -LiteralPath $global) -and (Select-String -LiteralPath $global -Pattern '^LastVersion=' -Quiet)
    if (-not $hasVersion) { $app['LastVersion'] = '520093696' }
    Set-Ini $global 'General' $app

    Set-Ini $user 'BasicWindow' ([ordered]@{ SysTrayEnabled = 'true'; SysTrayMinimizeToTray = 'true' })
    $name = 'Low Latency Gaming'
    $dir  = 'Low_Latency_Gaming'
    Set-Ini $user 'Basic' ([ordered]@{ Profile = $name; ProfileDir = $dir })

    $gpus  = @(Get-CimInstance Win32_VideoController)
    $names = ($gpus | ForEach-Object { $_.Name }) -join '; '
    if     ($names -match 'NVIDIA')     { $enc = 'nvenc' }
    elseif ($names -match 'AMD|Radeon') { $enc = 'amd' }
    elseif ($names -match 'Intel')      { $enc = 'qsv' }
    else                                { $enc = 'x264' }

    $w = 1920; $h = 1080
    $active = $gpus | Where-Object { $_.CurrentHorizontalResolution -gt 0 } |
        Sort-Object CurrentHorizontalResolution -Descending | Select-Object -First 1
    if ($active) { $w = [int]$active.CurrentHorizontalResolution; $h = [int]$active.CurrentVerticalResolution }
    $ow = $w; $oh = $h
    if ($h -gt 1080) { $oh = 1080; $ow = [int]([math]::Round($w * 1080 / $h / 4) * 4) }

    $sec   = [int]$env:RB_SEC
    $rbMax = @{ 30 = 512; 60 = 1024; 90 = 1536; 120 = 2048 }[$sec]

    $profileDir = Join-Path $root "basic/profiles/$dir"
    [void][IO.Directory]::CreateDirectory($profileDir)
    $ini = Join-Path $profileDir 'basic.ini'
    if (Test-Path -LiteralPath $ini) { Copy-Item -LiteralPath $ini -Destination "$ini.$stamp.bak" }

    Set-Ini $ini 'General' ([ordered]@{ Name = $name })
    Set-Ini $ini 'Output' ([ordered]@{
        Mode = 'Simple'; DelayEnable = 'false'
        NewSocketLoopEnable = 'true'; LowLatencyEnable = 'true'
    })
    Set-Ini $ini 'SimpleOutput' ([ordered]@{
        StreamEncoder = $enc; RecEncoder = $enc
        VBitrate = $env:OBS_BITRATE; ABitrate = 160
        NVENCPreset2 = 'p3'; AMDPreset = 'speed'; QSVPreset = 'speed'; Preset = 'veryfast'
        RecQuality = 'Small'; RecFormat2 = 'fragmented_mp4'
        RecRB = 'true'; RecRBTime = $sec; RecRBSize = $rbMax
    })
    Set-Ini $ini 'Video' ([ordered]@{
        BaseCX = $w; BaseCY = $h; OutputCX = $ow; OutputCY = $oh
        FPSType = 0; FPSCommon = $env:OBS_FPS; ScaleType = 'bilinear'; ColorFormat = 'NV12'
    })
    $modJson = ''
    if ($env:OBS_HOTKEY_TEXT -match 'Shift\+') { $modJson += '"shift":true,' }
    if ($env:OBS_HOTKEY_TEXT -match 'Ctrl\+') { $modJson += '"control":true,' }
    if ($env:OBS_HOTKEY_TEXT -match 'Alt\+') { $modJson += '"alt":true,' }
    Set-Ini $ini 'Hotkeys' ([ordered]@{
        ReplayBuffer = '{"ReplayBuffer.Save":[{' + $modJson + '"key":"' + $env:OBS_HOTKEY + '"}]}'
    })

    $shell = New-Object -ComObject WScript.Shell
    $links = [ordered]@{
        Desktop = '--startreplaybuffer --disable-shutdown-check'
        Startup = '--startreplaybuffer --minimize-to-tray --disable-shutdown-check'
    }
    $folders = @{ Desktop = $env:USER_DESKTOP; Startup = $env:USER_STARTUP }
    foreach ($place in $links.Keys) {
        $folder = $folders[$place]
        if (-not $folder) { $folder = [Environment]::GetFolderPath($place) }
        $lnk = $shell.CreateShortcut((Join-Path $folder 'OBS Replay.lnk'))
        $lnk.TargetPath = $env:OBS_EXE
        $lnk.WorkingDirectory = Split-Path $env:OBS_EXE
        $lnk.Arguments = $links[$place]
        $lnk.Save()
    }

    Write-Row 'GPU' $names
    Write-Row 'Encoder' $enc
    Write-Row 'Video' "${w}x${h} canvas, ${ow}x${oh} output, $($env:OBS_FPS) FPS"
    Write-Row 'Replay' "$sec seconds, saved with $($env:OBS_HOTKEY_TEXT)"
    Write-Row 'Startup' 'Starts with Windows, replay buffer on'
    exit 0
} catch {
    Write-Host "$red      $($_.Exception.Message)"
    exit 1
}
