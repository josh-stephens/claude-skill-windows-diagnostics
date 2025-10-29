---
name: windows-system-diagnostics
description: "Comprehensive GPU/CPU monitoring and crash analysis for Windows 11 with NVIDIA graphics. Track temperatures, performance metrics, and generate diagnostic reports during gaming or stress testing."
license: "MIT"
---

# Windows System Diagnostics

Monitor system performance during intensive workloads (gaming, stress testing) with automatic GPU/CPU tracking, thermal analysis, crash detection, and multi-format reporting.

## Purpose

To diagnose system instability and performance issues on Windows 11 by:
- Monitoring real-time GPU temperature, utilization, VRAM, and power consumption
- Tracking CPU load and top processes
- Detecting thermal throttling, power limiting, and memory pressure
- Analyzing crash patterns and performance anomalies
- Generating actionable reports in Obsidian and email formats

## When to Invoke This Skill

Use this skill when:
- Investigating game crashes or system instability
- Monitoring temperatures during intensive workloads
- Running timed diagnostic sessions (e.g., "Run diagnostics for 30 minutes")
- Checking current system health
- Analyzing historical performance data
- User requests `/diag start`, `/diag stop`, `/diag status`, or diagnostic checks

## Requirements

- Windows 11
- NVIDIA GPU with nvidia-smi available
- PowerShell 5.1 or higher
- Scripts located in skill's `scripts/` directory

## Core Workflows

### Quick Health Check

To perform an immediate system health assessment without logging:

