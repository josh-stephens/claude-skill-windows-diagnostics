# Get Session Status
# Displays current session information

$ErrorActionPreference = "Stop"

try {
    # Find active session
    $sessionsPath = "$env:USERPROFILE\.claude\sessions"
    $activeSessions = Get-ChildItem $sessionsPath -Filter "*.json" -ErrorAction SilentlyContinue | Where-Object {
        $content = Get-Content $_.FullName | ConvertFrom-Json
        $content.status -eq "running"
    }

    if (-not $activeSessions) {
        Write-Host "`nNo active diagnostic session" -ForegroundColor Yellow
        Write-Host "Start one with: start-session.ps1`n" -ForegroundColor Gray
        exit 0
    }

    # Load session metadata
    $metadata = Get-Content $activeSessions[0].FullName | ConvertFrom-Json

    # Calculate duration
    $startTime = [DateTime]::Parse($metadata.start_time)
    $duration = (Get-Date) - $startTime
    $durationMinutes = [math]::Round($duration.TotalMinutes, 1)

    # Count samples if log exists
    $logFile = "$env:USERPROFILE\bin\monitoring\temp-log.csv"
    if (Test-Path $logFile) {
        $sampleCount = (Get-Content $logFile | Measure-Object -Line).Lines - 1
    } else {
        $sampleCount = 0
    }

    # Get current GPU stats
    $currentStats = "N/A"
    try {
        $gpuData = nvidia-smi --query-gpu=temperature.gpu,utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>$null
        if ($gpuData) {
            $gpu = $gpuData -split ','
            $temp = $gpu[0].Trim()
            $util = $gpu[1].Trim()
            $vramUsed = [math]::Round([int]$gpu[2].Trim() / 1024, 1)
            $vramTotal = [math]::Round([int]$gpu[3].Trim() / 1024, 1)
            $currentStats = "GPU: ${temp}C | ${util}% | VRAM: ${vramUsed}/${vramTotal}GB"
        }
    } catch {
        $currentStats = "Unable to read GPU stats"
    }

    # Display status
    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host " DIAGNOSTIC SESSION STATUS" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "`nSession ID: $($metadata.session_id)" -ForegroundColor Green
    Write-Host "Activity: $($metadata.activity)" -ForegroundColor White
    Write-Host "Duration: $durationMinutes minutes" -ForegroundColor Gray
    Write-Host "Samples: $sampleCount" -ForegroundColor Gray
    Write-Host "`nCurrent: $currentStats" -ForegroundColor Yellow
    Write-Host "`nStatus: Running" -ForegroundColor Green
    Write-Host "`nTo stop: stop-session.ps1`n" -ForegroundColor Gray

} catch {
    Write-Host "ERROR: Failed to get status: $_" -ForegroundColor Red
    exit 1
}
