#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows forensic traces cleanup - without compromising system stability

.DESCRIPTION
    Selectively removes traces collected by ForensicCollect.ps1.
    Performs only operations considered safe for system stability.
    Uses -Force to execute; otherwise simulation mode (-WhatIf).

.PARAMETER Simulation
    Simulation mode only - shows what would be done without modifying the system.
    Default: real execution.
#>

[CmdletBinding(SupportsShouldProcess=$true)]
param(
    [switch]$Simulation
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$actuallyRun = -not $Simulation

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        "ERROR" { "Red" }
        "WARN"  { "Yellow" }
        "OK"    { "Green" }
        "SKIP"  { "Gray" }
        default { "White" }
    }
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Safe-Remove {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return }
    try {
        if ($actuallyRun) {
            Remove-Item $Path -Force -Recurse -ErrorAction Stop
            Write-Log "Removed: $Path" "OK"
        } else {
            Write-Log "[Simulation] Would remove: $Path" "SKIP"
        }
    } catch {
        Write-Log "Error: $($_.Exception.Message)" "WARN"
    }
}

function Safe-Clear-RegistryValues {
    param([string]$KeyPath)
    if (-not (Test-Path $KeyPath)) { return }
    try {
        $key = Get-Item $KeyPath -ErrorAction Stop
        $key.GetValueNames() | Where-Object { $_ -notlike 'PS*' } | ForEach-Object {
            if ($actuallyRun) {
                Remove-ItemProperty -Path $KeyPath -Name $_ -Force -ErrorAction SilentlyContinue
            }
        }
        if ($actuallyRun) { Write-Log "Registry keys cleared: $KeyPath" "OK" }
        else { Write-Log "[Simulation] Would clear values: $KeyPath" "SKIP" }
    } catch {
        Write-Log "Registry $KeyPath : $($_.Exception.Message)" "WARN"
    }
}

# ========== CLEANUP ==========
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  FORENSIC TRACES CLEANUP" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
if ($Simulation) {
    Write-Host "`nSIMULATION mode - No changes.`n" -ForegroundColor Yellow
}

# --- 1. POWERSHELL HISTORY ---
Write-Log "Cleaning PowerShell history..."
$psHistory = "$env:APPDATA\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt"
Safe-Remove $psHistory

# --- 2. PREFETCH ---
Write-Log "Cleaning Prefetch..."
$prefetchSrc = "C:\Windows\Prefetch"
if (Test-Path $prefetchSrc) {
    $pfItems = Get-ChildItem $prefetchSrc -Filter "*.pf" -ErrorAction SilentlyContinue
    if ($actuallyRun) { $pfItems | ForEach-Object { Safe-Remove $_.FullName }; Write-Log "Prefetch cleared" "OK" }
    else { Write-Log "[Simulation] Would clear $($pfItems.Count) Prefetch files" "SKIP" }
}

# --- 3. RECENT FILES (including AutomaticDestinations, CustomDestinations, JumpLists) ---
Write-Log "Cleaning Recent folder..."
$recentPath = "$env:APPDATA\Microsoft\Windows\Recent"
if (Test-Path $recentPath) {
    # Remove from deepest to shallowest (files before folders) to avoid failures on locked folders
    $recentAll = Get-ChildItem $recentPath -Recurse -Force -ErrorAction SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending
    if ($actuallyRun) { $recentAll | ForEach-Object { Safe-Remove $_.FullName }; Write-Log "Recent cleared" "OK" }
    else { Write-Log "[Simulation] Would clear $($recentAll.Count) Recent items (including subfolders)" "SKIP" }
}

