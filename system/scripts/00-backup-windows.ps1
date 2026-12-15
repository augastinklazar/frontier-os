#Requires -Version 5.1
<#
.SYNOPSIS
    FrontierOS Phase 0 safety net: creates a Windows System Restore Point and
    exports baseline theme, cursor, sound, and Explorer registry keys.

.DESCRIPTION
    Run from an elevated (Administrator) Windows PowerShell 5.1+ prompt before
    installing any FrontierOS customization layer. Exports are saved locally to
    system/backups/baseline-<timestamp>/ (git-ignored).
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Checklist = New-Object System.Collections.Generic.List[object]

function Add-CheckResult {
    param(
        [Parameter(Mandatory = $true)][ValidateSet('PASS', 'WARN', 'SKIP', 'FAIL')] [string]$Status,
        [Parameter(Mandatory = $true)][string]$Item,
        [Parameter(Mandatory = $true)][string]$Detail
    )
    $Checklist.Add([PSCustomObject]@{
        Status = $Status
        Item   = $Item
        Detail = $Detail
    })
}

# 1. Verify Administrator elevation
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host ''
    Write-Host '[ERROR] Administrator privileges required.' -ForegroundColor Red
    Write-Host 'Right-click Windows Terminal / PowerShell -> "Run as administrator", then re-run:' -ForegroundColor Yellow
    Write-Host "  powershell -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -ForegroundColor Gray
    Write-Host ''
    exit 1
}

Add-CheckResult -Status 'PASS' -Item 'Elevation Check' -Detail 'Running as Administrator'

# 2. Resolve repository root & create timestamped backup folder
$ScriptsDir = $PSScriptRoot
$SystemDir = Split-Path -Parent $ScriptsDir
$RepoRoot = Split-Path -Parent $SystemDir
$Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$BackupDir = Join-Path $SystemDir ("backups\baseline-" + $Timestamp)

New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
Add-CheckResult -Status 'PASS' -Item 'Backup Directory' -Detail $BackupDir

# 3. Enable System Protection on C:\ if disabled, then create Restore Point
$RestorePointName = 'FrontierOS-PreInstall-Baseline'
$RestoreOutcome = 'Not Attempted'

try {
    # Check shadow storage / System Restore state via Enable-ComputerRestore (idempotent)
    $srKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $rpSessionDisabled = $false
    if (Test-Path $srKey) {
        $srProps = Get-ItemProperty -Path $srKey -ErrorAction SilentlyContinue
        if ($null -ne $srProps -and $srProps.PSObject.Properties.Name -contains 'RPSessionInterval') {
            if ([int]$srProps.RPSessionInterval -eq 0) {
                $rpSessionDisabled = $true
            }
        }
    }

    Enable-ComputerRestore -Drive 'C:\' -ErrorAction Stop
    if ($rpSessionDisabled) {
        Add-CheckResult -Status 'PASS' -Item 'System Protection (C:)' -Detail 'Enabled on C:\'
    }
    else {
        Add-CheckResult -Status 'PASS' -Item 'System Protection (C:)' -Detail 'Verified active on C:\'
    }
}
catch {
    Add-CheckResult -Status 'WARN' -Item 'System Protection (C:)' -Detail ("Could not verify/enable C:\ protection: " + $_.Exception.Message)
}

try {
    Checkpoint-Computer -Description $RestorePointName -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
    $RestoreOutcome = 'Created'
    Add-CheckResult -Status 'PASS' -Item 'System Restore Point' -Detail ("Created '" + $RestorePointName + "'")
}
catch {
    $msg = $_.Exception.Message
    if ($msg -match 'frequency|24 hours|already been created|1058|service') {
        $RestoreOutcome = 'Skipped/Throttled: ' + $msg
        Add-CheckResult -Status 'WARN' -Item 'System Restore Point' -Detail ("Not created (" + $msg + "). Check rstrui.exe or SystemRestoreCreationFrequency.")
    }
    else {
        $RestoreOutcome = 'Failed: ' + $msg
        Add-CheckResult -Status 'FAIL' -Item 'System Restore Point' -Detail $msg
    }
}