1. Run the performance check script to get current system metrics:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/performance-check.ps1"
   ```

2. Interpret the health score and determine next steps:
   - **Score > 80**: System healthy, provide quick overview
   - **Score 60-80**: Standard diagnostics needed, check GPU temps and top processes
   - **Score < 60**: Deep diagnostics required, start monitoring session

3. If GPU-intensive tasks are involved, check detailed GPU metrics:
   ```powershell
   nvidia-smi --query-gpu=name,temperature.gpu,utilization.gpu,utilization.memory,memory.used,memory.total,power.draw,power.limit --format=csv
   ```

4. Analyze GPU metrics using these thresholds:
   - **Temperature**: <60°C = Excellent, 60-75°C = Good, 75-85°C = Warm, >85°C = Hot (investigate)
   - **Power Draw**: Close to limit indicates power throttling
   - **Utilization**: Low during intensive tasks suggests bottleneck elsewhere

5. Check for memory pressure if crashes are occurring:
   ```powershell
   powershell -Command "Get-Process | Sort-Object WorkingSet -Descending | Select-Object -First 15 Name, @{Name='RAM_MB';Expression={[math]::Round(\$_.WorkingSet/1MB,2)}}, @{Name='CPU_Sec';Expression={\$_.CPU}} | Format-Table -AutoSize"
   ```

6. Look for processes using >2GB RAM, unusual memory growth patterns, or memory compression activity.

### Diagnostic Session (Manual Control)

To monitor system performance during an activity with manual start/stop:

#### Starting a Session

When user requests session start (e.g., `/diag start`, "start monitoring", "begin diagnostics"):

1. Parse session parameters from user request:
   - Session name (short identifier, optional): e.g., "nms", "valorant"
   - Activity description (optional): e.g., "No Man's Sky", "Stress Test"

2. Start the session using the session manager script:
   ```bash
   powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/start-session.ps1" -SessionName "session-name" -Activity "Activity Description"
   ```

3. The script will handle:
   - Checking for existing active sessions (prevents multiple concurrent sessions)
   - Generating timestamped session ID
   - Creating session metadata JSON file
   - Displaying session information

4. Start background monitoring with the Bash tool using `run_in_background: true`:
   ```bash
   powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/monitor-temps-simple.ps1" -Interval 2 -Log
   ```

5. Confirm to user with the session details displayed by start-session.ps1.

#### Checking Session Status

When user requests status (e.g., `/diag status`, "check diagnostic status"):

1. Retrieve session status using the status script:
   ```bash
   powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/get-session-status.ps1"
   ```

2. The script provides:
   - Session ID and activity name
   - Start time and current duration
   - Samples collected so far
   - Current GPU temperature and CPU load
   - Log file location

3. Display the formatted status output to the user.

#### Stopping a Session

When user requests session stop (e.g., `/diag stop`, "stop monitoring", "end the session"):

1. Stop the session using the session manager script:
   ```bash
   powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/stop-session.ps1"
   ```

2. The script will:
   - Locate active session metadata
   - Calculate final duration
   - Move temporary log to permanent location
   - Update session metadata with end time, duration, and sample count
   - Mark session status as "completed"
   - Return session metadata including log file path

3. Kill the background monitoring process using the KillShell tool with the shell_id from when monitoring was started.

4. Analyze the session data using the analysis script:
   ```bash
   powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/analyze-session.ps1" -LogFile "path\to\session.csv"
   ```

5. The analysis provides:
   - Temperature statistics (min/avg/max)
   - GPU utilization patterns
   - VRAM usage analysis
   - Power consumption data
   - CPU load statistics
   - Process tracking (top GPU processes with VRAM usage)
   - Temperature alerts (samples exceeding thresholds)
   - High GPU usage periods

6. Display the analysis results to the user.

7. Optionally generate formatted reports (see Output Generation section).

### Timed Diagnostic Session (Automatic)

To run a diagnostic session that automatically stops and analyzes after a specified duration:

1. Parse the duration from user request (e.g., "Run diagnostics for 30 minutes"):
   - Extract duration in minutes
   - Extract optional session name and activity description

2. Run the timed diagnostic script:
   ```bash
   powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/run-timed-diagnostic.ps1" -DurationMinutes 30 -SessionName "session-name" -Activity "Activity Description"
   ```

3. The script handles the complete workflow:
   - Starts session using start-session.ps1
   - Launches background monitoring
   - Waits for specified duration with progress updates every minute
   - Automatically stops monitoring after duration expires
   - Automatically stops session using stop-session.ps1
   - Automatically analyzes session data using analyze-session.ps1
   - Displays comprehensive results

4. Display the automatic analysis results to the user.

5. Optionally generate formatted reports based on the analysis.

### Crash Investigation

To investigate a recent crash or system instability:

1. Start with a quick health check (see Quick Health Check workflow).

2. Check Windows Event Log for critical errors in the past 2 hours:
   ```powershell
   powershell -Command "Get-WinEvent -FilterHashtable @{LogName='Application','System'; Level=1,2; StartTime=(Get-Date).AddHours(-2)} | Select-Object -First 10 TimeCreated, ProviderName, Id, LevelDisplayName, Message | Format-List"
   ```

3. If crashes are graphics-related, run DirectX diagnostics:
   ```powershell
   dxdiag /t C:\Users\josh\bin\monitoring\dxdiag-report.txt
   ```

4. Check GPU driver performance status:
   ```powershell
   nvidia-smi -q -d PERFORMANCE
   ```

5. If historical session logs exist, review the most recent sessions for the crashing application:
   - Locate CSV files in `C:\Users\josh\bin\monitoring\` matching the activity name
   - Analyze using analyze-session.ps1 to identify crash patterns

6. Look for common crash indicators:
   - Sudden temperature drops (crash during high load)
   - Sudden utilization drops (application termination)
   - VRAM near maximum (memory overflow)
   - Thermal throttling (>85°C sustained)
   - Power limiting (consistently hitting power limit)

7. Generate root cause analysis based on findings:
   - Identify primary issue
   - Assess severity
   - Provide immediate actions
   - Suggest long-term solutions
   - Recommend monitoring plan

## Session Analysis

The analysis process examines session data to identify performance issues and anomalies.

### Running Analysis

To analyze a session log file:

```bash
powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/analyze-session.ps1" -LogFile "path\to\session.csv"
```

The script automatically calculates:

**Temperature Statistics:**
- Minimum, average, and maximum GPU temperature
- Samples exceeding 60°C threshold
- Temperature assessment (Excellent/Normal/Warm/Hot)

**GPU Utilization:**
- Average and peak GPU load percentage
- Periods with >80% utilization (heavy load detection)

**VRAM Usage:**
- Minimum, average, and maximum VRAM in GB
- Percentage of total VRAM capacity
- Memory pressure detection

**Power Consumption:**
- Minimum, average, and maximum power draw
- Percentage of power limit
- Power limiting detection

**CPU Load:**
- Average and maximum CPU load percentage
- High CPU usage detection (>95%)

**Process Tracking:**
- Top GPU processes throughout session
- VRAM usage per process

### Interpreting Results

The analysis script outputs formatted findings. Use these to determine:

**Thermal Status:**
- Normal: All temps <60°C, system operating efficiently
- Warm: Temps 60-75°C, monitor for increases but generally acceptable
- Hot: Temps >75°C, investigate cooling and consider reducing load
- Critical: Temps >85°C, immediate cooling improvements needed

**Memory Status:**
- Good: VRAM <80% capacity, no memory pressure
- High: VRAM 80-90%, monitor for increases, may need setting adjustments
- Critical: VRAM >90%, reduce texture quality/resolution to prevent crashes

**Power Status:**
- Good: Power draw <90% of limit, no limiting occurring
- Near Limit: Power draw 90-95%, occasional limiting possible
- Limiting: Power draw >95%, performance restricted, consider power limit increase

**Performance Issues:**
- Thermal throttling: GPU reducing clocks due to temperature
- Power limiting: GPU hitting power cap, restricting performance
- Memory pressure: VRAM near capacity, may cause instability
- CPU bottleneck: CPU maxed while GPU underutilized

## Output Generation

After analyzing session data, generate formatted reports for documentation and review.

### Obsidian Report

To create a comprehensive Markdown report in the Obsidian vault:

1. Verify Obsidian vault path exists at `C:\Users\josh\Documents\Mine`.

2. Create the output directory if needed:
   ```powershell
   $vaultPath = "C:\Users\josh\Documents\Mine"
   $folder = "Gaming Diagnostics"
   $fullPath = Join-Path $vaultPath $folder
   if (-not (Test-Path $fullPath)) {
       New-Item -ItemType Directory -Path $fullPath -Force | Out-Null
   }
   ```

3. Generate YAML frontmatter from analysis results:
   - Extract session metadata (ID, date, activity, duration)
   - Add status and temperature metrics
   - Create searchable tags (diagnostics, gaming, activity-name)
   - Format timestamp

4. Build report sections:
   - **Header**: Session identification and status badge
   - **Executive Summary**: Outcome assessment and key metrics
   - **Performance Metrics Table**: Organized statistics with status indicators
   - **Detailed Findings**: Categorized by severity (critical/warning/info)
   - **Anomalies**: Temperature spikes, power limiting, throttling detection
   - **Recommendations**: Prioritized action items
   - **Related Links**: Obsidian links to baseline and previous sessions
   - **Raw Data**: File references for deeper investigation

5. Use status emojis for visual clarity:
   - ✅ Normal/Good status
   - ⚠️ Warning/High usage
   - ❌ Critical issues
   - 🔥 Thermal problems
   - 🔴 High priority
   - 🟡 Medium priority
   - 🟢 Low priority

6. Write the complete Markdown file:
   ```powershell
   $filename = "$sessionId.md"
   $outputFile = Join-Path $fullPath $filename
   $report | Out-File -FilePath $outputFile -Encoding UTF8
   ```

7. Confirm to user with file location and tags for Obsidian search.

**Report Features:**
- YAML frontmatter enables Dataview queries in Obsidian
- Internal links create knowledge graph connections
- Tables provide quick metric overview
- Color-coded findings for severity assessment
- Mobile-friendly Markdown formatting
- Historical session references for trend analysis

### Email Report

To send an HTML-formatted diagnostic report via email:

1. Load email configuration from `C:\Users\josh\.claude\config\email-config.json`:
   - Check if email output is enabled
   - Verify SMTP settings present
   - Confirm recipient address configured

2. If email is disabled or not configured, inform user and skip email generation.

3. Generate email subject with status indicator:
   - Format: "Diagnostic Report: [Activity] - [Status]"
   - Include emoji status: ✅ Normal, ❌ Crash Detected, ⚠️ Abnormal End

4. Build HTML email body with inline CSS:
   - **Styled header** with gradient background and status badge
   - **Summary box** with session metadata
   - **Large metric cards** for key stats (temp, GPU load, VRAM, power)
   - **Detailed performance table** with all metrics
   - **Styled findings** with severity color coding (red/yellow/blue borders)
   - **Recommendations** with priority indicators
   - **Responsive CSS** for mobile compatibility

5. Create and send email using .NET SMTP client:
   ```powershell
   $message = New-Object System.Net.Mail.MailMessage
   $message.From = $config.from_email
   $message.To.Add($config.to_email)
   $message.Subject = $subject
   $message.Body = $htmlBody
   $message.IsBodyHtml = $true

   $smtp = New-Object System.Net.Mail.SmtpClient($config.smtp_host, $config.smtp_port)
   $smtp.EnableSsl = $config.use_tls
   $smtp.Credentials = Import-Clixml "C:\Users\josh\.claude\config\email-credentials.xml"
   $smtp.Send($message)
   ```

6. Optionally attach CSV log file if `include_attachments` is enabled in config.

7. Handle errors gracefully:
   - Display specific error message if send fails
   - Suggest configuration check if credentials missing
   - Continue with session workflow even if email fails

8. Confirm to user with recipient address and attachment status.

**Email Configuration:**

To configure email reporting (first-time setup):

```powershell
# Create config file
$config = @{
    enabled = $true
    smtp_host = "smtp.gmail.com"
    smtp_port = 587
    use_tls = $true
    from_email = "claudeconvos@eusd.org"
    to_email = "josh.stephens@gmail.com"
    include_attachments = $false
} | ConvertTo-Json