# --- 3bis. ThumbCache and IconCache (thumbnails/icons viewed) ---
Write-Log "Cleaning ThumbCache and IconCache..."
$explorerCache = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
if (Test-Path $explorerCache) {
    $cacheItems = @(Get-ChildItem $explorerCache -Filter "thumbcache_*.db" -ErrorAction SilentlyContinue) +
                  @(Get-ChildItem $explorerCache -Filter "iconcache_*.db" -ErrorAction SilentlyContinue)
    if ($actuallyRun) { $cacheItems | ForEach-Object { Safe-Remove $_.FullName }; if ($cacheItems.Count -gt 0) { Write-Log "ThumbCache/IconCache cleared" "OK" } }
    else { if ($cacheItems.Count -gt 0) { Write-Log "[Simulation] Would clear $($cacheItems.Count) cache files" "SKIP" } }
}

# --- 4. TEMPORARY FILES ---
Write-Log "Cleaning temporary files..."
$tempPaths = @($env:TEMP, $env:TMP, "$env:LOCALAPPDATA\Temp")
$tempCount = 0
foreach ($tp in $tempPaths) {
    if (Test-Path $tp) {
        $tempItems = Get-ChildItem $tp -ErrorAction SilentlyContinue
        if ($actuallyRun) { $tempItems | ForEach-Object { Safe-Remove $_.FullName } }
        $tempCount += $tempItems.Count
    }
}
if ($actuallyRun) { Write-Log "Temp cleared" "OK" }
else { Write-Log "[Simulation] Would clear $tempCount items in TEMP" "SKIP" }

# --- 5. DNS CACHE ---
Write-Log "Flushing DNS cache..."
if ($actuallyRun) {
    try { ipconfig /flushdns | Out-Null; Write-Log "DNS cache cleared" "OK" } catch { Write-Log "DNS: $($_.Exception.Message)" "WARN" }
} else { Write-Log "[Simulation] Would flush DNS cache" "SKIP" }

# --- 6. MRU OpenSave (ComDlg32) - removes subkeys ---
Write-Log "Cleaning MRU OpenSave..."
$mruBase = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ComDlg32"
$mruSubKeys = @("OpenSaveMRU", "OpenSavePidlMRU", "LastVisitedPidlMRU", "LastVisitedPidlMRULegacy", "CIDSizeMRU")
foreach ($sub in $mruSubKeys) {
    $fullPath = Join-Path $mruBase $sub
    if (Test-Path $fullPath) {
        if ($actuallyRun) {
            try { Remove-Item $fullPath -Recurse -Force -ErrorAction Stop }
            catch { Safe-Clear-RegistryValues $fullPath }
        }
    }
}
if ($actuallyRun) { Write-Log "MRU OpenSave cleared" "OK" }
else { Write-Log "[Simulation] Would clear MRU OpenSave" "SKIP" }

# --- 7. MUICache - clears values (not the key) ---
Write-Log "Cleaning MUICache..."
$muiKeys = @(
    "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache",
    "HKCU:\Microsoft\Windows\ShellNoRoam\MUICache"
)
foreach ($key in $muiKeys) {
    Safe-Clear-RegistryValues $key
}

# --- 8. AppCompatFlags (Compatibility Assistant) - executed programs ---
Write-Log "Cleaning AppCompatFlags..."
$appCompatKeys = @(
    "HKCU:\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Compatibility Assistant\Persisted",
    "HKCU:\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Compatibility Assistant\Store"
)
foreach ($key in $appCompatKeys) {
    Safe-Clear-RegistryValues $key
}

