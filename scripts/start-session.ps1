# Start Diagnostic Session
# Creates session metadata and starts monitoring
param(
    [string]$SessionName = "",
    [string]$Activity = "Diagnostic Session"
)

$ErrorActionPreference = "Stop"

try {
    # Generate session ID
    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    if ($SessionName) {
        $sessionId = "$SessionName-$timestamp"
    } else {
        $sessionId = "session-$timestamp"
    }

    # Check for existing active session
    $sessionsPath = "$env:USERPROFILE\.claude\sessions"
    $activeSessions = Get-ChildItem $sessionsPath -Filter "*.json" -ErrorAction SilentlyContinue | Where-Object {
        $content = Get-Content $_.FullName | ConvertFrom-Json
        $content.status -eq "running"
    }

    if ($activeSessions) {
        Write-Host "ERROR: Session already running: $($activeSessions[0].BaseName)" -ForegroundColor Red
        Write-Host "Stop it first with: stop-session.ps1" -ForegroundColor Yellow
        exit 1
    }

    # Create session metadata
    $metadata = @{
        session_id = $sessionId
        activity = $Activity
        start_time = (Get-Date).ToString("o")
        log_file = "$env:USERPROFILE\bin\monitoring\$sessionId.csv"
        baseline_file = "$env:USERPROFILE\bin\monitoring\baseline-idle.csv"
        status = "running"
        samples_collected = 0
    }

    # Save metadata
    $metadataPath = "$sessionsPath\$sessionId.json"
    $metadata | ConvertTo-Json | Out-File $metadataPath -Encoding UTF8

    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host " DIAGNOSTIC SESSION STARTED" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "`nSession ID: $sessionId" -ForegroundColor Green
    Write-Host "Activity: $Activity" -ForegroundColor White
    Write-Host "Start Time: $($metadata.start_time)" -ForegroundColor Gray
    Write-Host "Log File: $($metadata.log_file)" -ForegroundColor Gray
    Write-Host "`nMonitoring: GPU temps, CPU load, VRAM, Power" -ForegroundColor Yellow
    Write-Host "`nSession is now running in background." -ForegroundColor White
    Write-Host "When finished, run: stop-session.ps1`n" -ForegroundColor Yellow

    # Return session ID for caller
    return $sessionId

} catch {
    Write-Host "ERROR: Failed to start session: $_" -ForegroundColor Red
    exit 1
}