$configDir = "C:\Users\josh\.claude\config"
if (-not (Test-Path $configDir)) {
    New-Item -ItemType Directory -Path $configDir -Force | Out-Null
}

$config | Out-File "$configDir\email-config.json"

# Store credentials securely (use Gmail App Password, not regular password)
$credential = Get-Credential -Message "Enter email credentials"
$credential | Export-Clixml "$configDir\email-credentials.xml"
```

**Gmail Setup:**
1. Enable 2-Factor Authentication on Google account
2. Generate App Password at https://myaccount.google.com/apppasswords
3. Use App Password (not regular password) when prompted for credentials

## Data Management

### Session Storage

Session metadata is stored in: `C:\Users\josh\.claude\sessions\`

Each session creates a JSON file with:
- Session ID (activity-date-time format)
- Activity description
- Start and end timestamps
- Duration in minutes
- Log file path
- Baseline file reference
- Status (active/completed)
- Background monitoring shell ID
- Sample count
- Outcome (normal/crash_detected/abnormal_termination)

### Log Files

CSV log files are stored in: `C:\Users\josh\bin\monitoring\`

**Log Format:**
```
Timestamp,GPU_Temp_C,GPU_Util_%,GPU_Mem_Util_%,VRAM_Used_MB,VRAM_Total_MB,Power_W,Power_Limit_W,CPU_Load_%,Top_GPU_Process,Process_VRAM_MB
2025-10-26 12:00:00,35,0,35,865,12282,19.4,200,1,None,0
2025-10-26 12:00:02,45,45,50,4500,12282,95.5,200,35,Game.exe,4500
```

**Special Files:**
- `baseline-idle.csv`: System idle baseline for comparison (keep permanently)
- `temp-log.csv`: Active session temporary log (renamed on session stop)
- `[session-id].csv`: Completed session logs (preserved for historical analysis)

### Data Cleanup

To normalize data and archive incompatible CSV files:

```bash
powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/cleanup-old-data.ps1"
```

The cleanup script:
- Validates CSV headers against expected format
- Moves incompatible files to `archive/` subdirectory
- Preserves `baseline-idle.csv` as reference
- Removes temporary log files
- Reports cleanup summary (kept/archived counts)

Run cleanup when:
- CSV format changes (new columns added)
- Starting fresh after major updates
- Troubleshooting analysis errors

## Error Handling

### No Active Session

If user requests `/diag stop` or `/diag status` with no active session:

Display message:
```
⚠️ No active diagnostic session found.

