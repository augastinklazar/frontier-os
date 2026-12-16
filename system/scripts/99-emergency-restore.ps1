#Requires -Version 5.1
<#
.SYNOPSIS
    FrontierOS Emergency Restore & Kill Switch.

.DESCRIPTION
    Cleanly terminates FrontierShell.exe, Lively.exe (and Lively player children),
    and Windhawk processes, restarts explorer.exe, and prints exact commands to
    restore the baseline registry exports and Windows System Restore Point.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkRed
Write-Host ' FrontierOS Emergency Restore & Kill Switch' -ForegroundColor Red
Write-Host '====================================================================' -ForegroundColor DarkRed

# 1. Stop Windhawk service first if running (prevents auto-restart)
$windhawkSvc = Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue
if ($null -ne $windhawkSvc) {
    if ($windhawkSvc.Status -eq 'Running') {
        if ($isAdmin) {
            try {
                Stop-Service -Name 'Windhawk' -Force -ErrorAction Stop
                Write-Host ' [STOPPED]     Service: Windhawk' -ForegroundColor Green
            }
            catch {
                Write-Host (' [WARN]        Service: Windhawk failed to stop: ' + $_.Exception.Message) -ForegroundColor Yellow
            }
        }
        else {
            Write-Host ' [WARN]        Service: Windhawk is running (re-run as Admin to stop service)' -ForegroundColor Yellow
        }
    }
    else {
        Write-Host (' [NOT RUNNING] Service: Windhawk (' + $windhawkSvc.Status + ')') -ForegroundColor DarkGray
    }
}
else {
    Write-Host ' [NOT PRESENT] Service: Windhawk' -ForegroundColor DarkGray
}

# 2. Stop FrontierOS, Lively, and Windhawk processes
$TargetProcesses = @(
    @{ Name = 'FrontierShell';      Label = 'FrontierShell.exe' },
    @{ Name = 'Lively';             Label = 'Lively.exe' },
    @{ Name = 'Lively.PlayerWebView2'; Label = 'Lively.PlayerWebView2.exe' },
    @{ Name = 'Lively.PlayerCefSharp'; Label = 'Lively.PlayerCefSharp.exe' },
    @{ Name = 'Lively.UI.WinUI';    Label = 'Lively.UI.WinUI.exe' },
    @{ Name = 'windhawk';           Label = 'windhawk.exe' }
)

foreach ($target in $TargetProcesses) {
    $procs = @(Get-Process -Name $target.Name -ErrorAction SilentlyContinue)
    if ($procs.Count -eq 0) {
        Write-Host (' [NOT RUNNING] ' + $target.Label) -ForegroundColor DarkGray
        continue
    }

    try {
        foreach ($p in $procs) {
            $null = $p.CloseMainWindow()
        }
        Start-Sleep -Milliseconds 350

        $remaining = @(Get-Process -Name $target.Name -ErrorAction SilentlyContinue)
        if ($remaining.Count -gt 0) {
            $remaining | Stop-Process -Force -ErrorAction Stop
        }
        Write-Host (' [STOPPED]     ' + $target.Label + ' (' + $procs.Count + ' instance(s))') -ForegroundColor Green
    }
    catch {
        Write-Host (' [WARN]        Could not stop ' + $target.Label + ': ' + $_.Exception.Message) -ForegroundColor Yellow
    }
}

# 3. Restore default Windows cursor scheme if FrontierOS cursors are active
$cursorsKey = 'HKCU:\Control Panel\Cursors'
if (Test-Path $cursorsKey) {
    try {
        $currentScheme = (Get-ItemProperty -Path $cursorsKey -Name '(Default)' -ErrorAction SilentlyContinue).'(Default)'
        if ($currentScheme -eq 'FrontierOS') {
            Set-ItemProperty -Path $cursorsKey -Name '(Default)' -Value '' -Type String
            Set-ItemProperty -Path $cursorsKey -Name 'Scheme Source' -Value 0 -Type DWord
            foreach ($role in @('Arrow', 'Hand', 'Wait', 'AppStarting', 'IBeam')) {
                Set-ItemProperty -Path $cursorsKey -Name $role -Value '' -Type ExpandString
            }

            if (-not ([System.Management.Automation.PSTypeName]'FrontierRestoreCursorApi').Type) {
                Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class FrontierRestoreCursorApi {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, IntPtr pvParam, uint fWinIni);
}
"@
            }
            $null = [FrontierRestoreCursorApi]::SystemParametersInfo(0x0057, 0, [IntPtr]::Zero, 0x02)
            Write-Host ' [RESTORED]    Windows default cursor scheme (SPI_SETCURSORS)' -ForegroundColor Green
        }
        else {
            Write-Host ' [SKIPPED]     Cursor scheme is not FrontierOS' -ForegroundColor DarkGray
        }
    }
    catch {
        Write-Host (' [WARN]        Could not reset cursor scheme: ' + $_.Exception.Message) -ForegroundColor Yellow
    }
}