# 4. Export baseline Windows personalization, theme, cursor, sound, and Explorer keys
$RegistryTargets = @(
    @{ Key = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes';           File = 'themes.reg';                Label = 'Themes' },
    @{ Key = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; File = 'personalize.reg';         Label = 'Personalize (Dark/Accent)' },
    @{ Key = 'HKCU\Software\Microsoft\Windows\DWM';                             File = 'dwm.reg';                   Label = 'Desktop Window Manager' },
    @{ Key = 'HKCU\Control Panel\Cursors';                                      File = 'cursors.reg';               Label = 'Cursors' },
    @{ Key = 'HKCU\AppEvents\Schemes';                                          File = 'sound-schemes.reg';         Label = 'Sound Schemes' },
    @{ Key = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent';  File = 'explorer-accent.reg';       Label = 'Explorer Accent' },
    @{ Key = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced';File = 'explorer-advanced.reg';     Label = 'Explorer Advanced' },
    @{ Key = 'HKCU\Control Panel\Desktop';                                      File = 'control-panel-desktop.reg'; Label = 'Desktop Metrics' },
    @{ Key = 'HKCU\Control Panel\Colors';                                       File = 'control-panel-colors.reg';  Label = 'Legacy Window Colors' }
)

$ExportedManifestEntries = New-Object System.Collections.Generic.List[object]

foreach ($target in $RegistryTargets) {
    $psRegPath = 'Registry::' + $target.Key
    $outFile = Join-Path $BackupDir $target.File

    if (-not (Test-Path $psRegPath)) {
        Add-CheckResult -Status 'SKIP' -Item ('Registry: ' + $target.Label) -Detail ('Key absent: ' + $target.Key)
        continue
    }

    $regArgs = @('export', $target.Key, $outFile, '/y')
    $null = & reg.exe @regArgs 2>&1
    if ($LASTEXITCODE -eq 0 -and (Test-Path $outFile)) {
        $hash = (Get-FileHash -Path $outFile -Algorithm SHA256).Hash
        $ExportedManifestEntries.Add([PSCustomObject]@{
            label  = $target.Label
            key    = $target.Key
            file   = $target.File
            sha256 = $hash
        })
        Add-CheckResult -Status 'PASS' -Item ('Registry: ' + $target.Label) -Detail $target.File
    }
    else {
        Add-CheckResult -Status 'FAIL' -Item ('Registry: ' + $target.Label) -Detail ('reg.exe export exited with code ' + $LASTEXITCODE)
    }
}

# 5. Write backup manifest.json
$osInfo = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
$manifest = [PSCustomObject]@{
    schemaVersion    = 1
    createdAt        = (Get-Date).ToString('o')
    restorePointName = $RestorePointName
    restoreOutcome   = $RestoreOutcome
    windowsCaption   = if ($null -ne $osInfo) { $osInfo.Caption } else { 'Windows' }
    windowsBuild     = if ($null -ne $osInfo) { $osInfo.BuildNumber } else { '' }
    exports          = $ExportedManifestEntries.ToArray()
}

$ManifestPath = Join-Path $BackupDir 'manifest.json'
$manifest | ConvertTo-Json -Depth 4 | Set-Content -Path $ManifestPath -Encoding UTF8
Add-CheckResult -Status 'PASS' -Item 'Backup Manifest' -Detail 'manifest.json'

# 6. Print clean verification checklist
Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' FrontierOS Windows Safety Net - Baseline Backup Checklist' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow

$failCount = 0
$warnCount = 0

foreach ($entry in $Checklist) {
    $color = 'Green'
    if ($entry.Status -eq 'WARN') { $color = 'Yellow'; $warnCount++ }
    elseif ($entry.Status -eq 'SKIP') { $color = 'DarkGray' }
    elseif ($entry.Status -eq 'FAIL') { $color = 'Red'; $failCount++ }

    $tag = ('[{0}]' -f $entry.Status).PadRight(7)
    $itemCol = $entry.Item.PadRight(30)
    Write-Host (' {0} {1} {2}' -f $tag, $itemCol, $entry.Detail) -ForegroundColor $color
}

Write-Host '--------------------------------------------------------------------' -ForegroundColor DarkYellow
Write-Host (' Backup Path : {0}' -f $BackupDir) -ForegroundColor Cyan
Write-Host (' Summary     : {0} checks, {1} warnings, {2} failures' -f $Checklist.Count, $warnCount, $failCount) -ForegroundColor White
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ''

if ($failCount -gt 0) {
    exit 1
}
exit 0
