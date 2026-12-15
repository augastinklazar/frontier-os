#Requires -Version 5.1
<#
.SYNOPSIS
    FrontierOS Phase 1 Wallpaper Deployer: ensures Lively Wallpaper is installed,
    pins its executables to Power Saving GPU (Intel Iris Xe), and packages dist/.

.DESCRIPTION
    1. Checks if Lively Wallpaper is installed; installs via winget if absent.
    2. Sets HKCU:\Software\Microsoft\DirectX\UserGpuPreferences -> GpuPreference=1;
       for Lively.exe, Lively.PlayerCefSharp.exe, and Lively.PlayerWebView2.exe so
       the NVIDIA MX330 remains idle.
    3. Compresses apps/frontier-wallpaper/dist/* into
       apps/frontier-wallpaper/frontier-wallpaper.zip and prints Lively setup steps.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptsDir = $PSScriptRoot
$SystemDir = Split-Path -Parent $ScriptsDir
$RepoRoot = Split-Path -Parent $SystemDir
$WallpaperDir = Join-Path $RepoRoot 'apps\frontier-wallpaper'
$DistDir = Join-Path $WallpaperDir 'dist'
$ZipPath = Join-Path $WallpaperDir 'frontier-wallpaper.zip'

function Find-LivelyRoots {
    $candidates = New-Object System.Collections.Generic.List[string]

    $standardDirs = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Lively Wallpaper'),
        (Join-Path ${env:ProgramFiles(x86)} 'Lively Wallpaper'),
        (Join-Path $env:ProgramFiles 'Lively Wallpaper')
    )

    foreach ($dir in $standardDirs) {
        if (-not [string]::IsNullOrWhiteSpace($dir) -and (Test-Path $dir)) {
            $candidates.Add($dir)
        }
    }

    $appxList = @(Get-AppxPackage -Name '*Lively*' -ErrorAction SilentlyContinue)
    foreach ($pkg in $appxList) {
        if (-not [string]::IsNullOrWhiteSpace($pkg.InstallLocation) -and (Test-Path $pkg.InstallLocation)) {
            $candidates.Add($pkg.InstallLocation)
        }
    }

    return @($candidates | Select-Object -Unique)
}

Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' FrontierOS Phase 1 - Lively Wallpaper Deployment' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow

# 1. Check / Install Lively Wallpaper
$livelyRoots = @(Find-LivelyRoots)
if ($livelyRoots.Count -eq 0) {
    Write-Host ' [INFO]  Lively Wallpaper not detected. Installing via winget...' -ForegroundColor Cyan
    $wingetCmd = Get-Command winget -ErrorAction SilentlyContinue
    if ($null -eq $wingetCmd) {
        Write-Host ' [FAIL]  winget not found. Install Lively Wallpaper manually from https://www.rocksdanister.com/lively/' -ForegroundColor Red
        exit 1
    }

    & winget install --id rocksdanister.LivelyWallpaper --exact --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) {
        Write-Host (' [FAIL]  winget install exited with code ' + $LASTEXITCODE) -ForegroundColor Red
        exit 1
    }

    $livelyRoots = @(Find-LivelyRoots)
    if ($livelyRoots.Count -eq 0) {
        Write-Host ' [WARN]  Lively installed, but install directory could not be auto-detected yet.' -ForegroundColor Yellow
    }
    else {
        Write-Host (' [PASS]  Lively Wallpaper installed at: ' + ($livelyRoots -join '; ')) -ForegroundColor Green
    }
}
else {
    Write-Host (' [PASS]  Lively Wallpaper found: ' + ($livelyRoots -join '; ')) -ForegroundColor Green
}

# 2. Pin Lively executables to Power Saving GPU (Intel Iris Xe -> GpuPreference=1;)
$GpuPrefsKey = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
if (-not (Test-Path $GpuPrefsKey)) {
    New-Item -Path $GpuPrefsKey -Force | Out-Null
}

$TargetExes = @(
    'Lively.exe',
    'Lively.PlayerCefSharp.exe',
    'Lively.PlayerWebView2.exe'
)

foreach ($exeName in $TargetExes) {
    $matchedFiles = New-Object System.Collections.Generic.List[string]
    foreach ($root in $livelyRoots) {
        $found = @(Get-ChildItem -Path $root -Filter $exeName -File -Recurse -ErrorAction SilentlyContinue)
        foreach ($f in $found) {
            $matchedFiles.Add($f.FullName)
        }
    }

    $uniquePaths = @($matchedFiles | Select-Object -Unique)
    if ($uniquePaths.Count -eq 0) {
        Write-Host (' [SKIP]  Not present in detected install: ' + $exeName) -ForegroundColor DarkGray
        continue
    }

    foreach ($exePath in $uniquePaths) {
        Set-ItemProperty -Path $GpuPrefsKey -Name $exePath -Value 'GpuPreference=1;' -Type String
        Write-Host (' [PASS]  Pinned to Iris Xe (GpuPreference=1;): ' + $exePath) -ForegroundColor Green
    }
}

# 3. Validate dist/ and package frontier-wallpaper.zip
$DistIndex = Join-Path $DistDir 'index.html'
if (-not (Test-Path $DistIndex)) {
    Write-Host ''
    Write-Host (' [FAIL]  Build output missing: ' + $DistIndex) -ForegroundColor Red
    Write-Host '         Run: cd apps\frontier-wallpaper; npm.cmd run build' -ForegroundColor Yellow
    exit 1
}

if (Test-Path $ZipPath) {
    Remove-Item -Path $ZipPath -Force
}

Compress-Archive -Path (Join-Path $DistDir '*') -DestinationPath $ZipPath -Force
$zipSizeKb = [Math]::Round(((Get-Item $ZipPath).Length / 1KB), 1)
Write-Host (' [PASS]  Packaged bundle (' + $zipSizeKb + ' KB): ' + $ZipPath) -ForegroundColor Green

# 4. Print Drag-and-Drop & Performance Settings Instructions
Write-Host ''
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' Next Steps in Lively Wallpaper' -ForegroundColor Yellow
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ' 1. Open Lively Wallpaper -> click "+" (Add Wallpaper).' -ForegroundColor White
Write-Host (' 2. Drag and drop this bundle into the window:' ) -ForegroundColor White
Write-Host ('      ' + $ZipPath) -ForegroundColor Cyan
Write-Host ' 3. Open Lively Settings -> Performance and enable:' -ForegroundColor White
Write-Host '      - Fullscreen / Maximized App : Pause' -ForegroundColor Gray
Write-Host '      - On Battery Power           : Pause' -ForegroundColor Gray
Write-Host '      - GPU Preference verified    : Power Saving (Intel Iris Xe)' -ForegroundColor Gray
Write-Host '====================================================================' -ForegroundColor DarkYellow
Write-Host ''
exit 0
