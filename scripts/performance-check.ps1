# Enhanced Performance Check Script
# Comprehensive system diagnostics with intelligent analysis and recommendations

param(
    [switch]$Verbose,
    [switch]$Json,
    [switch]$Watch,
    [string]$Compare,
    [switch]$Help
)

$ErrorActionPreference = 'SilentlyContinue'
$HistoryPath = "$env:USERPROFILE\.claude\perf-history"

# Ensure history directory exists
if (-not (Test-Path $HistoryPath)) {
    New-Item -ItemType Directory -Path $HistoryPath -Force | Out-Null
}

# Show help
if ($Help) {
    Write-Host @"
Enhanced Performance Check - Comprehensive System Diagnostics

USAGE:
    performance-check.ps1 [-Verbose] [-Json] [-Watch] [-Compare <timestamp>] [-Help]

OPTIONS:
    -Verbose        Show detailed analysis and all metrics
    -Json           Output results in JSON format
    -Watch          Continuous monitoring mode (updates every 5 seconds)
    -Compare        Compare with historical snapshot (timestamp format: yyyyMMdd-HHmmss)
    -Help           Show this help message

EXAMPLES:
    .\performance-check.ps1
    .\performance-check.ps1 -Verbose
    .\performance-check.ps1 -Json
    .\performance-check.ps1 -Compare 20251015-143022

"@ -ForegroundColor Cyan
    exit
}

# Data collection object
$perfData = @{
    Timestamp = Get-Date
    TimestampStr = Get-Date -Format 'yyyyMMdd-HHmmss'
    HealthScore = 100
    Issues = @()
    Recommendations = @()
    Metrics = @{}
}

# Helper function for colored output
function Write-Metric {
    param($Label, $Value, $Unit = "", $GoodThreshold = 50, $BadThreshold = 80, [switch]$Invert)
    if ($Json) { return }

    $numValue = if ($Value -match '^\d+\.?\d*$') { [double]$Value } else { 0 }
    $color = 'Green'
    if ($Invert) {
        if ($numValue -lt $GoodThreshold) { $color = 'Red' }
        elseif ($numValue -lt $BadThreshold) { $color = 'Yellow' }
    } else {
        if ($numValue -gt $BadThreshold) { $color = 'Red' }
        elseif ($numValue -gt $GoodThreshold) { $color = 'Yellow' }
    }
    Write-Host "  $Label`: " -NoNewline
    Write-Host "$Value$Unit" -ForegroundColor $color
}

# Issue detection
function Add-Issue {
    param($Severity, $Message, $HealthImpact = 10)
    $perfData.Issues += @{
        Severity = $Severity
        Message = $Message
    }
    $perfData.HealthScore -= $HealthImpact
    if ($perfData.HealthScore -lt 0) { $perfData.HealthScore = 0 }
}

# Recommendation tracking
function Add-Recommendation {
    param($Action, $Reason, $Priority = "Medium")
    $perfData.Recommendations += @{
        Action = $Action
        Reason = $Reason
        Priority = $Priority
    }
}

