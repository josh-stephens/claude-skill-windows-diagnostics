# Run Timed Diagnostic Session
# Automatically stops and analyzes after specified duration
param(
    [int]$DurationMinutes = 30,
    [string]$SessionName = "",
    [string]$Activity = "Timed Diagnostic Session"
)

$ErrorActionPreference = "Stop"

try {
    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host " TIMED DIAGNOSTIC SESSION" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "`nDuration: $DurationMinutes minutes" -ForegroundColor Yellow
    Write-Host "Activity: $Activity" -ForegroundColor White

    # Start session
    Write-Host "`nStarting session..." -ForegroundColor Gray
    $sessionId = & "$PSScriptRoot\start-session.ps1" -SessionName $SessionName -Activity $Activity

    if (-not $sessionId) {
        Write-Host "ERROR: Failed to start session" -ForegroundColor Red
        exit 1
    }

    # Calculate duration in seconds
    $durationSeconds = $DurationMinutes * 60

    Write-Host "`nMonitoring will run for $DurationMinutes minutes..." -ForegroundColor Yellow
    Write-Host "Session will auto-stop and analyze at completion." -ForegroundColor Gray

    # Start monitoring with duration limit
    Start-Process powershell -ArgumentList @(
        "-ExecutionPolicy", "Bypass",
        "-File", "$PSScriptRoot\monitor-temps-simple.ps1",
        "-Interval", "2",
        "-Log",
        "-Duration", $durationSeconds
    ) -WindowStyle Hidden

    # Wait for the specified duration
    $checkInterval = 60 # Check every minute
    $elapsed = 0

    while ($elapsed -lt $durationSeconds) {
        Start-Sleep -Seconds $checkInterval
        $elapsed += $checkInterval
        $remainingMinutes = [math]::Ceiling(($durationSeconds - $elapsed) / 60)

        if ($remainingMinutes -gt 0) {
            Write-Host "[$(Get-Date -Format 'HH:mm:ss')] $remainingMinutes minutes remaining..." -ForegroundColor Gray
        }
    }

    # Give monitoring a moment to finish
    Start-Sleep -Seconds 5

    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host " AUTO-STOPPING SESSION" -ForegroundColor Cyan
    Write-Host "========================================`n" -ForegroundColor Cyan

    # Stop the session
    $metadata = & "$PSScriptRoot\stop-session.ps1"

    if (-not $metadata) {
        Write-Host "ERROR: Failed to stop session" -ForegroundColor Red
        exit 1
    }

    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host " ANALYZING SESSION DATA" -ForegroundColor Cyan
    Write-Host "========================================`n" -ForegroundColor Cyan

    # Analyze the session
    & "$PSScriptRoot\analyze-session.ps1" -LogFile $metadata.log_file

    Write-Host "`n========================================" -ForegroundColor Green
    Write-Host " TIMED DIAGNOSTIC COMPLETE" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "`nSession: $($metadata.session_id)" -ForegroundColor White
    Write-Host "Log: $($metadata.log_file)" -ForegroundColor Gray
    Write-Host "`n"

} catch {
    Write-Host "ERROR: $($_)" -ForegroundColor Red
    exit 1
}
