param(
    [string]$LogFile
)

# Import CSV with proper encoding (UTF-16LE for Out-File output)
$data = Import-Csv $LogFile -Encoding Unicode

# Calculate statistics
$tempStats = $data | Measure-Object -Property GPU_Temp_C -Average -Maximum -Minimum
$gpuStats = $data | Measure-Object -Property 'GPU_Util_%' -Average -Maximum
$vramStats = $data | Measure-Object -Property VRAM_Used_MB -Average -Maximum -Minimum
$powerStats = $data | Measure-Object -Property Power_W -Average -Maximum -Minimum
$cpuStats = $data | Measure-Object -Property 'CPU_Load_%' -Average -Maximum

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host " DIAGNOSTIC SESSION ANALYSIS" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

Write-Host "`nSamples Collected: $($data.Count)" -ForegroundColor White

Write-Host "`nGPU Temperature:" -ForegroundColor Yellow
Write-Host "  Min: $([math]::Round($tempStats.Minimum, 1))°C" -ForegroundColor Gray
Write-Host "  Avg: $([math]::Round($tempStats.Average, 1))°C" -ForegroundColor Gray
Write-Host "  Max: $([math]::Round($tempStats.Maximum, 1))°C" -ForegroundColor Gray

Write-Host "`nGPU Utilization:" -ForegroundColor Yellow
Write-Host "  Avg: $([math]::Round($gpuStats.Average, 1))%" -ForegroundColor Gray
Write-Host "  Max: $([math]::Round($gpuStats.Maximum, 1))%" -ForegroundColor Gray

Write-Host "`nVRAM Usage:" -ForegroundColor Yellow
Write-Host "  Min: $([math]::Round($vramStats.Minimum / 1024, 1)) GB" -ForegroundColor Gray
Write-Host "  Avg: $([math]::Round($vramStats.Average / 1024, 1)) GB" -ForegroundColor Gray
Write-Host "  Max: $([math]::Round($vramStats.Maximum / 1024, 1)) GB" -ForegroundColor Gray

Write-Host "`nPower Draw:" -ForegroundColor Yellow
Write-Host "  Min: $([math]::Round($powerStats.Minimum, 1)) W" -ForegroundColor Gray
Write-Host "  Avg: $([math]::Round($powerStats.Average, 1)) W" -ForegroundColor Gray
Write-Host "  Max: $([math]::Round($powerStats.Maximum, 1)) W" -ForegroundColor Gray

Write-Host "`nCPU Load:" -ForegroundColor Yellow
Write-Host "  Avg: $([math]::Round($cpuStats.Average, 1))%" -ForegroundColor Gray
Write-Host "  Max: $([math]::Round($cpuStats.Maximum, 1))%" -ForegroundColor Gray

# Find temperature spikes (>60C)
$hotSamples = $data | Where-Object { [int]$_.GPU_Temp_C -gt 60 }
if ($hotSamples.Count -gt 0) {
    Write-Host "`nTEMPERATURE ALERTS:" -ForegroundColor Red
    Write-Host "  $($hotSamples.Count) samples exceeded 60°C" -ForegroundColor Yellow
} else {
    Write-Host "`nTEMPERATURE STATUS:" -ForegroundColor Green
    Write-Host "  All temperatures normal (< 60°C)" -ForegroundColor Gray
}

# Find high GPU usage periods
$heavyLoad = $data | Where-Object { [int]$_.'GPU_Util_%' -gt 80 }
if ($heavyLoad.Count -gt 0) {
    Write-Host "`nHIGH GPU USAGE:" -ForegroundColor Yellow
    Write-Host "  $($heavyLoad.Count) samples with >80% GPU utilization" -ForegroundColor Gray
}

Write-Host "`n========================================`n" -ForegroundColor Cyan
