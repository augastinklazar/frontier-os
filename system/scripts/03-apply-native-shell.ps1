#Requires -Version 5.1
<#
.SYNOPSIS
    FrontierOS Phase 3 Native Shell Deployment Script (Windows 11 26H2).

.DESCRIPTION
    1. Installs Windhawk and Nilesoft Shell via winget if not already present.
    2. Deploys FrontierOS shell.nss + theme.nss to Nilesoft Shell and reloads it.
    3. Registers the FrontierOS custom cursor scheme in HKCU:\Control Panel\Cursors
       and refreshes Windows cursors immediately via SystemParametersInfo.
    4. Prints the safe one-by-one import order for Windhawk JSON themes.
#>

[CmdletBinding()]
param(
    [switch]$SkipWinget,
    [switch]$SkipNilesoft,
    [switch]$SkipCursors,
    [switch]$SkipIcons
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptsDir = $PSScriptRoot
$SystemDir = Split-Path -Parent $ScriptsDir
$RepoRootDir = Split-Path -Parent (Split-Path -Parent $SystemDir)
$NilesoftSrcDir = Join-Path $SystemDir 'nilesoft'
$WindhawkSrcDir = Join-Path $SystemDir 'windhawk'
$CursorsSrcDir = Join-Path $SystemDir 'assets\cursors'
$IconsSrcDir = Join-Path $SystemDir 'assets\icons'

function Find-WindhawkExe {
    $candidates = @(
        (Join-Path $env:ProgramFiles 'Windhawk\windhawk.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Windhawk\windhawk.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Windhawk\windhawk.exe')
    )
    foreach ($p in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($p) -and (Test-Path $p)) {
            return $p
        }
    }
    $svc = Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue
    if ($null -ne $svc) {
        return 'Service:Windhawk'
    }
    return $null
}

function Find-NilesoftDir {
    $candidates = @(
        (Join-Path $env:ProgramFiles 'Nilesoft Shell'),
        (Join-Path ${env:ProgramFiles(x86)} 'Nilesoft Shell'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Nilesoft Shell')
    )
    foreach ($dir in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($dir) -and (Test-Path (Join-Path $dir 'shell.exe'))) {
            return $dir
        }
    }
    return $null
}

Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' FrontierOS Phase 3 - Native Windows 11 Shell Restyling' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow

# 1. Check / Install Windhawk & Nilesoft Shell
$windhawkPath = Find-WindhawkExe
if ($null -eq $windhawkPath) {
    if ($SkipWinget) {
        Write-Host ' [SKIP]  Windhawk not found (-SkipWinget passed).' -ForegroundColor DarkGray
    }
    else {
        Write-Host ' [INFO]  Installing Windhawk via winget...' -ForegroundColor Cyan
        & winget install --id RamenSoftware.Windhawk --exact --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -ne 0) {
            Write-Host (' [WARN]  winget Windhawk install exited with code ' + $LASTEXITCODE) -ForegroundColor Yellow
        }
        else {
            Write-Host ' [PASS]  Windhawk installed.' -ForegroundColor Green
        }
    }
}
else {
    Write-Host (' [PASS]  Windhawk detected: ' + $windhawkPath) -ForegroundColor Green
}

$nilesoftDir = Find-NilesoftDir
if ($null -eq $nilesoftDir) {
    if ($SkipWinget) {
        Write-Host ' [SKIP]  Nilesoft Shell not found (-SkipWinget passed).' -ForegroundColor DarkGray
    }
    else {
        Write-Host ' [INFO]  Installing Nilesoft Shell via winget...' -ForegroundColor Cyan
        & winget install --id Nilesoft.Shell --exact --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -ne 0) {
            Write-Host (' [WARN]  winget Nilesoft.Shell install exited with code ' + $LASTEXITCODE) -ForegroundColor Yellow
        }
        else {
            $nilesoftDir = Find-NilesoftDir
            Write-Host (' [PASS]  Nilesoft Shell installed: ' + $nilesoftDir) -ForegroundColor Green
        }
    }
}
else {
    Write-Host (' [PASS]  Nilesoft Shell detected: ' + $nilesoftDir) -ForegroundColor Green
}

