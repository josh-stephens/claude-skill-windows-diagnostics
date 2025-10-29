# Clean Up Old Diagnostic Data
# Archives files with old/incompatible CSV format

$ErrorActionPreference = "Stop"

$monitoringPath = "C:\Users\josh\bin\monitoring"
$archivePath = "C:\Users\josh\bin\monitoring\archive"

# Expected header for new format
$expectedHeader = "Timestamp,GPU_Temp_C,GPU_Util_%,GPU_Mem_Util_%,VRAM_Used_MB,VRAM_Total_MB,Power_W,Power_Limit_W,CPU_Load_%,Top_GPU_Process,Process_VRAM_MB"

# Create archive directory
if (-not (Test-Path $archivePath)) {
    New-Item -ItemType Directory -Path $archivePath | Out-Null
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host " CLEANING UP OLD DIAGNOSTIC DATA" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$csvFiles = Get-ChildItem $monitoringPath -Filter "*.csv"
$archived = 0
$kept = 0

foreach ($file in $csvFiles) {
    # Skip baseline file
    if ($file.Name -eq "baseline-idle.csv") {
        Write-Host "[KEEP] $($file.Name) - Baseline reference" -ForegroundColor Green
        $kept++
        continue
    }

    # Read first line to check header
    try {
        $firstLine = Get-Content $file.FullName -First 1 -Encoding Unicode -ErrorAction SilentlyContinue

        if (-not $firstLine) {
            $firstLine = Get-Content $file.FullName -First 1 -Encoding UTF8 -ErrorAction SilentlyContinue
        }

        # Check if header matches expected format
        if ($firstLine -eq $expectedHeader) {
            Write-Host "[KEEP] $($file.Name) - Compatible format" -ForegroundColor Green
            $kept++
        } else {
            # Archive old format
            $archiveFile = Join-Path $archivePath $file.Name
            Move-Item $file.FullName $archiveFile -Force
            Write-Host "[ARCHIVE] $($file.Name) - Old format" -ForegroundColor Yellow
            $archived++
        }
    } catch {
        Write-Host "[ERROR] $($file.Name) - $_" -ForegroundColor Red
    }
}

# Clean up temp-log.csv if it exists
$tempLog = Join-Path $monitoringPath "temp-log.csv"
if (Test-Path $tempLog) {
    Remove-Item $tempLog -Force
    Write-Host "[DELETE] temp-log.csv - Temporary file removed" -ForegroundColor Yellow
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host " CLEANUP COMPLETE" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "`nKept: $kept files" -ForegroundColor Green
Write-Host "Archived: $archived files" -ForegroundColor Yellow
Write-Host "`nArchive location: $archivePath`n" -ForegroundColor Gray