# 4. Restore Windows default sound scheme if FrontierOS sound scheme is active
$schemesRoot = 'HKCU:\AppEvents\Schemes'
if (Test-Path $schemesRoot) {
    try {
        $activeSoundScheme = (Get-ItemProperty -Path $schemesRoot -Name '(Default)' -ErrorAction SilentlyContinue).'(Default)'
        if ($activeSoundScheme -eq 'FrontierOS') {
            Set-ItemProperty -Path $schemesRoot -Name '(Default)' -Value '.Default' -Type String
            $defaultApps = Join-Path $schemesRoot 'Apps\.Default'
            foreach ($ev in @('Notification.Default', 'SystemNotification', 'DeviceConnect', 'DeviceDisconnect', 'LowBatteryAlarm', 'CriticalBatteryAlarm')) {
                $evDir = Join-Path $defaultApps $ev
                $curKey = Join-Path $evDir '.Current'
                $defKey = Join-Path $evDir '.Default'
                if (Test-Path $curKey) {
                    $defSound = ''
                    if (Test-Path $defKey) {
                        $val = (Get-ItemProperty -Path $defKey -Name '(Default)' -ErrorAction SilentlyContinue).'(Default)'
                        if ($null -ne $val) {
                            $defSound = [string]$val
                        }
                    }
                    Set-ItemProperty -Path $curKey -Name '(Default)' -Value $defSound -Type String
                }
            }
            Write-Host ' [RESTORED]    Windows default sound scheme (.Default)' -ForegroundColor Green
        }
        else {
            Write-Host ' [SKIPPED]     Sound scheme is not FrontierOS' -ForegroundColor DarkGray
        }
    }
    catch {
        Write-Host (' [WARN]        Could not reset sound scheme: ' + $_.Exception.Message) -ForegroundColor Yellow
    }
}

# 4b. Restore FrontierOS v2.0 Folder Icons (Shell Icons + desktop.ini)
$shellIconsKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$backupIconsKey = 'HKCU:\Software\FrontierOS\Backup\ShellIcons'
$iconsChanged = $false
if (Test-Path $shellIconsKey) {
    try {
        foreach ($slot in @('3', '4')) {
            $curVal = (Get-ItemProperty -Path $shellIconsKey -Name $slot -ErrorAction SilentlyContinue).$slot
            if ($null -ne $curVal -and ([string]$curVal -match 'frontier-folder\.ico')) {
                $bakVal = if (Test-Path $backupIconsKey) { (Get-ItemProperty -Path $backupIconsKey -Name $slot -ErrorAction SilentlyContinue).$slot } else { $null }
                if (-not [string]::IsNullOrWhiteSpace([string]$bakVal)) {
                    Set-ItemProperty -Path $shellIconsKey -Name $slot -Value ([string]$bakVal) -Type String
                }
                else {
                    Remove-ItemProperty -Path $shellIconsKey -Name $slot -ErrorAction SilentlyContinue
                }
                $iconsChanged = $true
            }
        }
    }
    catch {
        Write-Host (' [WARN]        Could not reset Shell Icons registry: ' + $_.Exception.Message) -ForegroundColor Yellow
    }
}

