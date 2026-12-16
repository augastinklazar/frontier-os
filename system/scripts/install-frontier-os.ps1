#Requires -Version 5.1
<#
.SYNOPSIS
    FrontierOS v2.0.0 Master Installer (Windows 11 26H2).

.DESCRIPTION
    Orchestrates all FrontierOS phases in order:
      00-backup-windows.ps1 -> 01-deploy-wallpaper.ps1 ->
      02-setup-frontiershell.ps1 -> 03-apply-native-shell.ps1 ->
      04-apply-foley-scheme.ps1
    Supports -DryRun (preview without mutating host) and -SkipBackup.
#>

[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$SkipBackup,
    [switch]$RegisterStartup
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptsDir = $PSScriptRoot
$Summary = New-Object System.Collections.Generic.List[object]

$Steps = @(
    @{ Id = '00'; File = '00-backup-windows.ps1';     Label = 'Windows Baseline Backup & Restore Point'; Optional = $true;  ExtraArgs = @{} },
    @{ Id = '01'; File = '01-deploy-wallpaper.ps1';   Label = 'Lively Wallpaper Deploy & Iris Xe Pin';   Optional = $false; ExtraArgs = @{} },
    @{ Id = '02'; File = '02-setup-frontiershell.ps1';Label = 'FrontierShell Setup & Iris Xe Pin';       Optional = $false; ExtraArgs = if ($RegisterStartup) { @{ RegisterStartup = $true } } else { @{} } },
    @{ Id = '03'; File = '03-apply-native-shell.ps1'; Label = 'Windhawk v2, Nilesoft, Cursors & Icons';Optional = $false; ExtraArgs = @{} },
    @{ Id = '04'; File = '04-apply-foley-scheme.ps1'; Label = 'Windows Acoustic Foley Sound Scheme';     Optional = $false; ExtraArgs = @{} }
)

Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
if ($DryRun) {
    Write-Host ' FrontierOS v2.0.0 Master Installer [DRY RUN]' -ForegroundColor Yellow
}
else {
    Write-Host ' FrontierOS v2.0.0 Master Installer' -ForegroundColor Yellow
}
Write-Host '====================================================================' -ForegroundColor DarkYellow

foreach ($step in $Steps) {
    $scriptPath = Join-Path $ScriptsDir $step.File

    if ($step.Id -eq '00' -and $SkipBackup) {
        $Summary.Add([PSCustomObject]@{ Step = $step.Id; Label = $step.Label; Status = 'SKIPPED (-SkipBackup)' })
        Write-Host (' [' + $step.Id + '] SKIPPED (-SkipBackup): ' + $step.Label) -ForegroundColor DarkGray
        continue
    }

    if (-not (Test-Path $scriptPath)) {
        $Summary.Add([PSCustomObject]@{ Step = $step.Id; Label = $step.Label; Status = 'MISSING SCRIPT' })
        Write-Host (' [' + $step.Id + '] MISSING: ' + $scriptPath) -ForegroundColor Red
        exit 1
    }

    if ($DryRun) {
        $argText = if ($step.ExtraArgs.Count -gt 0) { ' ' + (($step.ExtraArgs.Keys | ForEach-Object { '-' + $_ }) -join ' ') } else { '' }
        $Summary.Add([PSCustomObject]@{ Step = $step.Id; Label = $step.Label; Status = 'READY (DryRun)' })
        Write-Host (' [' + $step.Id + '] WOULD RUN: ' + $step.File + $argText + '  (' + $step.Label + ')') -ForegroundColor Cyan
        continue
    }

    Write-Host ''
    Write-Host (' >>> [' + $step.Id + '] ' + $step.Label) -ForegroundColor Cyan
    try {
        $invokeArgs = $step.ExtraArgs
        & $scriptPath @invokeArgs
        if ($LASTEXITCODE -ne 0) {
            throw ('Script exited with code ' + $LASTEXITCODE)
        }
        $Summary.Add([PSCustomObject]@{ Step = $step.Id; Label = $step.Label; Status = 'PASS' })
    }
    catch {
        $Summary.Add([PSCustomObject]@{ Step = $step.Id; Label = $step.Label; Status = ('FAIL: ' + $_.Exception.Message) })
        Write-Host (' [FAIL] Step ' + $step.Id + ' failed: ' + $_.Exception.Message) -ForegroundColor Red
        Write-Host '        Rollback anytime: .\system\scripts\99-emergency-restore.ps1' -ForegroundColor Yellow
        exit 1
    }
}

Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' FrontierOS v2.0.0 Installation Checklist' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow
foreach ($row in $Summary) {
    $color = if ($row.Status -like 'PASS*') { 'Green' } elseif ($row.Status -like 'READY*') { 'Cyan' } elseif ($row.Status -like 'SKIP*') { 'DarkGray' } else { 'Red' }
    Write-Host (' [{0}] {1} {2}' -f $row.Step, $row.Label.PadRight(42), $row.Status) -ForegroundColor $color
}
Write-Host '--------------------------------------------------------------------' -ForegroundColor DarkYellow
Write-Host ' Hotkeys: Alt+C Living Camp | Alt+Space Wheel | Ctrl+Shift+D Dead Eye' -ForegroundColor Cyan
Write-Host ' Next: Verify health with .\system\scripts\verify-health.ps1' -ForegroundColor White
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ''
exit 0