Start a new session with: /diag start
```

### Session Already Running

If user requests `/diag start` while session is active:

Display message:
```
⚠️ Diagnostic session already running!

Current session: [session-id] (running for [duration] minutes)

Options:
• /diag status - Check current session
• /diag stop - End current session first
```

### Monitoring Script Failure

If background monitoring fails to start:

Display message:
```
❌ Failed to start monitoring

Troubleshooting:
1. Check if nvidia-smi is available: nvidia-smi
2. Verify scripts exist at expected location
3. Test manually: powershell -ExecutionPolicy Bypass -File "<skill_path>/scripts/monitor-temps-simple.ps1"
```

### Analysis Errors

If analyze-session.ps1 fails (empty file, wrong encoding, missing columns):

1. Check if log file exists and has data:
   ```powershell
   Test-Path "log-file-path"
   Get-Content "log-file-path" -First 5
   ```

2. Verify CSV header matches expected format:
   ```
   Timestamp,GPU_Temp_C,GPU_Util_%,GPU_Mem_Util_%,VRAM_Used_MB,VRAM_Total_MB,Power_W,Power_Limit_W,CPU_Load_%,Top_GPU_Process,Process_VRAM_MB
   ```

3. If format is wrong, suggest running cleanup-old-data.ps1 to archive incompatible files.

4. If file is empty, check if monitoring actually ran and collected samples.

### Email Send Failures

If email report fails to send:

1. Verify email configuration exists at `C:\Users\josh\.claude\config\email-config.json`.

2. Check credentials are stored at `C:\Users\josh\.claude\config\email-credentials.xml`.

3. Confirm SMTP settings:
   - Port 587 with TLS is standard
   - Check firewall not blocking
   - Verify email credentials current

4. For Gmail authentication issues:
   - Ensure 2FA enabled
   - Generate new App Password
   - Re-run credential storage

5. Display specific error message and suggest configuration check, but continue with rest of workflow.

## Diagnostic Patterns and Recommendations

### Game Crashes Despite Good Idle Stats

**Pattern**: Low temperatures at idle, crashes during gameplay

**Check**:
- GPU temperatures under load (run session during gaming)
- VRAM usage approaching maximum
- Driver version and Windows updates
- Event log for application errors

**Common Causes**:
- Thermal throttling under sustained load
- VRAM overflow (texture quality too high)
- Outdated or corrupt graphics drivers
- DirectX issues

**Recommendations**:
1. Start diagnostic session before gaming
2. Monitor for temperature spikes >85°C
3. Check VRAM staying below 90% capacity
4. Update GPU drivers if outdated
5. Verify game files integrity
6. Lower texture quality if VRAM critical

### Memory-Related Crashes

**Pattern**: Crashes after extended play, memory warnings in event log

**Check**:
- Process memory growth over time
- System memory compression activity
- Page file size and usage
- Memory usage approaching capacity

**Common Causes**:
- Application memory leaks
- Insufficient system RAM
- Page file too small or disabled
- Background processes consuming RAM

**Recommendations**:
1. Run extended timed diagnostic (60+ minutes)
2. Monitor process VRAM growth
3. Close unnecessary background applications
4. Increase page file size if needed
5. Consider RAM upgrade if consistently maxed
6. Check for software updates addressing memory leaks

### GPU Throttling

**Pattern**: FPS drops during gameplay, temperature spikes

**Check**:
- Power draw approaching limit
- Sustained temperatures >85°C
- GPU clock speeds reducing under load
- Case airflow and fan operation

**Common Causes**:
- Insufficient PSU capacity
- Poor case cooling/airflow
- Power limit set too low
- Thermal paste degradation
- Dust buildup on heatsink

**Recommendations**:
1. Check power draw percentage of limit
2. Increase case fan speeds
3. Clean GPU heatsink and fans
4. Consider increasing power limit (if safe)
5. Verify PSU wattage adequate for system
6. Reapply thermal paste if GPU is old
7. Improve case airflow (add fans, manage cables)

### Driver/DirectX Issues

**Pattern**: Crashes with error codes, "Display driver stopped responding"

**Check**:
- Windows Event Log for driver errors
- DirectX diagnostic results
- Graphics driver version
- Recent Windows updates

**Common Causes**:
- Corrupted graphics drivers
- DirectX compatibility issues
- Windows updates breaking drivers
- Overclocking instability

**Recommendations**:
1. Run dxdiag diagnostics
2. Perform clean driver reinstall (DDU recommended)
3. Roll back recent Windows updates if issues started after update
4. Reset GPU to stock clocks if overclocked
5. Verify DirectX runtime installation
6. Check game developer forums for known issues

## Common Issue Detection Thresholds

Use these thresholds when analyzing metrics:

**Temperature:**
- Normal: <75°C
- Warm: 75-85°C (monitor but usually acceptable)
- Hot: >85°C (investigate cooling)
- Critical: >90°C (immediate action required)

**VRAM:**
- Good: <80% capacity
- High: 80-90% (monitor, may need adjustments)
- Critical: >90% (reduce settings to prevent crashes)

**Power:**
- Good: <90% of limit
- Near Limit: 90-95% (occasional limiting possible)
- Limiting: >95% (performance restricted)

**GPU Utilization:**
- Light Load: <30%
- Moderate: 30-70%
- Heavy: 70-90%
- Maximum: >90%

**CPU Load:**
- Normal: <80%
- High: 80-95%
- Maxed: >95% (possible bottleneck)

## Bundled Scripts

The skill includes these PowerShell scripts in the `scripts/` directory:

- **performance-check.ps1**: Quick system health check with overall score
- **monitor-temps-simple.ps1**: Real-time monitoring with CSV logging and process tracking
- **start-session.ps1**: Initialize diagnostic session with metadata creation
- **stop-session.ps1**: End session and finalize log files
- **get-session-status.ps1**: Display current session information
- **analyze-session.ps1**: Statistical analysis of session data with anomaly detection
- **run-timed-diagnostic.ps1**: Automated timed diagnostic with auto-stop and auto-analysis
- **cleanup-old-data.ps1**: Archive incompatible CSV files and normalize data structure

All scripts handle errors gracefully and provide formatted output for user display.

## Notes

- Only one diagnostic session can be active at a time
- Session metadata persists for historical reference and trend analysis
- Background monitoring runs independently until stopped or duration expires
- All logs are timestamped and preserved for comparison
- Baseline comparison is automatic when baseline-idle.csv exists
- Process tracking identifies which applications use GPU resources
- CSV files use UTF-16 encoding (PowerShell default with Out-File)
- Analysis scripts handle encoding automatically
- Temperature thresholds are conservative (NVIDIA GPUs typically safe to 95°C, but 85°C threshold provides safety margin)
- Keep historical logs to identify patterns and track improvements over time
- Email forwarding configured: claudeconvos@eusd.org → josh.stephens@gmail.com

## Best Practices

1. **Establish Baseline**: Run a 5-minute idle session to create baseline-idle.csv before diagnosing issues
2. **Pre-Activity Monitoring**: Start session BEFORE launching game/application to capture startup behavior
3. **Adequate Duration**: Run sessions at least 15-30 minutes to identify sustained load issues
4. **Regular Cleanup**: Archive old incompatible logs periodically to maintain clean data
5. **Historical Comparison**: Compare sessions over time to identify degradation or improvements
6. **Report Generation**: Generate Obsidian reports for important sessions to build knowledge base
7. **Temperature Monitoring**: If temperatures regularly exceed 75°C, investigate cooling improvements
8. **VRAM Awareness**: Keep VRAM usage below 85% for stability (adjust texture quality in games)
