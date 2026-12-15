#Requires -Version 5.1
<#
.SYNOPSIS
    FrontierOS Phase 4 Sound Scheme Setup (Windows 11 26H2).

.DESCRIPTION
    Registers a reversible "FrontierOS" Windows Sound Scheme under
    HKCU:\AppEvents\Schemes and maps native Notification, DeviceConnect,
    DeviceDisconnect, LowBatteryAlarm, and CriticalBatteryAlarm events to
    48kHz acoustic WAV files in system/assets/foley/.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptsDir = $PSScriptRoot
$SystemDir = Split-Path -Parent $ScriptsDir
$FoleyDir = Join-Path $SystemDir 'assets\foley'

$SchemeKey = 'FrontierOS'
$SchemeDisplayName = 'FrontierOS (Acoustic Camp)'

$EventMappings = @(
    @{ Event = 'Notification.Default'; File = 'toast-telegram.wav';  Label = 'Notification Toast' },
    @{ Event = 'SystemNotification';   File = 'toast-telegram.wav';  Label = 'System Notification' },
    @{ Event = 'DeviceConnect';        File = 'usb-connect.wav';     Label = 'USB / Device Connect' },
    @{ Event = 'DeviceDisconnect';     File = 'usb-disconnect.wav';  Label = 'USB / Device Disconnect' },
    @{ Event = 'LowBatteryAlarm';      File = 'battery-low.wav';     Label = 'Low Battery Alarm' },
    @{ Event = 'CriticalBatteryAlarm'; File = 'battery-low.wav';     Label = 'Critical Battery Alarm' }
)

Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' FrontierOS Phase 4 - Windows Acoustic Foley Sound Scheme' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow

# 1. Verify required WAV files exist
$missing = New-Object System.Collections.Generic.List[string]
foreach ($m in $EventMappings) {
    $wavPath = Join-Path $FoleyDir $m.File
    if (-not (Test-Path $wavPath)) {
        $missing.Add($wavPath)
    }
}

if ($missing.Count -gt 0) {
    Write-Host ' [FAIL]  Missing WAV files in system\assets\foley\:' -ForegroundColor Red
    foreach ($p in $missing) {
        Write-Host ('         - ' + $p) -ForegroundColor Red
    }
    Write-Host '         Run: python system\assets\foley\build_foley_pack.py' -ForegroundColor Yellow
    exit 1
}

# 2. Register FrontierOS scheme name and mark active
$SchemesRoot = 'HKCU:\AppEvents\Schemes'
$NamesKey = Join-Path $SchemesRoot ('Names\' + $SchemeKey)
if (-not (Test-Path $NamesKey)) {
    New-Item -Path $NamesKey -Force | Out-Null
}
Set-ItemProperty -Path $NamesKey -Name '(Default)' -Value $SchemeDisplayName -Type String
Set-ItemProperty -Path $SchemesRoot -Name '(Default)' -Value $SchemeKey -Type String
Write-Host (' [PASS]  Registered active scheme: ' + $SchemeDisplayName) -ForegroundColor Green

# 3. Map each Windows AppEvent under both FrontierOS and .Current
$DefaultAppsRoot = Join-Path $SchemesRoot 'Apps\.Default'
foreach ($m in $EventMappings) {
    $wavFull = (Resolve-Path (Join-Path $FoleyDir $m.File)).Path
    $eventBase = Join-Path $DefaultAppsRoot $m.Event

    foreach ($sub in @($SchemeKey, '.Current')) {
        $targetKey = Join-Path $eventBase $sub
        if (-not (Test-Path $targetKey)) {
            New-Item -Path $targetKey -Force | Out-Null
        }
        Set-ItemProperty -Path $targetKey -Name '(Default)' -Value $wavFull -Type String
    }

    Write-Host (' [PASS]  ' + $m.Label.PadRight(24) + ' -> ' + $m.File) -ForegroundColor Green
}

Write-Host '--------------------------------------------------------------------' -ForegroundColor DarkYellow
Write-Host ' Rollback anytime (restores default Windows sound scheme):' -ForegroundColor Cyan
Write-Host '   powershell -ExecutionPolicy Bypass -File .\system\scripts\99-emergency-restore.ps1' -ForegroundColor Gray
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ''
exit 0