# Main data collection
function Collect-PerformanceData {
    # CPU Metrics
    $cpuLoad = [math]::Round((Get-Counter '\Processor(_Total)\% Processor Time').CounterSamples.CookedValue, 1)
    $perfData.Metrics.CPU = @{
        Load = $cpuLoad
        Cores = (Get-WmiObject Win32_Processor).NumberOfCores
        LogicalProcessors = (Get-WmiObject Win32_Processor).NumberOfLogicalProcessors
    }

    if ($cpuLoad -gt 90) {
        Add-Issue "Critical" "CPU load extremely high: $cpuLoad%" -HealthImpact 30
        Add-Recommendation "Identify and close CPU-intensive processes" "CPU at $cpuLoad%" "High"
    } elseif ($cpuLoad -gt 70) {
        Add-Issue "Warning" "CPU load high: $cpuLoad%" -HealthImpact 15
    }

    # Memory Metrics
    $os = Get-CimInstance Win32_OperatingSystem
    $totalMem = [math]::Round($os.TotalVisibleMemorySize/1MB, 1)
    $freeMem = [math]::Round($os.FreePhysicalMemory/1MB, 1)
    $usedMem = [math]::Round($totalMem - $freeMem, 1)
    $memPercent = [math]::Round(($usedMem/$totalMem)*100, 1)

    $perfData.Metrics.Memory = @{
        UsedGB = $usedMem
        FreeGB = $freeMem
        TotalGB = $totalMem
        UsedPercent = $memPercent
    }

    if ($memPercent -gt 90) {
        Add-Issue "Critical" "Memory critically low: $memPercent%" -HealthImpact 30
        Add-Recommendation "Close unused applications or restart system" "Memory at $memPercent%" "High"
    } elseif ($memPercent -gt 80) {
        Add-Issue "Warning" "Memory pressure high: $memPercent%" -HealthImpact 15
        Add-Recommendation "Consider closing some applications" "Memory at $memPercent%" "Medium"
    }

    # GPU Metrics (NVIDIA)
    $nvidiaOutput = nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu --format=csv,noheader,nounits 2>$null
    if ($nvidiaOutput) {
        $gpu = $nvidiaOutput -split ','
        $gpuUtil = [int]$gpu[0].Trim()
        $vramUsedMB = [int]$gpu[1].Trim()
        $vramTotalMB = [int]$gpu[2].Trim()
        $gpuTemp = [int]$gpu[3].Trim()
        $vramUsedGB = [math]::Round($vramUsedMB / 1024, 1)
        $vramTotalGB = [math]::Round($vramTotalMB / 1024, 1)
        $vramPercent = [math]::Round(($vramUsedMB/$vramTotalMB)*100, 0)

        $gpuName = (nvidia-smi --query-gpu=name --format=csv,noheader 2>$null).Trim()

        $perfData.Metrics.GPU = @{
            Name = $gpuName
            Utilization = $gpuUtil
            VRAMUsedGB = $vramUsedGB
            VRAMTotalGB = $vramTotalGB
            VRAMPercent = $vramPercent
            Temperature = $gpuTemp
        }

        if ($gpuTemp -gt 85) {
            Add-Issue "Critical" "GPU temperature critical: $gpuTemp C" -HealthImpact 25
            Add-Recommendation "Check GPU cooling and ventilation" "GPU at $gpuTemp C" "High"
        } elseif ($gpuTemp -gt 75) {
            Add-Issue "Warning" "GPU temperature elevated: $gpuTemp C" -HealthImpact 10
        }

        if ($vramPercent -gt 95) {
            Add-Issue "Warning" "VRAM nearly exhausted: $vramPercent%" -HealthImpact 15
        }
    }

    # Process Analysis
    $processes = Get-Process | Where-Object {$_.WS -gt 50MB -or $_.CPU -gt 5}
    $topProcs = $processes | Sort-Object WS -Descending | Select-Object -First 15

    $perfData.Metrics.TopProcesses = @()
    $browserProcesses = @{}

    foreach ($proc in $topProcs) {
        $procInfo = @{
            Name = $proc.ProcessName
            PID = $proc.Id
            RAMGB = [math]::Round($proc.WS/1GB, 2)
            CPUTime = [math]::Round($proc.CPU, 0)
        }

        # Try to get I/O stats
        try {
            $ioCounters = Get-Counter "\Process($($proc.ProcessName))\IO Read Bytes/sec" -ErrorAction SilentlyContinue
            if ($ioCounters) {
                $procInfo.IOReadMBps = [math]::Round($ioCounters.CounterSamples.CookedValue / 1MB, 2)
            }
        } catch {}

        $perfData.Metrics.TopProcesses += $procInfo

        # Group browser processes
        $browserNames = @('vivaldi', 'chrome', 'msedge', 'firefox', 'brave', 'opera')
        foreach ($browser in $browserNames) {
            if ($proc.ProcessName -like "*$browser*") {
                if (-not $browserProcesses.ContainsKey($browser)) {
                    $browserProcesses[$browser] = @{ Count = 0; TotalRAM = 0 }
                }
                $browserProcesses[$browser].Count++
                $browserProcesses[$browser].TotalRAM += $proc.WS
            }
        }
    }

    # Browser summary
    $perfData.Metrics.Browsers = @{}
    foreach ($browser in $browserProcesses.Keys) {
        $ramGB = [math]::Round($browserProcesses[$browser].TotalRAM / 1GB, 2)
        $count = $browserProcesses[$browser].Count
        $perfData.Metrics.Browsers[$browser] = @{
            ProcessCount = $count
            TotalRAMGB = $ramGB
        }

        if ($ramGB -gt 4) {
            Add-Recommendation "Consider closing unused browser tabs in $browser" "$browser using $ramGB GB RAM" "Low"
        }
    }

    # WSL Analysis
    $wslProcs = Get-Process -Name "vmmemWSL" -ErrorAction SilentlyContinue
    if ($wslProcs) {
        $wslMem = [math]::Round(($wslProcs | Measure-Object -Property WS -Sum).Sum / 1GB, 2)
        $perfData.Metrics.WSL = @{
            Enabled = $true
            MemoryGB = $wslMem
        }

        if ($wslMem -gt 8) {
            Add-Issue "Warning" "WSL using excessive memory: $wslMem GB" -HealthImpact 10
            Add-Recommendation "Run 'wsl --shutdown' if not actively using WSL" "WSL using $wslMem GB" "Medium"
        } elseif ($wslMem -gt 4) {
            Add-Recommendation "Consider 'wsl --shutdown' to reclaim memory" "WSL using $wslMem GB" "Low"
        }

        # Check WSL distributions
        $wslDistros = wsl -l -v 2>$null
        if ($wslDistros) {
            $perfData.Metrics.WSL.Distributions = @()
            foreach ($line in $wslDistros) {
                if ($line -match '^\s*[\*\s]\s+(\S+)\s+(\S+)\s+(\d+)') {
                    $perfData.Metrics.WSL.Distributions += @{
                        Name = $matches[1]
                        State = $matches[2]
                        Version = $matches[3]
                    }
                }
            }
        }
    } else {
        $perfData.Metrics.WSL = @{ Enabled = $false }
    }

    # Disk Space
    $perfData.Metrics.Disks = @()
    $drives = Get-PSDrive -PSProvider FileSystem | Where-Object {$_.Used -ne $null -and $_.Name -match '^[A-Z]$'}
    foreach ($drive in $drives) {
        $usedGB = [math]::Round($drive.Used/1GB, 1)
        $freeGB = [math]::Round($drive.Free/1GB, 1)
        $totalGB = $usedGB + $freeGB
        if ($totalGB -gt 0) {
            $usedPercent = [math]::Round(($usedGB/$totalGB)*100, 1)

            $diskInfo = @{
                Letter = $drive.Name
                UsedGB = $usedGB
                FreeGB = $freeGB
                TotalGB = $totalGB
                UsedPercent = $usedPercent
            }

            $perfData.Metrics.Disks += $diskInfo

            if ($usedPercent -gt 95) {
                Add-Issue "Critical" "Disk $($drive.Name): critically low space: $usedPercent%" -HealthImpact 25
                Add-Recommendation "Run disk cleanup on drive $($drive.Name):" "Only $freeGB GB free" "High"
            } elseif ($usedPercent -gt 85) {
                Add-Issue "Warning" "Disk $($drive.Name): low space: $usedPercent%" -HealthImpact 10
                Add-Recommendation "Clean up drive $($drive.Name):" "$freeGB GB free" "Medium"
            }
        }
    }

    # Disk I/O Performance
    try {
        $diskReads = Get-Counter '\PhysicalDisk(_Total)\Disk Reads/sec' -ErrorAction SilentlyContinue
        $diskWrites = Get-Counter '\PhysicalDisk(_Total)\Disk Writes/sec' -ErrorAction SilentlyContinue
        $diskQueue = Get-Counter '\PhysicalDisk(_Total)\Current Disk Queue Length' -ErrorAction SilentlyContinue

        if ($diskReads -and $diskWrites) {
            $perfData.Metrics.DiskIO = @{
                ReadsPerSec = [math]::Round($diskReads.CounterSamples.CookedValue, 1)
                WritesPerSec = [math]::Round($diskWrites.CounterSamples.CookedValue, 1)
                QueueLength = [math]::Round($diskQueue.CounterSamples.CookedValue, 1)
            }

            if ($perfData.Metrics.DiskIO.QueueLength -gt 10) {
                Add-Issue "Warning" "High disk queue length: $($perfData.Metrics.DiskIO.QueueLength)" -HealthImpact 15
                Add-Recommendation "Check for disk-intensive processes" "Disk queue at $($perfData.Metrics.DiskIO.QueueLength)" "Medium"
            }
        }
    } catch {}

    # Network Metrics
    try {
        $netBytes = Get-Counter '\Network Interface(*)\Bytes Total/sec' -ErrorAction SilentlyContinue
        if ($netBytes) {
            $totalBytesPerSec = ($netBytes.CounterSamples | Measure-Object -Property CookedValue -Sum).Sum
            $mbps = [math]::Round($totalBytesPerSec / 1MB, 2)

            $perfData.Metrics.Network = @{
                MBps = $mbps
                Mbits = [math]::Round($mbps * 8, 2)
            }
        }
    } catch {}

    # System Info
    $uptime = (Get-Date) - $os.LastBootUpTime
    $cpu = Get-WmiObject Win32_Processor

    $perfData.Metrics.System = @{
        CPUModel = $cpu.Name
        UptimeDays = [math]::Round($uptime.TotalDays, 1)
        UptimeHours = [math]::Round($uptime.TotalHours, 1)
        LastBoot = $os.LastBootUpTime
    }

    # Check for long uptime
    if ($uptime.TotalDays -gt 14) {
        Add-Recommendation "Consider restarting to apply updates" "System uptime: $([math]::Round($uptime.TotalDays, 0)) days" "Low"
    }

    # Check pending Windows updates (with timeout to avoid hanging)
    if ($Verbose) {
        try {
            $updateJob = Start-Job -ScriptBlock {
                $updateSession = New-Object -ComObject Microsoft.Update.Session
                $updateSearcher = $updateSession.CreateUpdateSearcher()
                $searchResult = $updateSearcher.Search("IsInstalled=0")
                return $searchResult.Updates.Count
            }

            $completed = Wait-Job -Job $updateJob -Timeout 5
            if ($completed) {
                $pendingUpdates = Receive-Job -Job $updateJob
                if ($pendingUpdates -gt 0) {
                    $perfData.Metrics.System.PendingUpdates = $pendingUpdates
                    if ($pendingUpdates -gt 10) {
                        Add-Recommendation "Install $pendingUpdates pending Windows updates" "System has pending updates" "Medium"
                    }
                }
            }
            Remove-Job -Job $updateJob -Force
        } catch {}
    }
}

