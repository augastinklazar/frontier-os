#Requires -Version 5.1
<#
.SYNOPSIS
    FrontierOS v2.0.0 Health & Hardware Budget Verifier (8 GB RAM / Iris Xe).

.DESCRIPTION
    Read-only inspection reporting:
      1. Live RAM (MB) & CPU % for FrontierShell (+ WebView2 children) and Lively Wallpaper
         (warns if combined RAM exceeds 220 MB on an 8 GB laptop).
      2. Intel Iris Xe GPU pinning (GpuPreference=1;) in UserGpuPreferences + adapter summary.
      3. Status of Windhawk, Nilesoft Shell, FrontierOS Cursors, Folder Icons, and Sound Scheme.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$RamCeilingMb = 220.0

function Sample-ProcessGroup {
    param(
        [Parameter(Mandatory = $true)][string]$Label,
        [Parameter(Mandatory = $true)][string[]]$ProcessNames,
        [int[]]$IncludePids = @()
    )

    $t0 = @{}
    $procs0 = @()
    $procs0 += @(Get-Process -Name $ProcessNames -ErrorAction SilentlyContinue)
    if ($IncludePids.Count -gt 0) {
        $procs0 += @(Get-Process -Id $IncludePids -ErrorAction SilentlyContinue)
    }
    $procs0 = @($procs0 | Sort-Object Id -Unique)
    foreach ($p in $procs0) {
        try {
            $t0[$p.Id] = $p.TotalProcessorTime.TotalMilliseconds
        }
        catch {
            $t0[$p.Id] = 0.0
        }
    }

    if ($procs0.Count -eq 0) {
        return [PSCustomObject]@{
            Component = $Label
            Running   = $false
            Instances = 0
            RamMb     = 0.0
            CpuPct    = 0.0
        }
    }

    Start-Sleep -Milliseconds 500
    $procs1 = @()
    $procs1 += @(Get-Process -Name $ProcessNames -ErrorAction SilentlyContinue)
    if ($IncludePids.Count -gt 0) {
        $procs1 += @(Get-Process -Id $IncludePids -ErrorAction SilentlyContinue)
    }
    $procs1 = @($procs1 | Sort-Object Id -Unique)
    $logicalCores = [Math]::Max(1, [Environment]::ProcessorCount)
    $ramBytes = 0.0
    $cpuDeltaMs = 0.0

    foreach ($p in $procs1) {
        try {
            $ramBytes += [double]$p.WorkingSet64
            $prevMs = if ($t0.ContainsKey($p.Id)) { [double]$t0[$p.Id] } else { 0.0 }
            $delta = [Math]::Max(0.0, ($p.TotalProcessorTime.TotalMilliseconds - $prevMs))
            $cpuDeltaMs += $delta
        }
        catch {
        }
    }

    $cpuPct = [Math]::Round(($cpuDeltaMs / (500.0 * $logicalCores)) * 100.0, 1)
    $ramMb = [Math]::Round($ramBytes / 1MB, 1)

    return [PSCustomObject]@{
        Component = $Label
        Running   = ($procs1.Count -gt 0)
        Instances = $procs1.Count
        RamMb     = $ramMb
        CpuPct    = $cpuPct
    }
}

$shellWebViewPids = @()
try {
    $shellPids = @(Get-Process -Name 'FrontierShell' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Id)
    if ($shellPids.Count -gt 0) {
        $allWv = @(Get-CimInstance -ClassName Win32_Process -Filter "Name='msedgewebview2.exe'" -ErrorAction SilentlyContinue)
        $shellWebViewPids = @($allWv | Where-Object { $shellPids -contains $_.ParentProcessId } | Select-Object -ExpandProperty ProcessId)
        if ($shellWebViewPids.Count -gt 0) {
            $shellWebViewPids += @($allWv | Where-Object { $shellWebViewPids -contains $_.ParentProcessId } | Select-Object -ExpandProperty ProcessId)
        }
    }
}
catch {
}

