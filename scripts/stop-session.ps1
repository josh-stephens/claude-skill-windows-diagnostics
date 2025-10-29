# Stop Diagnostic Session
# Stops monitoring and updates session metadata
# Returns session info for analysis

$ErrorActionPreference = "Stop"

try {
    # Find active session
    $sessionsPath = "$env:USERPROFILE\.claude\sessions"
    $activeSessions = Get-ChildItem $sessionsPath -Filter "*.json" -ErrorAction SilentlyContinue | Where-Object {
        $content = Get-Content $_.FullName | ConvertFrom-Json
        $content.status -eq "running"
    }

    if (-not $activeSessions) {
        Write-Host "ERROR: No active session found" -ForegroundColor Red
        Write-Host "Start a session first with: start-session.ps1" -ForegroundColor Yellow
        exit 1
    }

    # Load session metadata
    $sessionFile = $activeSessions[0]
    $metadata = Get-Content $sessionFile.FullName | ConvertFrom-Json

    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host " STOPPING DIAGNOSTIC SESSION" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "`nSession ID: $($metadata.session_id)" -ForegroundColor Green
    Write-Host "Activity: $($metadata.activity)" -ForegroundColor White

    # Calculate duration
    $startTime = [DateTime]::Parse($metadata.start_time)
    $endTime = Get-Date
    $duration = ($endTime - $startTime).TotalMinutes

    # Rename and move log file
    $tempLog = "$env:USERPROFILE\bin\monitoring\temp-log.csv"
    $finalLog = $metadata.log_file

    if (Test-Path $tempLog) {
        Move-Item $tempLog $finalLog -Force
        $sampleCount = (Get-Content $finalLog | Measure-Object -Line).Lines - 1
        Write-Host "Samples Collected: $sampleCount" -ForegroundColor Gray
    } else {
        Write-Host "WARNING: No log file found at $tempLog" -ForegroundColor Yellow
        $sampleCount = 0
    }

    # Update metadata
    $metadata | Add-Member -MemberType NoteProperty -Name "end_time" -Value $endTime.ToString("o") -Force
    $metadata | Add-Member -MemberType NoteProperty -Name "duration_minutes" -Value ([math]::Round($duration, 1)) -Force
    $metadata | Add-Member -MemberType NoteProperty -Name "samples_collected" -Value $sampleCount -Force
    $metadata.status = "completed"

    # Save updated metadata
    $metadata | ConvertTo-Json | Out-File $sessionFile.FullName -Encoding UTF8

    Write-Host "Duration: $([math]::Round($duration, 1)) minutes" -ForegroundColor Gray
    Write-Host "Status: Completed" -ForegroundColor Green

    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host " SESSION STOPPED" -ForegroundColor Cyan
    Write-Host "========================================`n" -ForegroundColor Cyan

    # Return metadata for analysis
    return $metadata

} catch {
    Write-Host "ERROR: Failed to stop session: $_" -ForegroundColor Red
    exit 1
}
