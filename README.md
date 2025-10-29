# Windows System Diagnostics for Claude Code

> Comprehensive real-time system monitoring, crash analysis, and automated reporting for Windows gaming and performance troubleshooting.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Claude Code](https://img.shields.io/badge/Claude%20Code-Skill-blue)](https://claude.ai/claude-code)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%2F11-blue)](https://www.microsoft.com/windows)

## 🎮 Perfect For

- **Gaming Diagnostics** - Track GPU temps, find crash causes in games like No Man's Sky, Cyberpunk, etc.
- **Performance Monitoring** - Real-time system metrics during stress tests or heavy workloads
- **Troubleshooting** - Identify thermal throttling, power limiting, memory pressure
- **Baseline Tracking** - Compare current performance against idle baseline

## ✨ Features

### 🖥️ Real-Time Monitoring
- **GPU Metrics**: Temperature, utilization, VRAM usage, power draw, clock speeds
- **CPU Metrics**: Load percentage, process distribution
- **System Memory**: RAM usage, pressure detection
- **Background Logging**: Runs independently, won't interfere with gaming

### 🔍 Intelligent Analysis
- **Crash Detection**: Pattern recognition for sudden terminations
- **Anomaly Detection**: Thermal spikes, power limiting, throttling events
- **Baseline Comparison**: See how gaming performance differs from idle
- **Automated Recommendations**: Actionable advice based on findings

### 📊 Multi-Format Reporting
- **Obsidian Integration**: Beautiful Markdown reports with YAML frontmatter, tables, and auto-linking
- **HTML Email**: Professional responsive reports sent to your inbox
- **Historical Tracking**: Compare sessions over time

### ⚡ Session Management
- **Simple Commands**: `/diag start`, `/diag stop`, `/diag status`
- **Automatic Analysis**: Just stop the session, reports generate automatically
- **Metadata Tracking**: Full session history with timestamps

## 🚀 Quick Start

### Installation

```powershell
# 1. Clone the repository
git clone https://github.com/jstephens/claude-skill-windows-diagnostics.git
cd claude-skill-windows-diagnostics

# 2. Run the installer
.\installer\install.ps1

# 3. (Optional) Configure email notifications
# Follow prompts to set up SMTP for email reports
```

### Basic Usage

```bash
# Start monitoring before launching your game
/diag start nms "No Man's Sky"

# ... play your game ...

# Stop and get comprehensive reports
/diag stop
```

That's it! You'll get:
- Detailed Markdown report in your Obsidian vault
- HTML email summary (if configured)
- Actionable recommendations

## 📖 Usage Examples

### Gaming Session Monitoring

```bash
# Start session
/diag start valorant "Valorant Ranked Match"

# Check status while playing
/diag status

# Stop after game
/diag stop
```

**Output:**
- `Gaming Diagnostics/valorant-20251020-180000.md` in Obsidian
- Email with performance summary
- Recommendations if issues found

### Stress Testing

```bash
/diag start stress "GPU Burn-In Test"
# Run your stress test (FurMark, etc.)
/diag stop
```

### Crash Investigation

```bash
# Start before launching problematic game
/diag start nms-crash "No Man's Sky - Crash Test"

# Play until crash occurs
# Session automatically stops on crash

# View analysis
/diag stop  # If not auto-stopped
```

The analysis will show:
- What happened in the last 60 seconds
- Temperature patterns before crash
- Power/VRAM status
- Likely cause determination

## 📋 What Gets Analyzed

### Temperature Analysis
- ✅ **Max/Avg GPU Temp** with status (Excellent/Normal/Warm/Hot)
- ✅ **Thermal Spikes** detection (>15°C/min increases)
- ✅ **Throttling Detection** when temps exceed 85°C
- ✅ **Cooling Recommendations** based on patterns

### Performance Metrics
- ✅ **GPU Utilization** patterns and bottleneck detection
- ✅ **VRAM Usage** with memory pressure warnings
- ✅ **Power Draw** and power limiting detection
- ✅ **CPU Load** correlation with GPU performance

### Crash Detection
- ✅ **Pattern Recognition** for sudden terminations
- ✅ **Last Minute Analysis** of metrics before crash
- ✅ **Event Log Correlation** with Windows errors
- ✅ **Root Cause Assessment** with confidence levels

## 📊 Sample Report

### Obsidian Report Preview

```markdown
---
tags: [diagnostics, gaming, pc-monitoring, no-mans-sky]
session_id: nms-20251020-180000
status: normal
max_temp: 78C
---

# Gaming Session: No Man's Sky

**Duration:** 90 minutes | **Status:** ✅ Normal

## Executive Summary
Session completed normally with no significant issues detected.

**Key Metrics:**
- Max GPU Temp: 78°C (Normal)
- Avg GPU Load: 85%
- Peak VRAM: 10.5GB / 12.3GB (85%)

## Performance Metrics
| Metric | Maximum | Average | Status |
|--------|---------|---------|--------|
| GPU Temperature | 78°C | 72°C | ✅ Good |
| VRAM Usage | 10.5GB | 9.2GB | ⚠️ High |
| Power Draw | 185W | 165W | ✅ Good |

## Recommendations
1. **[memory]** Monitor VRAM usage - consider lowering texture quality
2. **[general]** System operating normally
```

## ⚙️ Configuration

### Obsidian Integration

Default vault path: `C:\Users\{username}\Documents\Mine`
Reports folder: `Gaming Diagnostics/`

To change vault location:
```powershell
# Edit: C:\Users\{username}\.claude\config\diagnostic-prefs.json
{
  "obsidian": {
    "vault_path": "Your\\Custom\\Path",
    "folder": "Custom Folder Name"
  }
}
```

### Email Notifications

One-time setup:

```powershell
# 1. Create config file
@{
    enabled = $true
    smtp_host = "smtp.gmail.com"
    smtp_port = 587
    use_tls = $true
    from_email = "your-email@gmail.com"
    to_email = "recipient@email.com"
    include_attachments = $false
} | ConvertTo-Json | Out-File "$env:USERPROFILE\.claude\config\email-config.json"

# 2. For Gmail: Use App Password (not regular password)
# Generate at: https://myaccount.google.com/apppasswords

# 3. Store credentials securely
Get-Credential | Export-Clixml "$env:USERPROFILE\.claude\config\email-credentials.xml"
```

## 🔧 Requirements

### Minimum Requirements
- **OS**: Windows 10 or Windows 11
- **GPU**: NVIDIA GPU with driver installed (for nvidia-smi)
- **PowerShell**: 5.1 or higher (included in Windows)
- **Claude Code**: Latest version

### Optional
- **Obsidian**: For enhanced Markdown report viewing
- **Email Account**: Gmail or SMTP-compatible email for reports

## 📁 Files & Structure

```
claude-skill-windows-diagnostics/
├── skills/                      # Claude Code skill definitions
│   ├── diagnostic-session.md   # Session management
│   ├── diagnostic-analysis.md  # Analysis engine
│   ├── output-obsidian.md      # Obsidian reports
│   ├── output-email.md         # Email reports
│   └── windows-diagnostics.md  # Base diagnostics
├── scripts/                     # PowerShell monitoring scripts
│   ├── monitor-temps-simple.ps1
│   └── performance-check.ps1
├── installer/                   # Installation automation
│   ├── install.ps1
│   └── uninstall.ps1
├── docs/                        # Extended documentation
└── examples/                    # Sample reports
```

## 🎯 Roadmap

### v1.1 (Planned)
- [ ] Telegram bot notifications
- [ ] Discord webhook integration
- [ ] Graphical charts in reports
- [ ] Custom alert thresholds
- [ ] AMD GPU support (via alternative tools)

### v1.2 (Future)
- [ ] Web dashboard for historical trends
- [ ] Automatic driver update detection
- [ ] Game-specific performance profiles
- [ ] Multi-GPU support

## 🤝 Contributing

Contributions welcome! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for:
- Code of Conduct
- Development setup
- Pull request process
- Coding standards

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Built for the [Claude Code](https://claude.ai/claude-code) community
- Inspired by common gaming troubleshooting needs
- Uses NVIDIA's nvidia-smi for GPU monitoring

## 📞 Support

- **Issues**: [GitHub Issues](https://github.com/jstephens/claude-skill-windows-diagnostics/issues)
- **Discussions**: [GitHub Discussions](https://github.com/jstephens/claude-skill-windows-diagnostics/discussions)
- **Email**: josh.stephens@gmail.com

## ⭐ Show Your Support

If this skill helps you troubleshoot crashes or monitor your system, give it a star! ⭐

---

**Made with ❤️ for the Claude Code community**