# 2. Deploy Nilesoft Shell .nss configs
if (-not $SkipNilesoft) {
    if ($null -eq $nilesoftDir) {
        Write-Host ' [WARN]  Nilesoft Shell directory not found; skipped copying shell.nss/theme.nss.' -ForegroundColor Yellow
    }
    else {
        try {
            $destShellNss = Join-Path $nilesoftDir 'shell.nss'
            $backupNss = Join-Path $nilesoftDir 'shell.nss.frontier-bak'
            if ((Test-Path $destShellNss) -and -not (Test-Path $backupNss)) {
                Copy-Item -Path $destShellNss -Destination $backupNss -Force
            }

            Copy-Item -Path (Join-Path $NilesoftSrcDir 'theme.nss') -Destination (Join-Path $nilesoftDir 'theme.nss') -Force
            Copy-Item -Path (Join-Path $NilesoftSrcDir 'shell.nss') -Destination $destShellNss -Force

            $shellExe = Join-Path $nilesoftDir 'shell.exe'
            & $shellExe -r | Out-Null
            Write-Host (' [PASS]  Deployed Nilesoft configs and reloaded: ' + $nilesoftDir) -ForegroundColor Green
        }
        catch {
            Write-Host (' [WARN]  Could not copy/reload Nilesoft configs (try running as Administrator): ' + $_.Exception.Message) -ForegroundColor Yellow
        }
    }
}

# 3. Register FrontierOS Cursor Scheme in HKCU:\Control Panel\Cursors
if (-not $SkipCursors) {
    $requiredCursors = @{
        Arrow       = (Join-Path $CursorsSrcDir 'frontier-arrow.cur')
        Hand        = (Join-Path $CursorsSrcDir 'frontier-hand.cur')
        Wait        = (Join-Path $CursorsSrcDir 'frontier-busy.ani')
        AppStarting = (Join-Path $CursorsSrcDir 'frontier-working.ani')
        IBeam       = (Join-Path $CursorsSrcDir 'frontier-ibeam.cur')
    }

    $missing = @($requiredCursors.Values | Where-Object { -not (Test-Path $_) })
    if ($missing.Count -gt 0) {
        Write-Host ' [WARN]  Missing cursor files. Run "python system\assets\cursors\build_cursors.py" first.' -ForegroundColor Yellow
    }
    else {
        $cursorsKey = 'HKCU:\Control Panel\Cursors'
        $schemesKey = 'HKCU:\Control Panel\Cursors\Schemes'
        if (-not (Test-Path $cursorsKey)) {
            New-Item -Path $cursorsKey -Force | Out-Null
        }
        if (-not (Test-Path $schemesKey)) {
            New-Item -Path $schemesKey -Force | Out-Null
        }

        Set-ItemProperty -Path $cursorsKey -Name '(Default)' -Value 'FrontierOS' -Type String
        Set-ItemProperty -Path $cursorsKey -Name 'Scheme Source' -Value 1 -Type DWord
        foreach ($role in $requiredCursors.Keys) {
            Set-ItemProperty -Path $cursorsKey -Name $role -Value $requiredCursors[$role] -Type ExpandString
        }

        # Register named scheme entry (13 comma-separated Windows cursor slots)
        $schemeValue = @(
            $requiredCursors['Arrow'],
            '',
            $requiredCursors['AppStarting'],
            $requiredCursors['Wait'],
            '',
            $requiredCursors['IBeam'],
            '', '', '', '', '', '',
            $requiredCursors['Hand']
        ) -join ','
        Set-ItemProperty -Path $schemesKey -Name 'FrontierOS' -Value $schemeValue -Type ExpandString

        if (-not ([System.Management.Automation.PSTypeName]'FrontierCursorApi').Type) {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class FrontierCursorApi {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, IntPtr pvParam, uint fWinIni);
}
"@
        }
        $null = [FrontierCursorApi]::SystemParametersInfo(0x0057, 0, [IntPtr]::Zero, 0x02)
        Write-Host ' [PASS]  Applied FrontierOS custom cursor scheme (SPI_SETCURSORS refreshed).' -ForegroundColor Green
    }
}

# 4. Apply Engraved Frontier Folder Icons (Shell Icons + desktop.ini)
function Set-FrontierFolderDesktopIni {
    param(
        [Parameter(Mandatory = $true)][string]$FolderPath,
        [Parameter(Mandatory = $true)][string]$IconPath
    )

    if (-not (Test-Path $FolderPath)) {
        return $false
    }

    $iniPath = Join-Path $FolderPath 'desktop.ini'
    $bakPath = Join-Path $FolderPath 'desktop.ini.frontier-bak'
    if (Test-Path $iniPath) {
        $existing = Get-Content -Path $iniPath -Raw -ErrorAction SilentlyContinue
        if ($existing -and ($existing -notmatch 'FrontierOS-v2-FolderIcon') -and -not (Test-Path $bakPath)) {
            Copy-Item -Path $iniPath -Destination $bakPath -Force
        }
        attrib -s -h -r $iniPath 2>$null
    }

    $iniBody = @"
; FrontierOS-v2-FolderIcon
[.ShellClassInfo]
IconResource=$IconPath,0
[ViewState]
Mode=
Vid=
FolderType=Generic
"@
    Set-Content -Path $iniPath -Value $iniBody -Encoding ASCII -Force
    attrib +s +h $iniPath 2>$null
    attrib +r $FolderPath 2>$null
    return $true
}