# Display formatted output
function Show-PerformanceReport {
    if ($Json) {
        $perfData | ConvertTo-Json -Depth 10
        return
    }

    # Header
    Write-Host "`n============================================================" -ForegroundColor Cyan
    Write-Host "         ENHANCED PERFORMANCE REPORT" -ForegroundColor Cyan
    Write-Host "         $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
    Write-Host "============================================================`n" -ForegroundColor Cyan

    # Health Score
    $healthColor = if ($perfData.HealthScore -ge 80) { 'Green' } elseif ($perfData.HealthScore -ge 60) { 'Yellow' } else { 'Red' }
    Write-Host "--- SYSTEM HEALTH SCORE: " -NoNewline -ForegroundColor White
    Write-Host "$($perfData.HealthScore)/100" -ForegroundColor $healthColor
    if ($perfData.HealthScore -lt 100) {
        Write-Host "  Found $($perfData.Issues.Count) issue(s), $($perfData.Recommendations.Count) recommendation(s)" -ForegroundColor Gray
    }
    Write-Host ""

    # Quick Summary
    Write-Host "--- QUICK SUMMARY ---" -ForegroundColor Green
    Write-Metric "CPU Load" $perfData.Metrics.CPU.Load "%" -GoodThreshold 30 -BadThreshold 70

    $mem = $perfData.Metrics.Memory
    Write-Host "  Memory: " -NoNewline
    Write-Host ('{0}% ' -f $mem.UsedPercent) -NoNewline -ForegroundColor $(
        if ($mem.UsedPercent -gt 85) {'Red'} elseif ($mem.UsedPercent -gt 60) {'Yellow'} else {'Green'}
    )
    Write-Host ('{0} / {1} GB' -f $mem.UsedGB, $mem.TotalGB)

    if ($perfData.Metrics.GPU) {
        $gpu = $perfData.Metrics.GPU
        Write-Metric "GPU Load" $gpu.Utilization "%" -GoodThreshold 60 -BadThreshold 90
        Write-Host "  VRAM: " -NoNewline
        Write-Host ('{0}% ' -f $gpu.VRAMPercent) -NoNewline -ForegroundColor $(
            if ($gpu.VRAMPercent -gt 90) {'Red'} elseif ($gpu.VRAMPercent -gt 70) {'Yellow'} else {'Green'}
        )
        Write-Host ('{0} / {1} GB' -f $gpu.VRAMUsedGB, $gpu.VRAMTotalGB)
        Write-Metric "GPU Temp" $gpu.Temperature "C" -GoodThreshold 70 -BadThreshold 80
    }

    # Network
    if ($perfData.Metrics.Network) {
        Write-Host "  Network: $($perfData.Metrics.Network.MBps) MB/s ($($perfData.Metrics.Network.Mbits) Mbps)"
    }

    Write-Host ""

    # Issues
    if ($perfData.Issues.Count -gt 0) {
        Write-Host "--- DETECTED ISSUES ---" -ForegroundColor Red
        foreach ($issue in $perfData.Issues) {
            $color = if ($issue.Severity -eq 'Critical') { 'Red' } else { 'Yellow' }
            Write-Host "  [$($issue.Severity)] $($issue.Message)" -ForegroundColor $color
        }
        Write-Host ""
    }

    # Top Processes
    Write-Host "--- TOP RESOURCE CONSUMERS ---" -ForegroundColor Yellow
    $procTable = $perfData.Metrics.TopProcesses | Select-Object -First 10 | ForEach-Object {
        [PSCustomObject]@{
            Process = $_.Name.PadRight(20).Substring(0,20)
            PID = $_.PID
            RAM_GB = $_.RAMGB
            CPU_s = $_.CPUTime
        }
    }
    $procTable | Format-Table -AutoSize | Out-String | ForEach-Object {
        $_ -split "`n" | Where-Object {$_ -match '\S'} | ForEach-Object { "  $_" }
    }

    # Browser Summary
    if ($perfData.Metrics.Browsers.Count -gt 0) {
        Write-Host "--- BROWSER USAGE ---" -ForegroundColor Magenta
        foreach ($browser in $perfData.Metrics.Browsers.Keys) {
            $b = $perfData.Metrics.Browsers[$browser]
            Write-Host ('  {0}: {1} GB ({2} processes)' -f $browser, $b.TotalRAMGB, $b.ProcessCount)
        }
        Write-Host ""
    }

    # WSL Info
    if ($perfData.Metrics.WSL.Enabled) {
        Write-Host "--- WSL STATUS ---" -ForegroundColor Cyan
        Write-Host "  Memory: $($perfData.Metrics.WSL.MemoryGB) GB"
        if ($perfData.Metrics.WSL.Distributions) {
            Write-Host "  Distributions:"
            foreach ($distro in $perfData.Metrics.WSL.Distributions) {
                Write-Host "    - $($distro.Name) [$($distro.State)] (WSL$($distro.Version))"
            }
        }
        Write-Host ""
    }

    # Disk Info
    Write-Host "--- DISK SPACE ---" -ForegroundColor Blue
    foreach ($disk in $perfData.Metrics.Disks) {
        Write-Host ('  {0}:\ ' -f $disk.Letter) -NoNewline
        Write-Host ('{0}% used ' -f $disk.UsedPercent) -NoNewline -ForegroundColor $(
            if ($disk.UsedPercent -gt 90) {'Red'}
            elseif ($disk.UsedPercent -gt 80) {'Yellow'}
            else {'Green'}
        )
        Write-Host ('({0} GB free of {1} GB)' -f $disk.FreeGB, $disk.TotalGB)
    }

    # Disk I/O
    if ($perfData.Metrics.DiskIO) {
        Write-Host "  I/O: $($perfData.Metrics.DiskIO.ReadsPerSec) reads/s, $($perfData.Metrics.DiskIO.WritesPerSec) writes/s"
        if ($perfData.Metrics.DiskIO.QueueLength -gt 2) {
            Write-Host "  Queue Length: $($perfData.Metrics.DiskIO.QueueLength)" -ForegroundColor Yellow
        }
    }
    Write-Host ""

    # Recommendations
    if ($perfData.Recommendations.Count -gt 0) {
        Write-Host "--- RECOMMENDATIONS ---" -ForegroundColor Green
        $sortedRecs = $perfData.Recommendations | Sort-Object {
            switch ($_.Priority) {
                'High' { 1 }
                'Medium' { 2 }
                'Low' { 3 }
            }
        }
        foreach ($rec in $sortedRecs) {
            $priorityColor = switch ($rec.Priority) {
                'High' { 'Red' }
                'Medium' { 'Yellow' }
                'Low' { 'Cyan' }
            }
            Write-Host "  [$($rec.Priority)] " -NoNewline -ForegroundColor $priorityColor
            Write-Host $rec.Action -ForegroundColor White
            Write-Host "      Reason: $($rec.Reason)" -ForegroundColor Gray
        }
        Write-Host ""
    }

    # System Footer
    Write-Host ('System: {0} ({1}C/{2}T)' -f $perfData.Metrics.System.CPUModel, $perfData.Metrics.CPU.Cores, $perfData.Metrics.CPU.LogicalProcessors) -ForegroundColor DarkGray
    Write-Host ('Uptime: {0} days ({1} hours)' -f $perfData.Metrics.System.UptimeDays, $perfData.Metrics.System.UptimeHours) -ForegroundColor DarkGray
    if ($perfData.Metrics.GPU) {
        Write-Host ('GPU: {0}' -f $perfData.Metrics.GPU.Name) -ForegroundColor DarkGray
    }
    if ($perfData.Metrics.System.PendingUpdates) {
        Write-Host ('Pending Updates: {0}' -f $perfData.Metrics.System.PendingUpdates) -ForegroundColor DarkGray
    }
    Write-Host ""
}