$shellSample = Sample-ProcessGroup -Label 'FrontierShell' -ProcessNames @('FrontierShell') -IncludePids $shellWebViewPids
$livelySample = Sample-ProcessGroup -Label 'Lively Wallpaper' -ProcessNames @('Lively', 'Lively.PlayerWebView2', 'Lively.PlayerCefSharp', 'Lively.UI.WinUI')
$combinedRamMb = [Math]::Round(($shellSample.RamMb + $livelySample.RamMb), 1)
$ramStatus = if ($combinedRamMb -gt $RamCeilingMb) { "WARN (> ${RamCeilingMb} MB)" } else { "PASS (<= ${RamCeilingMb} MB)" }

# Check GPU Adapters (Iris Xe / MX330)
$gpuSummary = 'Unknown'
try {
    $adapters = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    if ($adapters.Count -gt 0) {
        $gpuSummary = ($adapters -join ' + ')
    }
}
catch {
}

# Check GPU Preferences
$gpuKey = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
$shellPinned = $false
$livelyPinned = $false
if (Test-Path $gpuKey) {
    $props = Get-ItemProperty -Path $gpuKey -ErrorAction SilentlyContinue
    if ($null -ne $props) {
        foreach ($prop in $props.PSObject.Properties) {
            if ($prop.Name -like '*FrontierShell.exe' -and [string]$prop.Value -match 'GpuPreference=1;') {
                $shellPinned = $true
            }
            if ($prop.Name -like '*Lively*.exe' -and [string]$prop.Value -match 'GpuPreference=1;') {
                $livelyPinned = $true
            }
        }
    }
}

# Check Native Shell Integrations
$windhawkSvc = Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue
$windhawkProc = @(Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue)
$windhawkStatus = if (($null -ne $windhawkSvc -and $windhawkSvc.Status -eq 'Running') -or $windhawkProc.Count -gt 0) {
    'ACTIVE'
} elseif ($null -ne $windhawkSvc -or (Test-Path (Join-Path $env:ProgramFiles 'Windhawk\windhawk.exe'))) {
    'INSTALLED (Stopped)'
} else {
    'NOT INSTALLED'
}