if (-not $SkipIcons) {
    $requiredIcons = @{
        DefaultFolder = (Join-Path $IconsSrcDir 'frontier-folder.ico')
        CodeChest     = (Join-Path $IconsSrcDir 'frontier-code-chest.ico')
        Satchel       = (Join-Path $IconsSrcDir 'frontier-downloads-satchel.ico')
        Gramophone    = (Join-Path $IconsSrcDir 'frontier-media-gramophone.ico')
    }

    $missingIcons = @($requiredIcons.Values | Where-Object { -not (Test-Path $_) })
    if ($missingIcons.Count -gt 0) {
        Write-Host ' [WARN]  Missing folder icons. Run "python system\assets\icons\build_folder_icons.py" first.' -ForegroundColor Yellow
    }
    else {
        try {
            $shellIconsKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
            $backupIconsKey = 'HKCU:\Software\FrontierOS\Backup\ShellIcons'
            if (-not (Test-Path $shellIconsKey)) {
                New-Item -Path $shellIconsKey -Force | Out-Null
            }
            if (-not (Test-Path $backupIconsKey)) {
                New-Item -Path $backupIconsKey -Force | Out-Null
            }

            foreach ($slot in @('3', '4')) {
                $existingVal = (Get-ItemProperty -Path $shellIconsKey -Name $slot -ErrorAction SilentlyContinue).$slot
                if ($null -ne $existingVal -and ([string]$existingVal -notmatch 'frontier-folder\.ico')) {
                    Set-ItemProperty -Path $backupIconsKey -Name $slot -Value ([string]$existingVal) -Type String
                }
                Set-ItemProperty -Path $shellIconsKey -Name $slot -Value ($requiredIcons['DefaultFolder'] + ',0') -Type String
            }

            $appliedCount = 0
            if (Set-FrontierFolderDesktopIni -FolderPath (Join-Path $HOME 'Downloads') -IconPath $requiredIcons['Satchel']) { $appliedCount++ }
            if (Set-FrontierFolderDesktopIni -FolderPath (Join-Path $HOME 'Music') -IconPath $requiredIcons['Gramophone']) { $appliedCount++ }
            if (Set-FrontierFolderDesktopIni -FolderPath $RepoRootDir -IconPath $requiredIcons['CodeChest']) { $appliedCount++ }

            if (-not ([System.Management.Automation.PSTypeName]'FrontierShellNotifyApi').Type) {
                Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class FrontierShellNotifyApi {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, uint uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
"@
            }
            [FrontierShellNotifyApi]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
            Write-Host (" [PASS]  Applied FrontierOS v2.0 folder icons (Shell Icons + $appliedCount folder desktop.ini).") -ForegroundColor Green
        }
        catch {
            Write-Host (' [WARN]  Could not apply folder icons: ' + $_.Exception.Message) -ForegroundColor Yellow
        }
    }
}

# 5. Windhawk Windows 11 26H2 one-by-one import checklist
Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' Windhawk v2.0 Safe Import Checklist (Windows 11 26H2)' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' Enable ONE mod at a time and confirm Explorer stability after each:' -ForegroundColor White
Write-Host ('  1. Taskbar Clock Customization          <- ' + (Join-Path $WindhawkSrcDir 'taskbar-clock-frontier.json')) -ForegroundColor Gray
Write-Host ('  2. Windows 11 Notification Center Styler<- ' + (Join-Path $WindhawkSrcDir 'notifications-frontier.json')) -ForegroundColor Gray
Write-Host ('  3. Windows 11 Taskbar Styler (v2.0)     <- ' + (Join-Path $WindhawkSrcDir 'taskbar-frontier.json')) -ForegroundColor Gray
Write-Host ('  4. Windows 11 Start Menu Styler         <- ' + (Join-Path $WindhawkSrcDir 'start-menu-frontier.json')) -ForegroundColor Gray
Write-Host ('  5. Windows 11 File Explorer Styler (v2) <- ' + (Join-Path $WindhawkSrcDir 'explorer-frontier.json')) -ForegroundColor Gray
Write-Host '  6. Optional: Taskbar auto-hide when maximized (taskbar-auto-hide-when-maximized)' -ForegroundColor DarkGray
Write-Host ''
Write-Host ' Emergency rollback anytime:' -ForegroundColor Cyan
Write-Host '   powershell -ExecutionPolicy Bypass -File .\system\scripts\99-emergency-restore.ps1' -ForegroundColor Gray
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ''
exit 0
