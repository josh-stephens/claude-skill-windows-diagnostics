# Simple GPU/CPU Temperature Monitor
# ASCII-only version for Windows
param(
    [int]$Interval = 2,
    [switch]$Log = $false,
    [int]$Duration = 0  # Run for X seconds, 0 = infinite
)

$logPath = "C:\Users\josh\bin\monitoring\temp-log.csv"
$startTime = Get-Date

# Initialize log
if ($Log -and -not (Test-Path $logPath)) {
    "Timestamp,GPU_Temp_C,GPU_Util_%,GPU_Mem_Util_%,VRAM_Used_MB,VRAM_Total_MB,Power_W,Power_Limit_W,CPU_Load_%,Top_GPU_Process,Process_VRAM_MB" | Out-File $logPath
    Write-Host "[LOG] Created log file: $logPath" -ForegroundColor Green
}

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host "  GPU/CPU TEMPERATURE MONITOR" -ForegroundColor Cyan
Write-Host "  Refresh: ${Interval}s | Press Ctrl+C to stop" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

$iteration = 0

while ($true) {
    $iteration++
    $now = Get-Date
    $elapsed = ($now - $startTime).TotalSeconds

    # Check duration limit
    if ($Duration -gt 0 -and $elapsed -ge $Duration) {
        Write-Host "`n[DONE] Monitoring completed after $Duration seconds" -ForegroundColor Green
        break
    }

    $timestamp = $now.ToString("yyyy-MM-dd HH:mm:ss")

    # Get GPU stats
    try {
        $gpuData = nvidia-smi --query-gpu=temperature.gpu,utilization.gpu,utilization.memory,memory.used,memory.total,power.draw,power.limit --format=csv,noheader,nounits 2>$null

        if ($gpuData) {
            $gpu = $gpuData -split ','
            $gpuTemp = [int]$gpu[0].Trim()
            $gpuUtil = [int]$gpu[1].Trim()
            $gpuMemUtil = [int]$gpu[2].Trim()
            $gpuMemUsed = [int]$gpu[3].Trim()
            $gpuMemTotal = [int]$gpu[4].Trim()
            $gpuPower = [math]::Round([float]$gpu[5].Trim(), 1)
            $gpuPowerLimit = [math]::Round([float]$gpu[6].Trim(), 1)

            # Determine status
            $tempStatus = if ($gpuTemp -lt 60) { "OK" } elseif ($gpuTemp -lt 75) { "WARM" } else { "HOT" }
            $tempColor = if ($gpuTemp -lt 60) { "Green" } elseif ($gpuTemp -lt 75) { "Yellow" } else { "Red" }

            # Get CPU
            $cpuLoad = [int](Get-CimInstance -ClassName Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average

            # Get GPU process information
            $topProcess = "None"
            $processVRAM = 0
            try {
                $procData = nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv,noheader,nounits 2>$null
                if ($procData) {
                    $processes = $procData -split "`n" | Where-Object { $_.Trim() -ne "" }
                    if ($processes.Count -gt 0) {
                        # Get the process using most VRAM
                        $maxProc = $processes | ForEach-Object {
                            $parts = $_ -split ','
                            [PSCustomObject]@{
                                PID = $parts[0].Trim()
                                Name = $parts[1].Trim()
                                VRAM = [int]$parts[2].Trim()
                            }
                        } | Sort-Object VRAM -Descending | Select-Object -First 1

                        if ($maxProc) {
                            $topProcess = $maxProc.Name
                            $processVRAM = $maxProc.VRAM
                        }
                    }
                }
            } catch {
                # Silently fail if process info unavailable
            }

            # Display
            Write-Host "`n[$timestamp] Sample #$iteration" -ForegroundColor Gray
            Write-Host "  GPU Temp: " -NoNewline
            Write-Host "$gpuTemp C [$tempStatus]" -ForegroundColor $tempColor -NoNewline
            Write-Host "  |  GPU Load: $gpuUtil%  |  VRAM: $gpuMemUsed / $gpuMemTotal MB  |  Power: $gpuPower / $gpuPowerLimit W"
            Write-Host "  CPU Load: $cpuLoad%" -ForegroundColor $(if($cpuLoad -gt 80){"Yellow"}else{"Gray"})

            if ($topProcess -ne "None") {
                Write-Host "  Top GPU Process: $topProcess ($processVRAM MB)" -ForegroundColor Cyan
            }

            # Warnings
            if ($gpuTemp -gt 85) {
                Write-Host "  ** WARNING: High GPU temperature! **" -ForegroundColor Red
            }
            if ($gpuPower / $gpuPowerLimit -gt 0.95) {
                Write-Host "  ** NOTICE: GPU power limiting **" -ForegroundColor Yellow
            }

            # Log to CSV
            if ($Log) {
                "$timestamp,$gpuTemp,$gpuUtil,$gpuMemUtil,$gpuMemUsed,$gpuMemTotal,$gpuPower,$gpuPowerLimit,$cpuLoad,$topProcess,$processVRAM" | Out-File $logPath -Append
            }
        } else {
            Write-Host "`n[$timestamp] ERROR: Unable to read GPU data" -ForegroundColor Red
        }

    } catch {
        Write-Host "`n[$timestamp] ERROR: $_" -ForegroundColor Red
    }

    Start-Sleep -Seconds $Interval
}

if ($Log) {
    Write-Host "`n[LOG] Data saved to: $logPath" -ForegroundColor Green
}
