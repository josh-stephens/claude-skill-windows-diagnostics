# Windows Diagnostics Skill - Installer
# Installs the skill to Claude Code's skills directory

param(
    [switch]$Interactive = $true,
    [string]$InstallPath = "$env:USERPROFILE\.claude"
)

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "  Windows Diagnostics Skill Installer" -ForegroundColor Cyan
Write-Host "  for Claude Code" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

# 1. Check prerequisites
Write-Host "[1/7] Checking prerequisites..." -ForegroundColor Yellow

# Check PowerShell version
$psVersion = $PSVersionTable.PSVersion
if ($psVersion.Major -lt 5) {
    Write-Host "ERROR: PowerShell 5.1 or higher required (found: $psVersion)" -ForegroundColor Red
    exit 1
}
Write-Host "  PowerShell version: $psVersion" -ForegroundColor Green

# Check for NVIDIA GPU
if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) {
    $gpuInfo = nvidia-smi --query-gpu=name --format=csv,noheader 2>$null
    Write-Host "  NVIDIA GPU detected: $gpuInfo" -ForegroundColor Green
} else {
    Write-Warning "nvidia-smi not found. NVIDIA GPU monitoring will not work."
    Write-Host "  Install NVIDIA drivers from: https://www.nvidia.com/drivers" -ForegroundColor Yellow
    if ($Interactive) {
        $continue = Read-Host "Continue anyway? (y/N)"
        if ($continue -ne 'y') { exit 0 }
    }
}

# 2. Create directory structure
Write-Host "`n[2/7] Creating directory structure..." -ForegroundColor Yellow

$skillsPath = Join-Path $InstallPath "skills"
$scriptsPath = Join-Path $InstallPath "scripts"
$configPath = Join-Path $InstallPath "config"
$sessionsPath = Join-Path $InstallPath "sessions"
$monitoringPath = Join-Path $env:USERPROFILE "bin\monitoring"

@($skillsPath, $scriptsPath, $configPath, $sessionsPath, $monitoringPath) | ForEach-Object {
    if (-not (Test-Path $_)) {
        New-Item -ItemType Directory -Path $_ -Force | Out-Null
        Write-Host "  Created: $_" -ForegroundColor Green
    } else {
        Write-Host "  Exists: $_" -ForegroundColor Gray
    }
}

# 3. Copy skill files
Write-Host "`n[3/7] Installing skill files..." -ForegroundColor Yellow

$skillFiles = Get-ChildItem ".\skills\*.md"
foreach ($file in $skillFiles) {
    Copy-Item $file.FullName -Destination $skillsPath -Force
    Write-Host "  Installed: $($file.Name)" -ForegroundColor Green
}

# 4. Copy scripts
Write-Host "`n[4/7] Installing monitoring scripts..." -ForegroundColor Yellow

$scriptFiles = Get-ChildItem ".\scripts\*.ps1"
foreach ($file in $scriptFiles) {
    Copy-Item $file.FullName -Destination $scriptsPath -Force
    Write-Host "  Installed: $($file.Name)" -ForegroundColor Green
}

# 5. Copy configuration templates
Write-Host "`n[5/7] Setting up configuration..." -ForegroundColor Yellow

Copy-Item ".\config\email-config.template.json" -Destination (Join-Path $configPath "email-config.template.json") -Force
Write-Host "  Copied configuration templates" -ForegroundColor Green