# --- 9. ShellBags - removes subkeys (resets folder views) ---
Write-Log "Cleaning ShellBags..."
$shellBagKeys = @(
    "HKCU:\Software\Microsoft\Windows\ShellNoRoam\BagMRU",
    "HKCU:\Software\Microsoft\Windows\Shell\BagMRU",
    "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\BagMRU"
)
foreach ($sk in $shellBagKeys) {
    if (Test-Path $sk) {
        Get-ChildItem $sk -ErrorAction SilentlyContinue | ForEach-Object {
            if ($actuallyRun) { Remove-Item $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
}
if ($actuallyRun) { Write-Log "ShellBags cleared (folder views reset)" "OK" }
else { Write-Log "[Simulation] Would clear ShellBags" "SKIP" }

# --- 10. UserAssist - clears counters ---
Write-Log "Cleaning UserAssist..."
$uaPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\UserAssist"
if (Test-Path $uaPath) {
    Get-ChildItem $uaPath -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -eq "Count" } | ForEach-Object {
        $countKeyPath = $_.PSPath
        $_.GetValueNames() | ForEach-Object {
            if ($actuallyRun) { Remove-ItemProperty -Path $countKeyPath -Name $_ -Force -ErrorAction SilentlyContinue }
        }
    }
    if ($actuallyRun) { Write-Log "UserAssist cleared" "OK" }
    else { Write-Log "[Simulation] Would clear UserAssist" "SKIP" }
}

# --- 10a. TypedPaths (Explorer address bar history) ---
Write-Log "Cleaning TypedPaths..."
$typedPaths = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\TypedPaths"
if (Test-Path $typedPaths) { Safe-Clear-RegistryValues $typedPaths }

# --- 10b. SessionState (Quick Access / Explorer state) ---
Write-Log "Cleaning SessionState (Quick Access)..."
$sessionState = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\SessionState"
if (Test-Path $sessionState) {
    Get-ChildItem $sessionState -ErrorAction SilentlyContinue | ForEach-Object {
        if ($actuallyRun) { try { Remove-Item $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue } catch {} }
    }
}

# --- 10c. WordWheelQuery (Windows/Start search history) ---
Write-Log "Cleaning WordWheelQuery (Start search)..."
$wwqPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\WordWheelQuery"
if (Test-Path $wwqPath) {
    Safe-Clear-RegistryValues $wwqPath
}

# --- 11. RunMRU (Run dialog) ---
Write-Log "Cleaning RunMRU..."
$runMru = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU"
if (Test-Path $runMru) {
    $props = Get-ItemProperty $runMru -ErrorAction SilentlyContinue
    if ($props) {
        $props | Get-Member -MemberType NoteProperty | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object {
            if ($actuallyRun) { Remove-ItemProperty -Path $runMru -Name $_.Name -Force -ErrorAction SilentlyContinue }
        }
    }
}
if ($actuallyRun) { Write-Log "RunMRU cleared" "OK" }
else { Write-Log "[Simulation] Would clear RunMRU" "SKIP" }

# --- 12. Recycle Bin - all drives ---
Write-Log "Emptying Recycle Bin (secure removal)..."
$recycleTotal = 0
Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Root -match '^[A-Z]:\\$' } | ForEach-Object {
    $recyclePath = Join-Path $_.Root '$Recycle.Bin'
    if (Test-Path $recyclePath) {
        $recycleAll = Get-ChildItem $recyclePath -Recurse -Force -ErrorAction SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending
        if ($actuallyRun) { $recycleAll | ForEach-Object { Safe-Remove $_.FullName } }
        $recycleTotal += $recycleAll.Count
    }
}
if ($actuallyRun) { Write-Log "Recycle Bin emptied" "OK" }
else { Write-Log "[Simulation] Would empty $recycleTotal Recycle Bin items" "SKIP" }

# --- 13. Event logs (optional - may be detected) ---
Write-Log "Cleaning event logs (Application, Security, System)..."
if ($actuallyRun) {
    $evtLogs = @("Application", "Security", "System")
    foreach ($log in $evtLogs) {
        try { wevtutil cl $log 2>$null } catch {}
    }
    Write-Log "Event logs cleared" "OK"
} else { Write-Log "[Simulation] Would clear Application, Security, System logs" "SKIP" }

# --- SUMMARY ---
Write-Host "`n========================================" -ForegroundColor Green
if ($actuallyRun) {
    Write-Host "  CLEANUP COMPLETED" -ForegroundColor Green
} else {
    Write-Host "  SIMULATION COMPLETED" -ForegroundColor Yellow
}
Write-Host "========================================`n" -ForegroundColor Green