$RepoRootRestore = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
foreach ($folder in @((Join-Path $HOME 'Downloads'), (Join-Path $HOME 'Music'), $RepoRootRestore)) {
    if (-not (Test-Path $folder)) { continue }
    $iniPath = Join-Path $folder 'desktop.ini'
    $bakPath = Join-Path $folder 'desktop.ini.frontier-bak'
    try {
        if (Test-Path $bakPath) {
            attrib -s -h -r $iniPath 2>$null
            Move-Item -Path $bakPath -Destination $iniPath -Force
            attrib +s +h $iniPath 2>$null
            $iconsChanged = $true
        }
        elseif (Test-Path $iniPath) {
            $rawIni = Get-Content -Path $iniPath -Raw -ErrorAction SilentlyContinue
            if ($rawIni -and ($rawIni -match 'FrontierOS-v2-FolderIcon')) {
                attrib -s -h -r $iniPath 2>$null
                Remove-Item -Path $iniPath -Force
                $iconsChanged = $true
            }
        }
    }
    catch {
        Write-Host (' [WARN]        Could not restore folder icon in ' + $folder + ': ' + $_.Exception.Message) -ForegroundColor Yellow
    }
}

if ($iconsChanged) {
    if (-not ([System.Management.Automation.PSTypeName]'FrontierRestoreIconNotifyApi').Type) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class FrontierRestoreIconNotifyApi {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, uint uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
"@
    }
    [FrontierRestoreIconNotifyApi]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
    Write-Host ' [RESTORED]    Windows folder icons (Shell Icons & desktop.ini)' -ForegroundColor Green
}
else {
    Write-Host ' [SKIPPED]     No FrontierOS v2.0 folder icons active' -ForegroundColor DarkGray
}

# 5. Restart Windows Explorer cleanly
Write-Host '--------------------------------------------------------------------' -ForegroundColor DarkGray
try {
    $explorers = @(Get-Process -Name 'explorer' -ErrorAction SilentlyContinue)
    if ($explorers.Count -gt 0) {
        $explorers | Stop-Process -Force -ErrorAction Stop
        Start-Sleep -Milliseconds 800
    }

    Start-Process -FilePath 'explorer.exe' -ErrorAction Stop
    Start-Sleep -Milliseconds 600

    $restarted = @(Get-Process -Name 'explorer' -ErrorAction SilentlyContinue)
    if ($restarted.Count -gt 0) {
        Write-Host ' [PASS]        explorer.exe restarted cleanly' -ForegroundColor Green
    }
    else {
        Write-Host ' [WARN]        explorer.exe launched; shell process still initializing' -ForegroundColor Yellow
    }
}
catch {
    Write-Host (' [FAIL]        explorer.exe restart failed: ' + $_.Exception.Message) -ForegroundColor Red
}

# 6. Locate latest baseline backup directory and print recovery instructions
$ScriptsDir = $PSScriptRoot
$SystemDir = Split-Path -Parent $ScriptsDir
$BackupsRoot = Join-Path $SystemDir 'backups'
$LatestBackup = $null

if (Test-Path $BackupsRoot) {
    $backupDirs = @(Get-ChildItem -Path $BackupsRoot -Directory -Filter 'baseline-*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if ($backupDirs.Count -gt 0) {
        $LatestBackup = $backupDirs[0].FullName
    }
}

Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' Full Baseline Restoration Instructions' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' 1. Restore exported registry baseline (PowerShell):' -ForegroundColor White

if ($null -ne $LatestBackup) {
    Write-Host ('    Latest backup detected: ' + $LatestBackup) -ForegroundColor Cyan
    Write-Host ('    Get-ChildItem "' + $LatestBackup + '\*.reg" | ForEach-Object { reg import $_.FullName }') -ForegroundColor Gray
}
else {
    Write-Host '    (No baseline-* folder found in system\backups\ yet)' -ForegroundColor Yellow
    Write-Host '    Get-ChildItem "<repo>\system\backups\baseline-<timestamp>\*.reg" | ForEach-Object { reg import $_.FullName }' -ForegroundColor Gray
}

Write-Host ''
Write-Host ' 2. Restore Windows System Restore Point (if needed):' -ForegroundColor White
Write-Host '    Run: rstrui.exe' -ForegroundColor Gray
Write-Host '    Select restore point: "FrontierOS-PreInstall-Baseline"' -ForegroundColor Gray
Write-Host ''
Write-Host ' 3. If Phase 3 tools are installed, disable/uninstall them cleanly:' -ForegroundColor White
Write-Host '    - Nilesoft Shell : shell.exe -u' -ForegroundColor Gray
Write-Host '    - Windhawk       : Open Windhawk UI -> disable FrontierOS mods, or uninstall via Settings' -ForegroundColor Gray
Write-Host ''
Write-Host ' 4. Sign out and back in (or reboot) to flush cached themes & cursors.' -ForegroundColor White
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ''
