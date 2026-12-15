#Requires -Version 5.1
<#
.SYNOPSIS
    FrontierOS Phase 2B Setup: pins FrontierShell.exe to Intel Iris Xe and
    optionally manages a Windows Startup shortcut.

.DESCRIPTION
    1. Locates FrontierShell.exe (release build, debug build, or custom -ExePath).
    2. Sets HKCU:\Software\Microsoft\DirectX\UserGpuPreferences -> GpuPreference=1;
       (Power Saving GPU / Intel Iris Xe) so NVIDIA MX330 remains idle.
    3. Optionally registers (-RegisterStartup) or removes (-RemoveStartup) a
       Startup folder shortcut at %APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup.
#>

[CmdletBinding()]
param(
    [switch]$RegisterStartup,
    [switch]$RemoveStartup,
    [string]$ExePath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptsDir = $PSScriptRoot
$SystemDir = Split-Path -Parent $ScriptsDir
$RepoRoot = Split-Path -Parent $SystemDir
$ShellTauriDir = Join-Path $RepoRoot 'apps\frontier-shell\src-tauri'
$ReleaseExe = Join-Path $ShellTauriDir 'target\release\FrontierShell.exe'
$DebugExe = Join-Path $ShellTauriDir 'target\debug\FrontierShell.exe'

$StartupDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup'
$ShortcutPath = Join-Path $StartupDir 'FrontierShell.lnk'

Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' FrontierOS Phase 2B - FrontierShell Windows Setup' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow

# 1. Handle startup shortcut removal early if requested
if ($RemoveStartup) {
    if (Test-Path $ShortcutPath) {
        Remove-Item -Path $ShortcutPath -Force
        Write-Host (' [PASS]  Removed startup shortcut: ' + $ShortcutPath) -ForegroundColor Green
    }
    else {
        Write-Host (' [SKIP]  Startup shortcut not present: ' + $ShortcutPath) -ForegroundColor DarkGray
    }
}

# 2. Resolve FrontierShell.exe path
$ResolvedExe = $null
if (-not [string]::IsNullOrWhiteSpace($ExePath)) {
    if (Test-Path $ExePath) {
        $ResolvedExe = (Resolve-Path $ExePath).Path
    }
    else {
        Write-Host (' [FAIL]  Specified -ExePath not found: ' + $ExePath) -ForegroundColor Red
        exit 1
    }
}
elseif (Test-Path $ReleaseExe) {
    $ResolvedExe = (Resolve-Path $ReleaseExe).Path
}
elseif (Test-Path $DebugExe) {
    $ResolvedExe = (Resolve-Path $DebugExe).Path
    Write-Host ' [INFO]  Using debug build (run "npm.cmd run tauri build" for release).' -ForegroundColor Cyan
}
else {
    Write-Host ' [WARN]  FrontierShell.exe has not been compiled yet.' -ForegroundColor Yellow
    Write-Host '         Build first from apps\frontier-shell:' -ForegroundColor Gray
    Write-Host '           npm.cmd run tauri build -- --no-bundle' -ForegroundColor Gray
    Write-Host ('         Pre-pinning expected release path: ' + $ReleaseExe) -ForegroundColor Cyan
    $ResolvedExe = $ReleaseExe
}

# 3. Pin FrontierShell.exe to Intel Iris Xe (GpuPreference=1;)
$GpuPrefsKey = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
if (-not (Test-Path $GpuPrefsKey)) {
    New-Item -Path $GpuPrefsKey -Force | Out-Null
}

Set-ItemProperty -Path $GpuPrefsKey -Name $ResolvedExe -Value 'GpuPreference=1;' -Type String
Write-Host (' [PASS]  Pinned to Intel Iris Xe (GpuPreference=1;): ' + $ResolvedExe) -ForegroundColor Green

# 4. Optionally create Startup shortcut
if ($RegisterStartup) {
    if (-not (Test-Path $ResolvedExe)) {
        Write-Host (' [FAIL]  Cannot create Startup shortcut; executable missing: ' + $ResolvedExe) -ForegroundColor Red
        exit 1
    }

    if (-not (Test-Path $StartupDir)) {
        New-Item -ItemType Directory -Path $StartupDir -Force | Out-Null
    }

    $wsh = New-Object -ComObject WScript.Shell
    $shortcut = $wsh.CreateShortcut($ShortcutPath)
    $shortcut.TargetPath = $ResolvedExe
    $shortcut.WorkingDirectory = Split-Path -Parent $ResolvedExe
    $shortcut.Description = 'FrontierShell - FrontierOS Transparent Overlay'
    $shortcut.Save()
    Write-Host (' [PASS]  Created Startup shortcut: ' + $ShortcutPath) -ForegroundColor Green
}

# 5. Print summary & hotkey reference
Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' FrontierShell Global Hotkeys & Config' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' - Alt+Space         : Toggle Weapon Wheel' -ForegroundColor White
Write-Host ' - Ctrl+Shift+D      : Toggle Dead Eye Mode' -ForegroundColor White
Write-Host ' - Ctrl+Shift+J      : Toggle Arthur''s Ledger' -ForegroundColor White
Write-Host ' - Ctrl+Alt+Shift+R  : Emergency Kill Switch (Exit FrontierShell)' -ForegroundColor White
Write-Host (' - Actions Config    : ' + (Join-Path $env:APPDATA 'FrontierOS\frontier-actions.json')) -ForegroundColor Cyan
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ''
exit 0