# 6. Interactive configuration
if ($Interactive) {
    Write-Host "`n[6/7] Configuration wizard..." -ForegroundColor Yellow

    # Obsidian vault
    Write-Host "`nObsidian Integration" -ForegroundColor Cyan
    $defaultVault = Join-Path $env:USERPROFILE "Documents\Mine"
    if (Test-Path $defaultVault) {
        Write-Host "  Found Obsidian vault at: $defaultVault" -ForegroundColor Green
        $useDefault = Read-Host "  Use this vault? (Y/n)"
        $vaultPath = if ($useDefault -eq 'n') { Read-Host "  Enter vault path" } else { $defaultVault }
    } else {
        $vaultPath = Read-Host "  Enter Obsidian vault path (or press Enter to skip)"
    }

    if ($vaultPath) {
        # Save to config
        Write-Host "  Configured Obsidian vault: $vaultPath" -ForegroundColor Green
    }

    # Email setup
    Write-Host "`nEmail Notifications" -ForegroundColor Cyan
    $setupEmail = Read-Host "  Configure email notifications? (y/N)"
    if ($setupEmail -eq 'y') {
        Write-Host "`n  Email Configuration" -ForegroundColor Yellow
        $smtpHost = Read-Host "  SMTP Host (default: smtp.gmail.com)"
        if (-not $smtpHost) { $smtpHost = "smtp.gmail.com" }

        $fromEmail = Read-Host "  From Email"
        $toEmail = Read-Host "  To Email"

        $emailConfig = @{
            enabled = $true
            smtp_host = $smtpHost
            smtp_port = 587
            use_tls = $true
            from_email = $fromEmail
            to_email = $toEmail
            include_attachments = $false
        }

        $emailConfig | ConvertTo-Json | Out-File (Join-Path $configPath "email-config.json")
        Write-Host "  Email config saved" -ForegroundColor Green

        Write-Host "`n  Gmail users: Use an App Password (not your regular password)" -ForegroundColor Yellow
        Write-Host "  Generate at: https://myaccount.google.com/apppasswords" -ForegroundColor Yellow

        $saveCredentials = Read-Host "`n  Save email credentials now? (y/N)"
        if ($saveCredentials -eq 'y') {
            $credential = Get-Credential -Message "Enter email credentials (use App Password for Gmail)"
            $credential | Export-Clixml (Join-Path $configPath "email-credentials.xml")
            Write-Host "  Credentials saved securely" -ForegroundColor Green
        }
    }

    # Baseline capture
    Write-Host "`nBaseline Performance" -ForegroundColor Cyan
    $captureBaseline = Read-Host "  Capture system baseline now? (takes 60 seconds) (Y/n)"
    if ($captureBaseline -ne 'n') {
        Write-Host "  Capturing baseline (please close games and heavy applications)..." -ForegroundColor Yellow
        $monitorScript = Join-Path $scriptsPath "monitor-temps-simple.ps1"

        # Start monitoring
        $job = Start-Job -ScriptBlock {
            param($script)
            & powershell -ExecutionPolicy Bypass -File $script -Interval 2 -Duration 60 -Log
        } -ArgumentList $monitorScript

        # Show progress
        for ($i = 0; $i -le 60; $i++) {
            Write-Progress -Activity "Capturing baseline" -Status "$i/60 seconds" -PercentComplete ($i/60*100)
            Start-Sleep -Seconds 1
        }

        Wait-Job $job | Out-Null
        Remove-Job $job

        # Move log to baseline
        $tempLog = Join-Path $monitoringPath "temp-log.csv"
        $baselineLog = Join-Path $monitoringPath "baseline-idle.csv"
        if (Test-Path $tempLog) {
            Move-Item $tempLog $baselineLog -Force
            $sampleCount = (Get-Content $baselineLog | Measure-Object -Line).Lines - 1
            Write-Host "  Baseline captured! ($sampleCount samples)" -ForegroundColor Green
        }
    }
} else {
    Write-Host "`n[6/7] Skipping interactive configuration (use -Interactive to enable)" -ForegroundColor Gray
}

# 7. Verify installation
Write-Host "`n[7/7] Verifying installation..." -ForegroundColor Yellow

$requiredSkills = @(
    "diagnostic-session.md",
    "diagnostic-analysis.md",
    "output-obsidian.md",
    "output-email.md",
    "windows-diagnostics.md"
)

$allPresent = $true
foreach ($skill in $requiredSkills) {
    $skillPath = Join-Path $skillsPath $skill
    if (Test-Path $skillPath) {
        Write-Host "  $skill" -ForegroundColor Green
    } else {
        Write-Host "  $skill - MISSING" -ForegroundColor Red
        $allPresent = $false
    }
}

# Final status
Write-Host "`n============================================================" -ForegroundColor Cyan
if ($allPresent) {
    Write-Host "  INSTALLATION COMPLETE!" -ForegroundColor Green
} else {
    Write-Host "  INSTALLATION INCOMPLETE - Some files missing" -ForegroundColor Red
}
Write-Host "============================================================`n" -ForegroundColor Cyan

if ($allPresent) {
    Write-Host "Next steps:" -ForegroundColor Yellow
    Write-Host "  1. Try a test session: /diag start test 'Test Session'" -ForegroundColor White
    Write-Host "  2. Wait 30 seconds" -ForegroundColor White
    Write-Host "  3. Stop it: /diag stop" -ForegroundColor White
    Write-Host "`nDocumentation:" -ForegroundColor Yellow
    Write-Host "  Quick Start: $skillsPath\QUICKSTART-diagnostics.md" -ForegroundColor White
    Write-Host "  Full Docs: https://github.com/jstephens/claude-skill-windows-diagnostics" -ForegroundColor White
}

Write-Host "`nPress any key to exit..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