# Save historical snapshot
function Save-Snapshot {
    $snapshotFile = Join-Path $HistoryPath "$($perfData.TimestampStr).json"
    $perfData | ConvertTo-Json -Depth 10 | Out-File $snapshotFile

    # Clean old snapshots (keep last 100)
    $snapshots = Get-ChildItem $HistoryPath -Filter "*.json" | Sort-Object LastWriteTime -Descending
    if ($snapshots.Count -gt 100) {
        $snapshots | Select-Object -Skip 100 | Remove-Item -Force
    }
}

# Compare with historical data
function Compare-WithHistory {
    param($HistoricalTimestamp)

    $historicalFile = Join-Path $HistoryPath "$HistoricalTimestamp.json"
    if (-not (Test-Path $historicalFile)) {
        Write-Host "Historical snapshot not found: $HistoricalTimestamp" -ForegroundColor Red
        Write-Host "Available snapshots:" -ForegroundColor Yellow
        Get-ChildItem $HistoryPath -Filter "*.json" | Select-Object -Last 10 | ForEach-Object {
            Write-Host "  $($_.BaseName)"
        }
        return
    }

    $historical = Get-Content $historicalFile | ConvertFrom-Json

    Write-Host "`n--- COMPARISON WITH $HistoricalTimestamp ---" -ForegroundColor Cyan
    Write-Host "  Health Score: $($historical.HealthScore) -> $($perfData.HealthScore) " -NoNewline
    $delta = $perfData.HealthScore - $historical.HealthScore
    if ($delta -gt 0) {
        Write-Host "(+$delta)" -ForegroundColor Green
    } elseif ($delta -lt 0) {
        Write-Host "($delta)" -ForegroundColor Red
    } else {
        Write-Host "(no change)" -ForegroundColor Gray
    }

    Write-Host "  CPU Load: $($historical.Metrics.CPU.Load)% -> $($perfData.Metrics.CPU.Load)%"
    Write-Host "  Memory: $($historical.Metrics.Memory.UsedPercent)% -> $($perfData.Metrics.Memory.UsedPercent)%"

    if ($perfData.Metrics.WSL.Enabled -and $historical.Metrics.WSL.Enabled) {
        Write-Host "  WSL Memory: $($historical.Metrics.WSL.MemoryGB)GB -> $($perfData.Metrics.WSL.MemoryGB)GB"
    }
    Write-Host ""
}

# Watch mode
function Start-WatchMode {
    while ($true) {
        Clear-Host
        Collect-PerformanceData
        Show-PerformanceReport
        Write-Host "Press Ctrl+C to exit watch mode..." -ForegroundColor DarkGray
        Start-Sleep -Seconds 5
        $perfData = @{
            Timestamp = Get-Date
            TimestampStr = Get-Date -Format 'yyyyMMdd-HHmmss'
            HealthScore = 100
            Issues = @()
            Recommendations = @()
            Metrics = @{}
        }
    }
}

# Main execution
try {
    if ($Watch) {
        Start-WatchMode
    } else {
        Collect-PerformanceData
        Show-PerformanceReport

        if ($Compare) {
            Compare-WithHistory -HistoricalTimestamp $Compare
        }

        # Save snapshot (unless in JSON mode)
        if (-not $Json) {
            Save-Snapshot
        }
    }
} catch {
    Write-Host "Error during performance check: $_" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor Red
}