$nilesoftDirs = @(
    (Join-Path $env:ProgramFiles 'Nilesoft Shell'),
    (Join-Path ${env:ProgramFiles(x86)} 'Nilesoft Shell'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Nilesoft Shell')
)
$nilesoftFound = $null
foreach ($d in $nilesoftDirs) {
    if (-not [string]::IsNullOrWhiteSpace($d) -and (Test-Path (Join-Path $d 'shell.exe'))) {
        $nilesoftFound = $d
        break
    }
}
$nilesoftStatus = if ($null -ne $nilesoftFound) {
    if (Test-Path (Join-Path $nilesoftFound 'theme.nss')) { 'ACTIVE (FrontierOS NSS)' } else { 'INSTALLED (Default NSS)' }
} else {
    'NOT INSTALLED'
}

$cursorScheme = ''
if (Test-Path 'HKCU:\Control Panel\Cursors') {
    $cursorScheme = [string]((Get-ItemProperty -Path 'HKCU:\Control Panel\Cursors' -Name '(Default)' -ErrorAction SilentlyContinue).'(Default)')
}
$cursorStatus = if ($cursorScheme -eq 'FrontierOS') { 'ACTIVE (FrontierOS)' } else { 'STOCK (' + $(if ($cursorScheme) { $cursorScheme } else { 'Windows Default' }) + ')' }

$soundScheme = ''
if (Test-Path 'HKCU:\AppEvents\Schemes') {
    $soundScheme = [string]((Get-ItemProperty -Path 'HKCU:\AppEvents\Schemes' -Name '(Default)' -ErrorAction SilentlyContinue).'(Default)')
}
$soundStatus = if ($soundScheme -eq 'FrontierOS') { 'ACTIVE (FrontierOS)' } else { 'STOCK (' + $(if ($soundScheme) { $soundScheme } else { '.Default' }) + ')' }

$folderIconVal = ''
if (Test-Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons') {
    $folderIconVal = [string]((Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons' -Name '3' -ErrorAction SilentlyContinue).'3')
}
$folderIconStatus = if ($folderIconVal -match 'frontier-folder\.ico') { 'ACTIVE (Engraved Leather & Brass)' } else { 'STOCK (Windows Default)' }

Write-Host ''
Write-Host '==========================================================================' -ForegroundColor DarkYellow
Write-Host ' FrontierOS v2.0.0 System Health & Budget Report' -ForegroundColor Yellow
Write-Host '==========================================================================' -ForegroundColor DarkYellow
Write-Host (' {0,-24} {1,-12} {2,-10} {3,-10} {4}' -f 'Process Group', 'State', 'RAM (MB)', 'CPU (%)', 'Notes') -ForegroundColor Gray
Write-Host ' -------------------------------------------------------------------------' -ForegroundColor DarkGray

foreach ($row in @($shellSample, $livelySample)) {
    $stateStr = if ($row.Running) { 'RUNNING' } else { 'STOPPED' }
    $color = if ($row.Running) { 'Green' } else { 'DarkGray' }
    $note = if ($row.Running) { ('Instances: ' + $row.Instances) } else { 'Not running' }
    Write-Host (' {0,-24} {1,-12} {2,-10} {3,-10} {4}' -f $row.Component, $stateStr, $row.RamMb, $row.CpuPct, $note) -ForegroundColor $color
}

$combColor = if ($combinedRamMb -gt $RamCeilingMb) { 'Yellow' } else { 'Green' }
Write-Host (' {0,-24} {1,-12} {2,-10} {3,-10} {4}' -f 'Combined Overlay Total', $ramStatus, $combinedRamMb, '-', '8 GB Laptop Target') -ForegroundColor $combColor

Write-Host '--------------------------------------------------------------------------' -ForegroundColor DarkYellow
Write-Host (' {0,-32} : {1}' -f 'GPU Adapters Detected', $gpuSummary) -ForegroundColor Cyan
Write-Host (' {0,-32} : {1}' -f 'Intel Iris Xe Pin (FrontierShell)', $(if ($shellPinned) { 'PINNED (GpuPreference=1;)' } else { 'NOT PINNED' })) -ForegroundColor $(if ($shellPinned) { 'Green' } else { 'Yellow' })
Write-Host (' {0,-32} : {1}' -f 'Intel Iris Xe Pin (Lively)', $(if ($livelyPinned) { 'PINNED (GpuPreference=1;)' } else { 'NOT PINNED' })) -ForegroundColor $(if ($livelyPinned) { 'Green' } else { 'Yellow' })
Write-Host (' {0,-32} : {1}' -f 'Windhawk', $windhawkStatus) -ForegroundColor White
Write-Host (' {0,-32} : {1}' -f 'Nilesoft Shell', $nilesoftStatus) -ForegroundColor White
Write-Host (' {0,-32} : {1}' -f 'Cursor Scheme', $cursorStatus) -ForegroundColor White
Write-Host (' {0,-32} : {1}' -f 'Folder Icons', $folderIconStatus) -ForegroundColor White
Write-Host (' {0,-32} : {1}' -f 'Sound Scheme', $soundStatus) -ForegroundColor White
Write-Host '--------------------------------------------------------------------------' -ForegroundColor DarkYellow
Write-Host ' Hotkeys: Alt+C Living Camp | Alt+Space Wheel | Ctrl+Shift+D Dead Eye | Ctrl+Shift+J Ledger' -ForegroundColor Gray
Write-Host '==========================================================================' -ForegroundColor DarkYellow
Write-Host ''
exit 0
