#!/bin/bash
#
# Task Runner Installer for CachyOS / Arch Linux
# Auto-generated - do not edit manually
#
# Usage:
#   ./install.sh          # Install
#   ./install.sh remove   # Uninstall
#

set -e

APP_NAME="task-runner"
APP_DIR="$HOME/.local/share/$APP_NAME"
CONFIG_DIR="$HOME/.config/$APP_NAME"
DESKTOP_FILE="$HOME/.local/share/applications/$APP_NAME.desktop"
AUTOSTART_FILE="$HOME/.config/autostart/$APP_NAME.desktop"
ICON_DIR="$HOME/.local/share/icons/hicolor/scalable/apps"
ICON_FILE="$ICON_DIR/$APP_NAME.svg"
SYSTEMD_DIR="$HOME/.config/systemd/user"
SERVICE_FILE="$SYSTEMD_DIR/$APP_NAME.service"

# File manager integration paths
DOLPHIN_SERVICE_DIR="$HOME/.local/share/kio/servicemenus"
DOLPHIN_SERVICE_FILE="$DOLPHIN_SERVICE_DIR/$APP_NAME.desktop"
NAUTILUS_SCRIPT_DIR="$HOME/.local/share/nautilus/scripts"
NAUTILUS_SCRIPT_FILE="$NAUTILUS_SCRIPT_DIR/Run with Agent"
NEMO_ACTION_DIR="$HOME/.local/share/nemo/actions"
NEMO_ACTION_FILE="$NEMO_ACTION_DIR/$APP_NAME.nemo_action"
THUNAR_UCA_FILE="$HOME/.config/Thunar/uca.xml"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

print_banner() {
    echo -e "${CYAN}"
    echo "╔═══════════════════════════════════════╗"
    echo "║       ⚡ Task Runner Installer        ║"
    echo "║            Version: 1.0.0               ║"
    echo "╚═══════════════════════════════════════╝"
    echo -e "${NC}"
}

log_info() { echo -e "${GREEN}[✓]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[!]${NC} $1"; }
log_error() { echo -e "${RED}[✗]${NC} $1"; }
log_step() { echo -e "${CYAN}[→]${NC} $1"; }

# =============================================================================
# Uninstall
# =============================================================================
uninstall() {
    print_banner
    echo -e "${YELLOW}Uninstalling Task Runner...${NC}\n"

    if systemctl --user is-active --quiet "$APP_NAME.service" 2>/dev/null; then
        log_step "Stopping systemd service..."
        systemctl --user stop "$APP_NAME.service"
    fi

    if systemctl --user is-enabled --quiet "$APP_NAME.service" 2>/dev/null; then
        log_step "Disabling systemd service..."
        systemctl --user disable "$APP_NAME.service"
    fi

    [ -d "$APP_DIR" ] && rm -rf "$APP_DIR" && log_info "Removed $APP_DIR"
    [ -f "$DESKTOP_FILE" ] && rm "$DESKTOP_FILE" && log_info "Removed desktop entry"
    [ -f "$AUTOSTART_FILE" ] && rm "$AUTOSTART_FILE" && log_info "Removed autostart entry"
    [ -f "$ICON_FILE" ] && rm "$ICON_FILE" && log_info "Removed icon"
    [ -f "$SERVICE_FILE" ] && rm "$SERVICE_FILE" && log_info "Removed systemd service"

    # Remove file manager integrations
    [ -f "$DOLPHIN_SERVICE_FILE" ] && rm "$DOLPHIN_SERVICE_FILE" && log_info "Removed Dolphin service menu"
    [ -f "$APP_DIR/run-agent.sh" ] && rm "$APP_DIR/run-agent.sh"
    [ -f "$NAUTILUS_SCRIPT_FILE" ] && rm "$NAUTILUS_SCRIPT_FILE" && log_info "Removed Nautilus script"
    [ -f "$NEMO_ACTION_FILE" ] && rm "$NEMO_ACTION_FILE" && log_info "Removed Nemo action"

    if [ -d "$CONFIG_DIR" ]; then
        echo ""
        read -p "Remove config and logs ($CONFIG_DIR)? [y/N] " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            rm -rf "$CONFIG_DIR"
            log_info "Removed config directory"
        else
            log_warn "Kept config directory"
        fi
    fi

    update-desktop-database "$HOME/.local/share/applications/" 2>/dev/null || true
    systemctl --user daemon-reload 2>/dev/null || true

    echo ""
    log_info "Task Runner uninstalled successfully!"
    exit 0
}

# =============================================================================
# Install
# =============================================================================
install() {
    print_banner

    if [ -f "$APP_DIR/task_runner.py" ]; then
        # Get old version if possible
        OLD_VERSION=$(grep -oP '__version__\s*=\s*"\K[^"]+' "$APP_DIR/task_runner.py" 2>/dev/null || echo "unknown")
        log_warn "Task Runner $OLD_VERSION is already installed"
        echo ""
        echo "  1) Upgrade (keep config & tasks)"
        echo "  2) Fresh install (remove everything)"
        echo "  3) Cancel"
        echo ""
        read -p "Choose [1/2/3]: " -n 1 -r upgrade_choice
        echo ""

        case $upgrade_choice in
            1)
                log_step "Upgrading installation..."
                # Stop running instance if using systemd
                if systemctl --user is-active --quiet "$APP_NAME.service" 2>/dev/null; then
                    log_step "Stopping running service..."
                    systemctl --user stop "$APP_NAME.service"
                fi
                # Remove old app files but keep config
                rm -f "$APP_DIR/task_runner.py"
                rm -f "$ICON_FILE"
                rm -f "$DESKTOP_FILE"
                ;;
            2)
                log_step "Removing old installation..."
                # Full uninstall but continue to install
                if systemctl --user is-active --quiet "$APP_NAME.service" 2>/dev/null; then
                    systemctl --user stop "$APP_NAME.service"
                fi
                if systemctl --user is-enabled --quiet "$APP_NAME.service" 2>/dev/null; then
                    systemctl --user disable "$APP_NAME.service"
                fi
                rm -rf "$APP_DIR"
                rm -f "$DESKTOP_FILE"
                rm -f "$AUTOSTART_FILE"
                rm -f "$ICON_FILE"
                rm -f "$SERVICE_FILE"
                rm -rf "$CONFIG_DIR"
                ;;
            *)
                log_info "Installation cancelled"
                exit 0
                ;;
        esac
    fi

    log_step "Checking dependencies..."

    MISSING_DEPS=()

    if ! pacman -Qi python-pyqt6 &>/dev/null; then
        MISSING_DEPS+=("python-pyqt6")
    fi

    if ! pacman -Qi python-psutil &>/dev/null; then
        MISSING_DEPS+=("python-psutil")
    fi

    if [ ${#MISSING_DEPS[@]} -gt 0 ]; then
        log_warn "Missing packages: ${MISSING_DEPS[*]}"
        read -p "Install them now? [Y/n] " -n 1 -r
        echo ""
        if [[ ! $REPLY =~ ^[Nn]$ ]]; then
            log_step "Installing dependencies..."
            sudo pacman -S --needed "${MISSING_DEPS[@]}"
        else
            log_error "Cannot continue without dependencies"
            exit 1
        fi
    else
        log_info "All dependencies satisfied"
    fi

    log_step "Creating directories..."
    mkdir -p "$APP_DIR"
    mkdir -p "$HOME/.local/share/applications"
    mkdir -p "$ICON_DIR"
    mkdir -p "$HOME/.config/autostart"
    log_info "Directories created"

    log_step "Installing application..."
    write_main_app
    chmod +x "$APP_DIR/task_runner.py"
    log_info "Application installed to $APP_DIR"

    log_step "Creating icon..."
    write_icon
    log_info "Icon created"

    log_step "Creating desktop entry..."
    write_desktop_entry
    log_info "Desktop entry created"

    log_step "Updating desktop database..."
    update-desktop-database "$HOME/.local/share/applications/" 2>/dev/null || true
    gtk-update-icon-cache -f "$HOME/.local/share/icons/hicolor/" 2>/dev/null || true
    log_info "Caches updated"

    # Only ask about autostart if not already configured
    if [ ! -f "$AUTOSTART_FILE" ] && [ ! -f "$SERVICE_FILE" ]; then
        echo ""
        echo -e "${CYAN}Autostart Configuration${NC}"
        echo "  1) Desktop autostart (recommended)"
        echo "  2) Systemd user service"
        echo "  3) No autostart"
        echo ""
        read -p "Choose [1/2/3]: " -n 1 -r autostart_choice
        echo ""

        case $autostart_choice in
            1)
                cp "$DESKTOP_FILE" "$AUTOSTART_FILE"
                log_info "Desktop autostart enabled"
                ;;
            2)
                setup_systemd_service
                log_info "Systemd service enabled"
                ;;
            *)
                log_warn "No autostart configured"
                ;;
        esac
    else
        log_info "Keeping existing autostart configuration"
    fi

    # File manager integration
    setup_file_manager_integration

    echo ""
    echo -e "${GREEN}════════════════════════════════════════${NC}"
    echo -e "${GREEN}  ✓ Task Runner installed successfully! ${NC}"
    echo -e "${GREEN}════════════════════════════════════════${NC}"
    echo ""
    echo "  Version: $(grep -oP '__version__\s*=\s*"\K[^"]+' "$APP_DIR/task_runner.py" 2>/dev/null || echo "unknown")"
    echo "  App:     $APP_DIR/task_runner.py"
    echo "  Config:  $CONFIG_DIR/"
    echo "  Logs:    $CONFIG_DIR/logs/"
    echo ""

    read -p "Launch Task Runner now? [Y/n] " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Nn]$ ]]; then
        # If systemd service exists and was enabled, restart it
        if [ -f "$SERVICE_FILE" ]; then
            systemctl --user restart "$APP_NAME.service"
            log_info "Task Runner service restarted!"
        else
            nohup python "$APP_DIR/task_runner.py" &>/dev/null &
            disown
            log_info "Task Runner started!"
        fi
    fi
}

setup_systemd_service() {
    mkdir -p "$SYSTEMD_DIR"
    cat > "$SERVICE_FILE" << EOF
[Unit]
Description=Task Runner - Background Task Manager
After=graphical-session.target
PartOf=graphical-session.target

[Service]
Type=simple
ExecStart=/usr/bin/python $APP_DIR/task_runner.py
Restart=on-failure
RestartSec=5
Environment=DISPLAY=:0

[Install]
WantedBy=default.target
EOF

    systemctl --user daemon-reload
    systemctl --user enable "$APP_NAME.service"
    systemctl --user start "$APP_NAME.service"
}

setup_file_manager_integration() {
    echo ""
    echo -e "${CYAN}File Manager Integration${NC}"
    echo "  Add 'Run with Agent' to right-click context menu?"
    echo ""

    # Detect available file managers
    DETECTED_FMS=""
    command -v dolphin &>/dev/null && DETECTED_FMS+=" Dolphin"
    command -v nautilus &>/dev/null && DETECTED_FMS+=" Nautilus"
    command -v nemo &>/dev/null && DETECTED_FMS+=" Nemo"
    command -v thunar &>/dev/null && DETECTED_FMS+=" Thunar"
    command -v pcmanfm &>/dev/null && DETECTED_FMS+=" PCManFM"

    if [ -z "$DETECTED_FMS" ]; then
        log_warn "No supported file managers detected"
        return
    fi

    echo "  Detected:$DETECTED_FMS"
    echo ""
    read -p "Install file manager integration? [Y/n] " -n 1 -r
    echo ""

    if [[ $REPLY =~ ^[Nn]$ ]]; then
        log_warn "Skipped file manager integration"
        return
    fi

    # Install for each detected file manager
    if command -v dolphin &>/dev/null; then
        install_dolphin_service
    fi

    if command -v nautilus &>/dev/null; then
        install_nautilus_script
    fi

    if command -v nemo &>/dev/null; then
        install_nemo_action
    fi

    # Thunar requires more complex XML editing, skip for now
    # PCManFM doesn't have a standard action mechanism
}

install_dolphin_service() {
    mkdir -p "$DOLPHIN_SERVICE_DIR"

    # Find python path
    PYTHON_PATH=$(which python3 2>/dev/null || which python 2>/dev/null || echo "/usr/bin/python")

    # Create a launcher script (avoids "not authorized" issues)
    LAUNCHER_SCRIPT="$APP_DIR/run-agent.sh"
    cat > "$LAUNCHER_SCRIPT" << EOF
#!/bin/bash
exec $PYTHON_PATH "$APP_DIR/task_runner.py" --agent-dir "\$1"
EOF
    chmod +x "$LAUNCHER_SCRIPT"

    cat > "$DOLPHIN_SERVICE_FILE" << EOF
[Desktop Entry]
Type=Service
ServiceTypes=KonqPopupMenu/Plugin
MimeType=inode/directory;
Actions=runWithAgent;
Icon=task-runner
X-KDE-ServiceTypes=KonqPopupMenu/Plugin
X-KDE-Priority=TopLevel
X-KDE-StartupNotify=false

[Desktop Action runWithAgent]
Name=Run with Agent
Icon=utilities-terminal
Exec=$LAUNCHER_SCRIPT %f
EOF
    chmod +x "$DOLPHIN_SERVICE_FILE"
    log_info "Installed Dolphin service menu"
}

install_nautilus_script() {
    mkdir -p "$NAUTILUS_SCRIPT_DIR"
    cat > "$NAUTILUS_SCRIPT_FILE" << 'EOF'
#!/bin/bash
# Nautilus script to run Task Runner agent on selected directory
DIR="$NAUTILUS_SCRIPT_SELECTED_FILE_PATHS"
if [ -z "$DIR" ]; then
    DIR="$NAUTILUS_SCRIPT_CURRENT_URI"
    DIR="${DIR#file://}"
fi
EOF
    echo "python \"$APP_DIR/task_runner.py\" --agent-dir \"\$DIR\"" >> "$NAUTILUS_SCRIPT_FILE"
    chmod +x "$NAUTILUS_SCRIPT_FILE"
    log_info "Installed Nautilus script"
}

install_nemo_action() {
    mkdir -p "$NEMO_ACTION_DIR"
    cat > "$NEMO_ACTION_FILE" << EOF
[Nemo Action]
Name=Run with Agent
Comment=Start an AI agent in this directory
Exec=python $APP_DIR/task_runner.py --agent-dir %F
Icon-Name=task-runner
Selection=any
Extensions=dir;
EOF
    log_info "Installed Nemo action"
}


write_main_app() {
    cat > "$APP_DIR/task_runner.py" << 'PYTHON_EOF'
#!/usr/bin/env python3
"""
Background Task Runner - System Tray Task Manager for Linux/Wayland
Run and manage background commands with real-time log output.

Dependencies:
    pip install PyQt6 psutil

Usage:
    python task_runner.py          # Normal mode
    python task_runner.py --debug  # Debug mode (verbose logging)
"""

__version__ = "1.0.0"
__author__ = "Task Runner Project"

import sys
import os
import json
import signal
import argparse
import traceback
import subprocess
import pty
import select
import fcntl
import struct
import termios
import shlex
import shutil
from pathlib import Path
from datetime import datetime
from dataclasses import dataclass, field, asdict, fields
from typing import Optional
from enum import Enum
from collections import deque

# =============================================================================
# Debug / Logging Setup
# =============================================================================

DEBUG = False

def debug_log(msg: str):
    """Print debug message if debug mode is enabled."""
    if DEBUG:
        timestamp = datetime.now().strftime("%H:%M:%S.%f")[:-3]
        print(f"[DEBUG {timestamp}] {msg}", file=sys.stderr)

def check_environment():
    """Check and print environment info for debugging."""
    print("=" * 50)
    print("Task Runner Debug Info")
    print("=" * 50)
    print(f"Version:     {__version__}")
    print(f"Python:      {sys.version}")
    print(f"Platform:    {sys.platform}")
    print(f"CWD:         {os.getcwd()}")
    print(f"HOME:        {Path.home()}")
    print(f"DISPLAY:     {os.environ.get('DISPLAY', 'not set')}")
    print(f"WAYLAND:     {os.environ.get('WAYLAND_DISPLAY', 'not set')}")
    print(f"XDG_SESSION: {os.environ.get('XDG_SESSION_TYPE', 'not set')}")
    print(f"XDG_DESKTOP: {os.environ.get('XDG_CURRENT_DESKTOP', 'not set')}")
    print("-" * 50)

    # Check PyQt6
    try:
        from PyQt6.QtCore import PYQT_VERSION_STR, QT_VERSION_STR
        print(f"PyQt6:       {PYQT_VERSION_STR}")
        print(f"Qt:          {QT_VERSION_STR}")
    except ImportError as e:
        print(f"PyQt6:       NOT INSTALLED - {e}")
        return False

    # Check psutil
    try:
        import psutil
        print(f"psutil:      {psutil.__version__}")
    except ImportError:
        print("psutil:      NOT INSTALLED (optional)")

    # Check system tray
    try:
        from PyQt6.QtWidgets import QApplication, QSystemTrayIcon
        # Need QApplication instance to check tray
        app = QApplication.instance()
        if app is None:
            app = QApplication([])
        available = QSystemTrayIcon.isSystemTrayAvailable()
        print(f"System Tray: {'Available' if available else 'NOT AVAILABLE'}")
        if not available:
            print("")
            print("⚠️  System tray not available!")
            print("   Possible fixes:")
            print("   - KDE/XFCE/etc: Should work, try restarting the panel")
            print("   - GNOME: Install gnome-shell-extension-appindicator")
            print("   - Hyprland/Sway: Enable tray in waybar/eww config")
            print("   - Wait a few seconds after login for tray to initialize")
            return False
    except Exception as e:
        print(f"System Tray: ERROR - {e}")
        return False

    print("-" * 50)
    print(f"Config dir:  {CONFIG_DIR}")
    print(f"Config file: {CONFIG_FILE} ({'exists' if CONFIG_FILE.exists() else 'not found'})")
    print(f"Log dir:     {LOG_DIR}")
    print("=" * 50)
    return True

from PyQt6.QtWidgets import (
    QApplication, QSystemTrayIcon, QMenu, QWidget, QVBoxLayout,
    QHBoxLayout, QLabel, QPushButton, QScrollArea, QFrame,
    QDialog, QLineEdit, QFormLayout, QTextEdit, QSplitter,
    QCheckBox, QFileDialog, QMessageBox, QSizePolicy,
    QTableWidget, QTableWidgetItem, QHeaderView, QAbstractItemView,
    QGroupBox, QComboBox, QSpinBox, QProgressBar
)
from PyQt6.QtGui import QIcon, QPixmap, QPainter, QColor, QFont, QTextCursor, QPen, QPainterPath, QPolygon
from PyQt6.QtCore import (
    Qt, QProcess, QTimer, pyqtSignal, QObject, QByteArray, QRectF, QPoint,
    QSocketNotifier
)

# Optional but recommended for resource monitoring
try:
    import psutil
    HAS_PSUTIL = True
except ImportError:
    HAS_PSUTIL = False
    print("Warning: psutil not installed. Resource monitoring disabled.")
    print("Install with: pip install psutil")

# =============================================================================
# Configuration
# =============================================================================

CONFIG_DIR = Path.home() / ".config" / "task-runner"
CONFIG_FILE = CONFIG_DIR / "tasks.json"
LOG_DIR = CONFIG_DIR / "logs"

CONFIG_DIR.mkdir(parents=True, exist_ok=True)
LOG_DIR.mkdir(parents=True, exist_ok=True)
SETTINGS_FILE = CONFIG_DIR / "settings.json"

# =============================================================================
# App Settings
# =============================================================================

@dataclass
class AppSettings:
    """Application-wide settings."""
    notifications_enabled: bool = True
    notification_on_attention: bool = True  # Notify when task needs input
    notification_on_error: bool = True      # Notify on task error
    notification_on_complete: bool = False  # Notify on task completion

    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: dict) -> "AppSettings":
        valid_fields = {f.name for f in fields(cls)}
        filtered_data = {k: v for k, v in data.items() if k in valid_fields}
        return cls(**filtered_data)

    def save(self):
        with open(SETTINGS_FILE, "w") as f:
            json.dump(self.to_dict(), f, indent=2)

    @classmethod
    def load(cls) -> "AppSettings":
        if not SETTINGS_FILE.exists():
            return cls()
        try:
            with open(SETTINGS_FILE) as f:
                return cls.from_dict(json.load(f))
        except Exception:
            return cls()

# Global settings instance
app_settings = AppSettings.load()

# =============================================================================
# Input Detection Patterns
# =============================================================================

# Patterns that indicate a CLI tool is waiting for user input
# These are compiled regex patterns for efficiency
import re

INPUT_REQUEST_PATTERNS = [
    # Common prompt patterns
    re.compile(r"\?\s*$"),                          # Ends with ?
    re.compile(r"\[Y/n\]", re.IGNORECASE),          # Yes/No prompts
    re.compile(r"\[y/N\]", re.IGNORECASE),
    re.compile(r"\(yes/no\)", re.IGNORECASE),
    re.compile(r"press enter|hit enter", re.IGNORECASE),
    re.compile(r"continue\?", re.IGNORECASE),

    # Goose CLI patterns
    re.compile(r"^>\s*$"),                          # Goose prompt
    re.compile(r"goose>\s*$", re.IGNORECASE),

    # Claude Code patterns
    re.compile(r"claude>\s*$", re.IGNORECASE),
    re.compile(r"^>\s+", re.MULTILINE),             # Claude's input prompt

    # Aider patterns
    re.compile(r"aider>\s*$", re.IGNORECASE),
    re.compile(r"^>\s*$"),

    # Generic input prompts
    re.compile(r":\s*$"),                           # Ends with colon (common prompt)
    re.compile(r"input:\s*$", re.IGNORECASE),
    re.compile(r"enter.*:\s*$", re.IGNORECASE),
    re.compile(r"password:\s*$", re.IGNORECASE),
    re.compile(r"passphrase:\s*$", re.IGNORECASE),

    # Confirmation prompts
    re.compile(r"proceed\?", re.IGNORECASE),
    re.compile(r"confirm", re.IGNORECASE),
    re.compile(r"are you sure", re.IGNORECASE),

    # Shell-GPT patterns
    re.compile(r"sgpt>\s*$", re.IGNORECASE),

    # Mentat patterns
    re.compile(r"mentat>\s*$", re.IGNORECASE),
]

# Patterns that indicate output is still streaming (NOT waiting for input)
OUTPUT_STREAMING_PATTERNS = [
    re.compile(r"\.{3}$"),                          # Ends with ...
    re.compile(r"loading", re.IGNORECASE),
    re.compile(r"processing", re.IGNORECASE),
    re.compile(r"thinking", re.IGNORECASE),
    re.compile(r"working", re.IGNORECASE),
]

def detect_input_request(text: str) -> bool:
    """
    Detect if the given text indicates the process is waiting for user input.
    Returns True if input is likely being requested.
    """
    # Get the last few lines (the prompt is usually at the end)
    lines = text.strip().split("\n")
    last_lines = "\n".join(lines[-3:]) if len(lines) > 3 else text

    # Check if it looks like streaming output (not waiting)
    for pattern in OUTPUT_STREAMING_PATTERNS:
        if pattern.search(last_lines):
            return False

    # Check for input request patterns
    for pattern in INPUT_REQUEST_PATTERNS:
        if pattern.search(last_lines):
            return True

    return False

# =============================================================================
# OS Notifications
# =============================================================================

# Note: Actual notification support check happens after QApplication is created
# This is just a placeholder that will be updated at runtime
HAS_NOTIFICATIONS = True  # Assume available, actual check in main()

# =============================================================================
# Terminal Detection & tmux Support
# =============================================================================

def check_tmux_available() -> bool:
    """Check if tmux is installed."""
    import shutil
    return shutil.which("tmux") is not None

def detect_terminal() -> Optional[str]:
    """Detect the default terminal emulator."""
    import shutil

    # Check environment variable first
    term = os.environ.get("TERMINAL")
    if term and shutil.which(term):
        return term

    # Common terminal emulators in order of preference
    terminals = [
        "konsole",      # KDE
        "gnome-terminal",  # GNOME
        "xfce4-terminal",  # XFCE
        "alacritty",    # Popular modern terminal
        "kitty",        # Another popular one
        "foot",         # Wayland native
        "wezterm",
        "terminator",
        "tilix",
        "xterm",
    ]

    for term in terminals:
        if shutil.which(term):
            return term

    return None

def get_terminal_exec_command(terminal: str, tmux_cmd: str) -> list[str]:
    """Get the command to execute tmux attach in the given terminal."""
    # Different terminals have different exec flag syntax
    if terminal in ("konsole",):
        return [terminal, "-e", tmux_cmd]
    elif terminal in ("gnome-terminal",):
        return [terminal, "--", "sh", "-c", tmux_cmd]
    elif terminal in ("xfce4-terminal", "terminator", "tilix"):
        return [terminal, "-e", tmux_cmd]
    elif terminal in ("alacritty", "kitty", "foot", "wezterm"):
        return [terminal, "-e", "sh", "-c", tmux_cmd]
    else:
        # Generic fallback
        return [terminal, "-e", tmux_cmd]

HAS_TMUX = check_tmux_available()
DEFAULT_TERMINAL = detect_terminal()

if not HAS_TMUX:
    print("Warning: tmux not installed. 'Open in Terminal' feature disabled.")
    print("Install with: sudo pacman -S tmux")

# =============================================================================
# Data Models
# =============================================================================

class TaskStatus(Enum):
    STOPPED = "stopped"
    RUNNING = "running"
    ERROR = "error"
    STARTING = "starting"
    AWAITING_INPUT = "awaiting_input"  # Task is waiting for user input

@dataclass
class TaskConfig:
    name: str
    command: str
    working_dir: str = ""
    auto_start: bool = False
    auto_restart: bool = False
    env_vars: dict = field(default_factory=dict)
    # Agent-specific fields (None for regular tasks)
    agent_profile_id: Optional[str] = None
    agent_parameters: dict = field(default_factory=dict)
    session_id: Optional[str] = None  # For session resume

    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: dict) -> "TaskConfig":
        # Handle older configs without agent fields
        valid_fields = {f.name for f in fields(cls)}
        filtered_data = {k: v for k, v in data.items() if k in valid_fields}
        return cls(**filtered_data)

    @property
    def is_agent_task(self) -> bool:
        return self.agent_profile_id is not None


# =============================================================================
# Agent Profile System
# =============================================================================

class ParameterType(Enum):
    STRING = "string"
    TEXT = "text"           # Multi-line text
    DIRECTORY = "directory"
    FILE = "file"
    SELECT = "select"
    BOOL = "bool"
    NUMBER = "number"


class CLIStyle(Enum):
    FLAG_VALUE = "flag-value"      # --flag value
    FLAG_EQUALS = "flag-equals"    # --flag=value
    POSITIONAL = "positional"      # just the value
    ENV = "env"                    # environment variable
    STDIN = "stdin"                # pipe to stdin


@dataclass
class ParameterDef:
    """Definition of a parameter for an agent profile."""
    key: str
    label: str
    param_type: ParameterType
    required: bool = False
    default: Optional[str] = None
    placeholder: Optional[str] = None
    options: Optional[list[str]] = None  # For SELECT type
    cli_flag: Optional[str] = None       # e.g., "--model", "-p"
    cli_style: CLIStyle = CLIStyle.FLAG_VALUE
    help_text: Optional[str] = None

    def to_dict(self) -> dict:
        return {
            "key": self.key,
            "label": self.label,
            "param_type": self.param_type.value,
            "required": self.required,
            "default": self.default,
            "placeholder": self.placeholder,
            "options": self.options,
            "cli_flag": self.cli_flag,
            "cli_style": self.cli_style.value,
            "help_text": self.help_text,
        }

    @classmethod
    def from_dict(cls, data: dict) -> "ParameterDef":
        return cls(
            key=data["key"],
            label=data["label"],
            param_type=ParameterType(data["param_type"]),
            required=data.get("required", False),
            default=data.get("default"),
            placeholder=data.get("placeholder"),
            options=data.get("options"),
            cli_flag=data.get("cli_flag"),
            cli_style=CLIStyle(data.get("cli_style", "flag-value")),
            help_text=data.get("help_text"),
        )


@dataclass
class AgentProfile:
    """Profile defining an AI agent and its configuration schema."""
    id: str
    name: str
    engine: str                      # The CLI binary/command
    description: str
    parameters: list[ParameterDef]
    subcommand: Optional[str] = None        # e.g., "run" for "goose run"
    command_template: Optional[str] = None  # Optional template override
    supports_sessions: bool = False
    session_flag: Optional[str] = None      # e.g., "--resume", "--session"
    builtin: bool = False                   # True for built-in profiles
    icon: str = "🤖"

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "name": self.name,
            "engine": self.engine,
            "description": self.description,
            "parameters": [p.to_dict() for p in self.parameters],
            "subcommand": self.subcommand,
            "command_template": self.command_template,
            "supports_sessions": self.supports_sessions,
            "session_flag": self.session_flag,
            "builtin": self.builtin,
            "icon": self.icon,
        }

    @classmethod
    def from_dict(cls, data: dict) -> "AgentProfile":
        return cls(
            id=data["id"],
            name=data["name"],
            engine=data["engine"],
            description=data["description"],
            parameters=[ParameterDef.from_dict(p) for p in data.get("parameters", [])],
            subcommand=data.get("subcommand"),
            command_template=data.get("command_template"),
            supports_sessions=data.get("supports_sessions", False),
            session_flag=data.get("session_flag"),
            builtin=data.get("builtin", False),
            icon=data.get("icon", "🤖"),
        )

    def build_command(self, params: dict, session_id: Optional[str] = None) -> str:
        """Build the CLI command from parameters."""
        parts = [self.engine]

        # Add subcommand if defined (e.g., "run" for "goose run")
        if self.subcommand:
            parts.append(self.subcommand)

        for param_def in self.parameters:
            value = params.get(param_def.key)
            if value is None or value == "":
                continue

            if param_def.cli_style == CLIStyle.STDIN:
                # Handled separately
                continue
            elif param_def.cli_style == CLIStyle.ENV:
                # Handled via environment
                continue
            elif param_def.param_type == ParameterType.BOOL:
                if value and param_def.cli_flag:
                    parts.append(param_def.cli_flag)
            elif param_def.cli_flag:
                # Quote string values to handle spaces and special characters
                quoted_value = shlex.quote(str(value))
                if param_def.cli_style == CLIStyle.FLAG_EQUALS:
                    parts.append(f"{param_def.cli_flag}={quoted_value}")
                else:
                    parts.append(param_def.cli_flag)
                    parts.append(quoted_value)
            elif param_def.cli_style == CLIStyle.POSITIONAL:
                parts.append(shlex.quote(str(value)))

        # Add session resume flag if applicable
        if session_id and self.supports_sessions and self.session_flag:
            parts.append(self.session_flag)
            if self.id == "goose":
                parts.append(shlex.quote(session_id))

        return " ".join(parts)

    def get_env_vars(self, params: dict) -> dict:
        """Extract environment variables from parameters."""
        env = {}
        for param_def in self.parameters:
            if param_def.cli_style == CLIStyle.ENV and param_def.cli_flag:
                value = params.get(param_def.key)
                if value:
                    env[param_def.cli_flag] = str(value)
        return env

    def get_stdin_input(self, params: dict) -> Optional[str]:
        """Get content to pipe to stdin."""
        for param_def in self.parameters:
            if param_def.cli_style == CLIStyle.STDIN:
                return params.get(param_def.key)
        return None


def create_builtin_profiles() -> list[AgentProfile]:
    """Create the built-in agent profiles."""
    return [
        # Goose CLI
        AgentProfile(
            id="goose",
            name="Goose CLI",
            engine="goose",
            subcommand="run",
            description="Anthropic's autonomous AI agent for coding tasks",
            icon="🪿",
            builtin=True,
            supports_sessions=True,
            session_flag="--resume",
            parameters=[
                ParameterDef(
                    key="directory",
                    label="Working Directory",
                    param_type=ParameterType.DIRECTORY,
                    required=True,
                    placeholder="~/Projects/myapp",
                    help_text="Directory where the agent will work",
                ),
                ParameterDef(
                    key="system_prompt",
                    label="System Prompt",
                    param_type=ParameterType.TEXT,
                    placeholder="You are a helpful coding assistant...",
                    cli_flag="--system",
                    cli_style=CLIStyle.FLAG_VALUE,
                    help_text="System instructions to customize agent behavior",
                ),
                ParameterDef(
                    key="prompt",
                    label="Task / Prompt",
                    param_type=ParameterType.TEXT,
                    placeholder="Describe what you want the agent to do...",
                    cli_flag="-t",
                    cli_style=CLIStyle.FLAG_VALUE,
                    help_text="Initial task description for the agent",
                ),
                ParameterDef(
                    key="provider",
                    label="Provider",
                    param_type=ParameterType.SELECT,
                    options=["anthropic", "openai", "openrouter", "databricks", "ollama"],
                    default="anthropic",
                    cli_flag="--provider",
                    help_text="AI provider to use",
                ),
                ParameterDef(
                    key="model",
                    label="Model",
                    param_type=ParameterType.STRING,
                    placeholder="claude-sonnet-4-20250514",
                    cli_flag="--model",
                    help_text="Specific model to use (optional)",
                ),
                ParameterDef(
                    key="interactive",
                    label="Interactive Mode",
                    param_type=ParameterType.BOOL,
                    default="true",
                    cli_flag="-s",
                    help_text="Continue in interactive mode after initial prompt",
                ),
            ],
        ),

        # Claude Code
        AgentProfile(
            id="claude-code",
            name="Claude Code",
            engine="claude",
            description="Anthropic's official CLI coding assistant",
            icon="🤖",
            builtin=True,
            supports_sessions=True,
            session_flag="--continue",
            parameters=[
                ParameterDef(
                    key="directory",
                    label="Working Directory",
                    param_type=ParameterType.DIRECTORY,
                    required=True,
                    placeholder="~/Projects/myapp",
                    help_text="Directory where Claude will work",
                ),
                ParameterDef(
                    key="prompt",
                    label="Initial Prompt",
                    param_type=ParameterType.TEXT,
                    placeholder="What would you like Claude to help with?",
                    cli_flag="--prompt",
                    cli_style=CLIStyle.FLAG_VALUE,
                    help_text="Initial task or question",
                ),
                ParameterDef(
                    key="model",
                    label="Model",
                    param_type=ParameterType.SELECT,
                    options=["sonnet", "opus", "haiku"],
                    default="sonnet",
                    cli_flag="--model",
                    help_text="Claude model to use",
                ),
                ParameterDef(
                    key="allowedTools",
                    label="Allowed Tools",
                    param_type=ParameterType.STRING,
                    placeholder="Read,Write,Bash",
                    cli_flag="--allowedTools",
                    help_text="Comma-separated list of allowed tools",
                ),
                ParameterDef(
                    key="skipPermissions",
                    label="Skip Permission Prompts",
                    param_type=ParameterType.BOOL,
                    default="false",
                    cli_flag="--dangerously-skip-permissions",
                    help_text="Skip interactive permission prompts (use with caution)",
                ),
            ],
        ),

        # Aider
        AgentProfile(
            id="aider",
            name="Aider",
            engine="aider",
            description="AI pair programming in your terminal",
            icon="👨‍💻",
            builtin=True,
            supports_sessions=False,
            parameters=[
                ParameterDef(
                    key="directory",
                    label="Working Directory",
                    param_type=ParameterType.DIRECTORY,
                    required=True,
                    placeholder="~/Projects/myapp",
                    help_text="Git repository directory",
                ),
                ParameterDef(
                    key="files",
                    label="Files to Edit",
                    param_type=ParameterType.STRING,
                    placeholder="src/main.py src/utils.py",
                    help_text="Space-separated files to include in context",
                    cli_style=CLIStyle.POSITIONAL,
                ),
                ParameterDef(
                    key="message",
                    label="Initial Message",
                    param_type=ParameterType.TEXT,
                    placeholder="Add error handling to the main function",
                    cli_flag="--message",
                    help_text="Initial task (leave empty for interactive mode)",
                ),
                ParameterDef(
                    key="model",
                    label="Model",
                    param_type=ParameterType.STRING,
                    placeholder="gpt-4o",
                    cli_flag="--model",
                    help_text="Model to use",
                ),
                ParameterDef(
                    key="editFormat",
                    label="Edit Format",
                    param_type=ParameterType.SELECT,
                    options=["diff", "whole", "udiff", "architect"],
                    cli_flag="--edit-format",
                    help_text="How to format code edits",
                ),
                ParameterDef(
                    key="noAutoCommit",
                    label="Disable Auto-Commit",
                    param_type=ParameterType.BOOL,
                    cli_flag="--no-auto-commits",
                    help_text="Don't automatically commit changes",
                ),
            ],
        ),

        # Shell-GPT
        AgentProfile(
            id="shell-gpt",
            name="Shell-GPT",
            engine="sgpt",
            description="Command-line productivity with AI",
            icon="🐚",
            builtin=True,
            supports_sessions=False,
            parameters=[
                ParameterDef(
                    key="directory",
                    label="Working Directory",
                    param_type=ParameterType.DIRECTORY,
                    placeholder="~/",
                    help_text="Directory to run in",
                ),
                ParameterDef(
                    key="prompt",
                    label="Prompt",
                    param_type=ParameterType.TEXT,
                    required=True,
                    placeholder="List all Python files modified today",
                    cli_style=CLIStyle.POSITIONAL,
                    help_text="Your question or request",
                ),
                ParameterDef(
                    key="shell",
                    label="Shell Mode",
                    param_type=ParameterType.BOOL,
                    cli_flag="--shell",
                    help_text="Generate and execute shell commands",
                ),
                ParameterDef(
                    key="code",
                    label="Code Mode",
                    param_type=ParameterType.BOOL,
                    cli_flag="--code",
                    help_text="Generate code only",
                ),
                ParameterDef(
                    key="model",
                    label="Model",
                    param_type=ParameterType.STRING,
                    placeholder="gpt-4o",
                    cli_flag="--model",
                    help_text="Model to use",
                ),
            ],
        ),

        # Mentat
        AgentProfile(
            id="mentat",
            name="Mentat",
            engine="mentat",
            description="AI coding assistant that understands your codebase",
            icon="🧠",
            builtin=True,
            supports_sessions=False,
            parameters=[
                ParameterDef(
                    key="directory",
                    label="Working Directory",
                    param_type=ParameterType.DIRECTORY,
                    required=True,
                    placeholder="~/Projects/myapp",
                    help_text="Project directory",
                ),
                ParameterDef(
                    key="paths",
                    label="Paths to Include",
                    param_type=ParameterType.STRING,
                    placeholder="src/ tests/",
                    cli_style=CLIStyle.POSITIONAL,
                    help_text="Paths to include in context",
                ),
                ParameterDef(
                    key="model",
                    label="Model",
                    param_type=ParameterType.STRING,
                    placeholder="gpt-4o",
                    cli_flag="--model",
                    help_text="Model to use",
                ),
            ],
        ),

        # Custom/Generic Agent
        AgentProfile(
            id="custom",
            name="Custom Agent",
            engine="",
            description="Configure any CLI-based AI agent",
            icon="⚙️",
            builtin=True,
            supports_sessions=False,
            parameters=[
                ParameterDef(
                    key="engine",
                    label="Command / Binary",
                    param_type=ParameterType.STRING,
                    required=True,
                    placeholder="my-agent",
                    help_text="The CLI command or path to binary",
                ),
                ParameterDef(
                    key="directory",
                    label="Working Directory",
                    param_type=ParameterType.DIRECTORY,
                    placeholder="~/Projects/myapp",
                    help_text="Directory to run in",
                ),
                ParameterDef(
                    key="args",
                    label="Arguments",
                    param_type=ParameterType.STRING,
                    placeholder="--flag value --other-flag",
                    help_text="Additional command-line arguments",
                ),
                ParameterDef(
                    key="prompt",
                    label="Prompt / Input",
                    param_type=ParameterType.TEXT,
                    placeholder="Initial prompt or input...",
                    help_text="Text to send as initial input",
                ),
            ],
        ),
    ]


AGENT_PROFILES_FILE = CONFIG_DIR / "agent_profiles.json"
AGENT_TEMPLATES_FILE = CONFIG_DIR / "agent_templates.json"
SESSIONS_FILE = CONFIG_DIR / "sessions.json"


@dataclass
class AgentTemplate:
    """A saved agent configuration that can be quickly started with a prompt."""
    id: str
    name: str
    profile_id: str              # References an AgentProfile
    default_directory: str = ""
    system_prompt: str = ""      # System instructions prepended to each run
    default_parameters: dict = field(default_factory=dict)  # Pre-filled params (model, provider, etc.)
    auto_restart: bool = False
    icon: str = "🤖"
    created: str = ""
    last_used: str = ""

    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: dict) -> "AgentTemplate":
        valid_fields = {f.name for f in fields(cls)}
        filtered_data = {k: v for k, v in data.items() if k in valid_fields}
        return cls(**filtered_data)


class AgentTemplateManager:
    """Manages saved agent templates."""

    def __init__(self):
        self.templates: dict[str, AgentTemplate] = {}
        self._load()

    def _load(self):
        if AGENT_TEMPLATES_FILE.exists():
            try:
                with open(AGENT_TEMPLATES_FILE) as f:
                    data = json.load(f)
                for template_data in data.get("templates", []):
                    template = AgentTemplate.from_dict(template_data)
                    self.templates[template.id] = template
            except Exception as e:
                print(f"Error loading agent templates: {e}")

    def _save(self):
        data = {"templates": [t.to_dict() for t in self.templates.values()]}
        with open(AGENT_TEMPLATES_FILE, "w") as f:
            json.dump(data, f, indent=2)

    def get_template(self, template_id: str) -> Optional[AgentTemplate]:
        return self.templates.get(template_id)

    def get_all_templates(self) -> list[AgentTemplate]:
        return list(self.templates.values())

    def add_template(self, template: AgentTemplate) -> str:
        if not template.id:
            template.id = f"agent-{datetime.now().strftime('%Y%m%d%H%M%S')}"
        if not template.created:
            template.created = datetime.now().isoformat()

        self.templates[template.id] = template
        self._save()
        return template.id

    def update_template(self, template: AgentTemplate):
        if template.id in self.templates:
            self.templates[template.id] = template
            self._save()

    def delete_template(self, template_id: str):
        if template_id in self.templates:
            del self.templates[template_id]
            self._save()

    def mark_used(self, template_id: str):
        if template_id in self.templates:
            self.templates[template_id].last_used = datetime.now().isoformat()
            self._save()


class AgentProfileManager:
    """Manages agent profiles (built-in and custom)."""

    def __init__(self):
        self.profiles: dict[str, AgentProfile] = {}
        self.sessions: dict[str, list[dict]] = {}  # profile_id -> list of sessions
        self._load_profiles()
        self._load_sessions()

    def _load_profiles(self):
        # Load built-in profiles first
        for profile in create_builtin_profiles():
            self.profiles[profile.id] = profile

        # Load custom profiles
        if AGENT_PROFILES_FILE.exists():
            try:
                with open(AGENT_PROFILES_FILE) as f:
                    data = json.load(f)
                for profile_data in data.get("custom_profiles", []):
                    profile = AgentProfile.from_dict(profile_data)
                    self.profiles[profile.id] = profile
            except Exception as e:
                print(f"Error loading agent profiles: {e}")

    def _save_profiles(self):
        custom = [p.to_dict() for p in self.profiles.values() if not p.builtin]
        data = {"custom_profiles": custom}
        with open(AGENT_PROFILES_FILE, "w") as f:
            json.dump(data, f, indent=2)

    def _load_sessions(self):
        if SESSIONS_FILE.exists():
            try:
                with open(SESSIONS_FILE) as f:
                    self.sessions = json.load(f)
            except Exception as e:
                print(f"Error loading sessions: {e}")

    def _save_sessions(self):
        with open(SESSIONS_FILE, "w") as f:
            json.dump(self.sessions, f, indent=2)

    def get_profile(self, profile_id: str) -> Optional[AgentProfile]:
        return self.profiles.get(profile_id)

    def get_all_profiles(self) -> list[AgentProfile]:
        # Return built-ins first, then custom
        builtin = [p for p in self.profiles.values() if p.builtin]
        custom = [p for p in self.profiles.values() if not p.builtin]
        return builtin + custom

    def add_profile(self, profile: AgentProfile) -> str:
        if profile.id in self.profiles:
            # Generate unique ID
            base_id = profile.id
            counter = 1
            while f"{base_id}-{counter}" in self.profiles:
                counter += 1
            profile.id = f"{base_id}-{counter}"

        self.profiles[profile.id] = profile
        self._save_profiles()
        return profile.id

    def update_profile(self, profile: AgentProfile):
        if profile.id in self.profiles and not self.profiles[profile.id].builtin:
            self.profiles[profile.id] = profile
            self._save_profiles()

    def delete_profile(self, profile_id: str):
        if profile_id in self.profiles and not self.profiles[profile_id].builtin:
            del self.profiles[profile_id]
            self._save_profiles()

    def add_session(self, profile_id: str, session_id: str, name: str, directory: str):
        if profile_id not in self.sessions:
            self.sessions[profile_id] = []

        # Check if session already exists
        for session in self.sessions[profile_id]:
            if session["id"] == session_id:
                session["last_used"] = datetime.now().isoformat()
                self._save_sessions()
                return

        self.sessions[profile_id].append({
            "id": session_id,
            "name": name,
            "directory": directory,
            "created": datetime.now().isoformat(),
            "last_used": datetime.now().isoformat(),
        })
        self._save_sessions()

    def get_sessions(self, profile_id: str) -> list[dict]:
        return self.sessions.get(profile_id, [])

    def delete_session(self, profile_id: str, session_id: str):
        if profile_id in self.sessions:
            self.sessions[profile_id] = [
                s for s in self.sessions[profile_id] if s["id"] != session_id
            ]
            self._save_sessions()


# Global instance
agent_profile_manager = AgentProfileManager()
agent_template_manager = AgentTemplateManager()


@dataclass
class ResourceStats:
    """Resource usage statistics for a task."""
    cpu_percent: float = 0.0
    memory_mb: float = 0.0
    memory_percent: float = 0.0
    num_threads: int = 0
    num_fds: int = 0  # File descriptors (Linux)

    # History for sparklines (last 60 samples)
    cpu_history: deque = field(default_factory=lambda: deque(maxlen=60))
    memory_history: deque = field(default_factory=lambda: deque(maxlen=60))

    def update(self, cpu: float, mem_mb: float, mem_pct: float, threads: int, fds: int):
        self.cpu_percent = cpu
        self.memory_mb = mem_mb
        self.memory_percent = mem_pct
        self.num_threads = threads
        self.num_fds = fds
        self.cpu_history.append(cpu)
        self.memory_history.append(mem_mb)

# =============================================================================
# Task Process Manager
# =============================================================================

class ManagedTask(QObject):
    """Manages a single background task/process using tmux + PTY for interactive I/O."""

    status_changed = pyqtSignal(str)  # task_id
    output_received = pyqtSignal(str, str)  # task_id, text
    resources_updated = pyqtSignal(str)  # task_id
    attention_required = pyqtSignal(str, bool)  # task_id, requires_attention

    def __init__(self, task_id: str, config: TaskConfig, parent=None):
        super().__init__(parent)
        self.id = task_id
        self.config = config
        self.status = TaskStatus.STOPPED
        self.log_buffer: list[str] = []
        self.max_log_lines = 1000
        self.started_at: Optional[datetime] = None
        self.exit_code: Optional[int] = None
        self.resources = ResourceStats()
        self._psutil_process: Optional["psutil.Process"] = None

        # tmux session name (unique per task)
        self._tmux_session = f"taskrunner_{task_id}"

        # PTY-related attributes (for capturing tmux output)
        self._master_fd: Optional[int] = None
        self._child_pid: Optional[int] = None
        self._read_notifier: Optional[QSocketNotifier] = None
        self._check_timer: Optional[QTimer] = None

        # Track if terminal is attached
        self._terminal_attached = False

        # Attention/input request tracking
        self._awaiting_input = False
        self._last_output_time: Optional[datetime] = None
        self._input_check_timer: Optional[QTimer] = None
        self._recent_output_buffer: list[str] = []  # Last few lines for pattern detection

    @property
    def tmux_session_name(self) -> str:
        return self._tmux_session

    def _tmux_session_exists(self) -> bool:
        """Check if the tmux session exists."""
        if not HAS_TMUX:
            return False
        result = os.system(f"tmux has-session -t {shlex.quote(self._tmux_session)} 2>/dev/null")
        return result == 0

    def start(self):
        if self.status == TaskStatus.RUNNING:
            return

        self.status = TaskStatus.STARTING
        self.exit_code = None
        self.status_changed.emit(self.id)

        self._log(f"[TASK] Starting: {self.config.command}")
        self.started_at = datetime.now()

        if HAS_TMUX:
            self._start_with_tmux()
        else:
            self._start_direct_pty()

    def _start_with_tmux(self):
        """Start the task inside a tmux session."""
        try:
            # Kill existing session if any
            if self._tmux_session_exists():
                os.system(f"tmux kill-session -t {shlex.quote(self._tmux_session)} 2>/dev/null")

            # Build the command to run inside tmux
            cmd = self.config.command

            # Handle working directory
            working_dir = self.config.working_dir
            if working_dir:
                working_dir = os.path.expanduser(os.path.expandvars(working_dir))

            # Build environment exports
            env_exports = ""
            if self.config.env_vars:
                for key, value in self.config.env_vars.items():
                    env_exports += f"export {key}={shlex.quote(value)}; "

            # Full command with env vars
            full_cmd = f"{env_exports}{cmd}"

            # Create tmux session with the command
            tmux_cmd = [
                "tmux", "new-session",
                "-d",  # Detached
                "-s", self._tmux_session,  # Session name
                "-x", "200", "-y", "50",  # Window size
            ]

            if working_dir:
                tmux_cmd.extend(["-c", working_dir])

            tmux_cmd.append(f"sh -c {shlex.quote(full_cmd)}")

            # Start tmux session
            result = subprocess.run(tmux_cmd, capture_output=True, text=True)
            if result.returncode != 0:
                self.status = TaskStatus.ERROR
                self._log(f"[TASK] Failed to create tmux session: {result.stderr}")
                self.status_changed.emit(self.id)
                return

            # Now attach a PTY to capture output using tmux pipe-pane
            self._attach_output_capture()

            self.status = TaskStatus.RUNNING
            self._init_psutil_from_tmux()
            self.status_changed.emit(self.id)

            # Set up timer to check if tmux session is still alive
            self._check_timer = QTimer()
            self._check_timer.timeout.connect(self._check_tmux_session)
            self._check_timer.start(500)

        except Exception as e:
            self.status = TaskStatus.ERROR
            self._log(f"[TASK] Failed to start: {e}")
            self.status_changed.emit(self.id)

    def _attach_output_capture(self):
        """Attach a pipe to capture tmux output."""
        try:
            # Create a pseudo-terminal for capturing output
            master_fd, slave_fd = pty.openpty()

            # Fork a process to run tmux capture
            pid = os.fork()

            if pid == 0:
                # Child process - pipe tmux output
                os.close(master_fd)
                os.dup2(slave_fd, 1)
                os.dup2(slave_fd, 2)
                if slave_fd > 2:
                    os.close(slave_fd)

                # Use tmux pipe-pane to capture output, or tail the pane
                # We'll use a loop that captures pane content
                os.execlp("sh", "sh", "-c",
                    f"while tmux has-session -t {shlex.quote(self._tmux_session)} 2>/dev/null; do "
                    f"tmux capture-pane -t {shlex.quote(self._tmux_session)} -p -S -100; "
                    f"sleep 0.5; "
                    f"done"
                )
            else:
                # Parent process
                os.close(slave_fd)
                self._master_fd = master_fd
                self._child_pid = pid

                # Set non-blocking mode
                flags = fcntl.fcntl(master_fd, fcntl.F_GETFL)
                fcntl.fcntl(master_fd, fcntl.F_SETFL, flags | os.O_NONBLOCK)

                # Set up Qt socket notifier
                self._read_notifier = QSocketNotifier(master_fd, QSocketNotifier.Type.Read)
                self._read_notifier.activated.connect(self._on_pty_output)

        except Exception as e:
            self._log(f"[TASK] Warning: Could not attach output capture: {e}")

    def _init_psutil_from_tmux(self):
        """Initialize psutil by finding the actual process inside tmux."""
        if not HAS_PSUTIL:
            return

        try:
            # Get the PID of the process running inside tmux
            result = subprocess.run(
                ["tmux", "list-panes", "-t", self._tmux_session, "-F", "#{pane_pid}"],
                capture_output=True, text=True
            )
            if result.returncode == 0 and result.stdout.strip():
                pane_pid = int(result.stdout.strip().split('\n')[0])
                # The actual command is a child of this shell
                try:
                    parent = psutil.Process(pane_pid)
                    children = parent.children()
                    if children:
                        self._psutil_process = children[0]
                    else:
                        self._psutil_process = parent
                    self._psutil_process.cpu_percent()
                except (psutil.NoSuchProcess, psutil.AccessDenied):
                    self._psutil_process = None
        except Exception:
            self._psutil_process = None

    def _check_tmux_session(self):
        """Check if the tmux session is still running."""
        if not self._tmux_session_exists():
            # Session ended
            self._cleanup()
            self.exit_code = 0  # We don't know the actual exit code from tmux easily
            self.status = TaskStatus.STOPPED
            self._log("[TASK] Session ended")
            self.status_changed.emit(self.id)

            # Auto-restart if configured
            if self.config.auto_restart:
                self._log("[TASK] Auto-restarting in 5s...")
                QTimer.singleShot(5000, self.start)

    def _start_direct_pty(self):
        """Fallback: Start without tmux using direct PTY."""
        try:
            master_fd, slave_fd = pty.openpty()
            pid = os.fork()

            if pid == 0:
                os.close(master_fd)
                os.setsid()
                os.dup2(slave_fd, 0)
                os.dup2(slave_fd, 1)
                os.dup2(slave_fd, 2)
                if slave_fd > 2:
                    os.close(slave_fd)

                if self.config.working_dir:
                    try:
                        os.chdir(os.path.expanduser(os.path.expandvars(self.config.working_dir)))
                    except OSError as e:
                        print(f"Failed to change directory: {e}")

                if self.config.env_vars:
                    for key, value in self.config.env_vars.items():
                        os.environ[key] = value

                os.execvp("/bin/sh", ["/bin/sh", "-c", self.config.command])
            else:
                os.close(slave_fd)
                self._master_fd = master_fd
                self._child_pid = pid

                flags = fcntl.fcntl(master_fd, fcntl.F_GETFL)
                fcntl.fcntl(master_fd, fcntl.F_SETFL, flags | os.O_NONBLOCK)

                self._read_notifier = QSocketNotifier(master_fd, QSocketNotifier.Type.Read)
                self._read_notifier.activated.connect(self._on_pty_output)

                self._check_timer = QTimer()
                self._check_timer.timeout.connect(self._check_process_direct)
                self._check_timer.start(500)

                self.status = TaskStatus.RUNNING
                self._init_psutil()
                self.status_changed.emit(self.id)

        except Exception as e:
            self.status = TaskStatus.ERROR
            self._log(f"[TASK] Failed to start: {e}")
            self.status_changed.emit(self.id)

    def _check_process_direct(self):
        """Check if the direct PTY process is still running."""
        if self._child_pid is None:
            return

        try:
            pid, status = os.waitpid(self._child_pid, os.WNOHANG)
            if pid != 0:
                self._cleanup()

                if os.WIFEXITED(status):
                    self.exit_code = os.WEXITSTATUS(status)
                    self.status = TaskStatus.STOPPED
                    self._log(f"[TASK] Exited with code {self.exit_code}")
                elif os.WIFSIGNALED(status):
                    self.exit_code = -os.WTERMSIG(status)
                    self.status = TaskStatus.ERROR
                    self._log(f"[TASK] Killed by signal {os.WTERMSIG(status)}")
                else:
                    self.exit_code = -1
                    self.status = TaskStatus.ERROR
                    self._log("[TASK] Crashed!")

                self.status_changed.emit(self.id)

                if self.config.auto_restart and self.exit_code != 0:
                    self._log("[TASK] Auto-restarting in 5s...")
                    QTimer.singleShot(5000, self.start)

        except ChildProcessError:
            pass

    def _on_pty_output(self):
        """Handle output from the PTY."""
        if self._master_fd is None:
            return

        try:
            data = os.read(self._master_fd, 4096)
            if data:
                text = data.decode("utf-8", errors="replace")
                # Track output timing for input detection
                self._last_output_time = datetime.now()

                # Filter out duplicate lines from tmux capture
                for line in text.split("\n"):
                    line = line.rstrip()
                    if line and (not self.log_buffer or not self.log_buffer[-1].endswith(line)):
                        self._log(line)
                        # Keep recent output for pattern detection
                        self._recent_output_buffer.append(line)
                        if len(self._recent_output_buffer) > 10:
                            self._recent_output_buffer.pop(0)

                # Check for input request patterns
                self._check_for_input_request()
        except OSError:
            pass

    def _check_for_input_request(self):
        """Check if the recent output indicates the process is waiting for input."""
        if not self._recent_output_buffer:
            return

        # Combine recent lines for pattern matching
        recent_text = "\n".join(self._recent_output_buffer)

        # Detect if input is being requested
        is_awaiting = detect_input_request(recent_text)

        if is_awaiting and not self._awaiting_input:
            # Transition to awaiting input state
            self._awaiting_input = True
            self.status = TaskStatus.AWAITING_INPUT
            self.status_changed.emit(self.id)
            self.attention_required.emit(self.id, True)
            debug_log(f"Task {self.id} is now awaiting input")
        elif not is_awaiting and self._awaiting_input:
            # No longer awaiting input (user provided input or output resumed)
            self._awaiting_input = False
            if self.status == TaskStatus.AWAITING_INPUT:
                self.status = TaskStatus.RUNNING
                self.status_changed.emit(self.id)
            self.attention_required.emit(self.id, False)
            debug_log(f"Task {self.id} no longer awaiting input")

    def clear_attention(self):
        """Clear the awaiting input state (e.g., after user provides input)."""
        if self._awaiting_input:
            self._awaiting_input = False
            self._recent_output_buffer.clear()
            if self.status == TaskStatus.AWAITING_INPUT:
                self.status = TaskStatus.RUNNING
                self.status_changed.emit(self.id)
            self.attention_required.emit(self.id, False)

    def _cleanup(self):
        """Clean up resources."""
        if self._check_timer:
            self._check_timer.stop()
            self._check_timer = None

        if self._read_notifier:
            self._read_notifier.setEnabled(False)
            self._read_notifier = None

        if self._master_fd is not None:
            try:
                os.close(self._master_fd)
            except OSError:
                pass
            self._master_fd = None

        # Kill the capture process if running
        if self._child_pid is not None:
            try:
                os.kill(self._child_pid, signal.SIGTERM)
                os.waitpid(self._child_pid, os.WNOHANG)
            except (ProcessLookupError, ChildProcessError, OSError):
                pass
            self._child_pid = None

        self._psutil_process = None

    def _init_psutil(self):
        """Initialize psutil process tracking."""
        if not HAS_PSUTIL or self._child_pid is None:
            return

        try:
            self._psutil_process = psutil.Process(self._child_pid)
            self._psutil_process.cpu_percent()
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            self._psutil_process = None

    def collect_resources(self):
        """Collect current resource usage stats."""
        if not HAS_PSUTIL or not self._psutil_process or self.status != TaskStatus.RUNNING:
            return

        try:
            cpu = self._psutil_process.cpu_percent()
            mem_info = self._psutil_process.memory_info()
            mem_mb = mem_info.rss / (1024 * 1024)
            mem_pct = self._psutil_process.memory_percent()
            threads = self._psutil_process.num_threads()

            try:
                fds = self._psutil_process.num_fds()
            except (AttributeError, psutil.AccessDenied):
                fds = 0

            try:
                for child in self._psutil_process.children(recursive=True):
                    try:
                        cpu += child.cpu_percent()
                        child_mem = child.memory_info()
                        mem_mb += child_mem.rss / (1024 * 1024)
                        threads += child.num_threads()
                    except (psutil.NoSuchProcess, psutil.AccessDenied):
                        pass
            except (psutil.NoSuchProcess, psutil.AccessDenied):
                pass

            self.resources.update(cpu, mem_mb, mem_pct, threads, fds)
            self.resources_updated.emit(self.id)

        except (psutil.NoSuchProcess, psutil.AccessDenied):
            self._psutil_process = None

    def stop(self):
        if self.status != TaskStatus.RUNNING:
            return

        self._log("[TASK] Stopping...")

        if HAS_TMUX and self._tmux_session_exists():
            # Send SIGTERM to tmux session
            os.system(f"tmux send-keys -t {shlex.quote(self._tmux_session)} C-c")
            import time
            time.sleep(0.5)

            # Kill the tmux session
            os.system(f"tmux kill-session -t {shlex.quote(self._tmux_session)} 2>/dev/null")

        elif self._child_pid:
            try:
                os.kill(self._child_pid, signal.SIGTERM)
                for _ in range(30):
                    try:
                        pid, _ = os.waitpid(self._child_pid, os.WNOHANG)
                        if pid != 0:
                            break
                    except ChildProcessError:
                        break
                    QApplication.processEvents()
                    import time
                    time.sleep(0.1)
                else:
                    try:
                        os.kill(self._child_pid, signal.SIGKILL)
                        os.waitpid(self._child_pid, 0)
                    except (ProcessLookupError, ChildProcessError):
                        pass
            except ProcessLookupError:
                pass

        self._cleanup()
        self.status = TaskStatus.STOPPED
        self._log("[TASK] Stopped")
        self.status_changed.emit(self.id)

    def write_stdin(self, text: str):
        """Send input to the process."""
        if self.status not in (TaskStatus.RUNNING, TaskStatus.AWAITING_INPUT):
            return

        # Clear attention state when user provides input
        self.clear_attention()

        if HAS_TMUX and self._tmux_session_exists():
            # Send keys to tmux session
            escaped_text = text.replace("'", "'\\''")
            os.system(f"tmux send-keys -t {shlex.quote(self._tmux_session)} -l '{escaped_text}'")
            os.system(f"tmux send-keys -t {shlex.quote(self._tmux_session)} Enter")
            self._log(f"[INPUT] {text}")
        elif self._master_fd is not None:
            try:
                data = (text + "\n").encode("utf-8")
                os.write(self._master_fd, data)
                self._log(f"[INPUT] {text}")
            except OSError as e:
                self._log(f"[ERROR] Failed to send input: {e}")

    def open_in_terminal(self) -> bool:
        """Open this task in the system terminal. Returns True if successful."""
        if not HAS_TMUX or not DEFAULT_TERMINAL:
            return False

        if not self._tmux_session_exists():
            self._log("[TASK] Cannot open in terminal: session not running")
            return False

        try:
            # Build the tmux attach command
            tmux_attach = f"tmux attach-session -t {shlex.quote(self._tmux_session)}"

            # Get terminal command
            term_cmd = get_terminal_exec_command(DEFAULT_TERMINAL, tmux_attach)

            # Launch terminal in background
            subprocess.Popen(term_cmd, start_new_session=True)
            self._log(f"[TASK] Opened in {DEFAULT_TERMINAL}")
            self._terminal_attached = True
            return True
        except Exception as e:
            self._log(f"[ERROR] Failed to open terminal: {e}")
            return False

    def restart(self):
        self.stop()
        QTimer.singleShot(500, self.start)

    def can_open_in_terminal(self) -> bool:
        """Check if this task can be opened in terminal."""
        return HAS_TMUX and DEFAULT_TERMINAL is not None and self.status in (TaskStatus.RUNNING, TaskStatus.AWAITING_INPUT)

    def _log(self, text: str):
        timestamp = datetime.now().strftime("%H:%M:%S")
        for line in text.split("\n"):
            if line:
                entry = f"[{timestamp}] {line}"
                self.log_buffer.append(entry)
                self.output_received.emit(self.id, entry)

        # Trim log buffer
        if len(self.log_buffer) > self.max_log_lines:
            self.log_buffer = self.log_buffer[-self.max_log_lines:]

        # Also write to file
        log_file = LOG_DIR / f"{self.id}.log"
        with open(log_file, "a") as f:
            f.write(text + "\n")

    @property
    def uptime(self) -> str:
        if not self.started_at or self.status != TaskStatus.RUNNING:
            return "-"
        delta = datetime.now() - self.started_at
        hours, remainder = divmod(int(delta.total_seconds()), 3600)
        minutes, seconds = divmod(remainder, 60)
        if hours:
            return f"{hours}h {minutes}m"
        return f"{minutes}m {seconds}s"

# =============================================================================
# Task Manager (Central Registry)
# =============================================================================

class TaskManager(QObject):
    """Manages all tasks."""

    task_added = pyqtSignal(str)
    task_removed = pyqtSignal(str)
    task_updated = pyqtSignal(str)

    def __init__(self, parent=None):
        super().__init__(parent)
        self.tasks: dict[str, ManagedTask] = {}
        self._next_id = 1
        self.load_config()

        # Resource monitoring timer
        self._resource_timer = QTimer()
        self._resource_timer.timeout.connect(self._collect_all_resources)
        self._resource_timer.start(2000)  # Every 2 seconds

    def _collect_all_resources(self):
        """Collect resources for all running tasks."""
        for task in self.tasks.values():
            if task.status == TaskStatus.RUNNING:
                task.collect_resources()

    def add_task(self, config: TaskConfig) -> str:
        task_id = f"task-{self._next_id}"
        self._next_id += 1

        task = ManagedTask(task_id, config)
        task.status_changed.connect(lambda tid: self.task_updated.emit(tid))
        self.tasks[task_id] = task

        self.save_config()
        self.task_added.emit(task_id)

        if config.auto_start:
            task.start()

        return task_id

    def remove_task(self, task_id: str):
        if task_id in self.tasks:
            self.tasks[task_id].stop()
            del self.tasks[task_id]
            self.save_config()
            self.task_removed.emit(task_id)

    def get_task(self, task_id: str) -> Optional[ManagedTask]:
        return self.tasks.get(task_id)

    def save_config(self):
        data = {
            "next_id": self._next_id,
            "tasks": {
                tid: task.config.to_dict()
                for tid, task in self.tasks.items()
            }
        }
        with open(CONFIG_FILE, "w") as f:
            json.dump(data, f, indent=2)

    def load_config(self):
        if not CONFIG_FILE.exists():
            return

        try:
            with open(CONFIG_FILE) as f:
                data = json.load(f)

            self._next_id = data.get("next_id", 1)

            for task_id, config_data in data.get("tasks", {}).items():
                config = TaskConfig.from_dict(config_data)
                task = ManagedTask(task_id, config)
                task.status_changed.connect(lambda tid: self.task_updated.emit(tid))
                self.tasks[task_id] = task

                if config.auto_start:
                    QTimer.singleShot(100, task.start)
        except Exception as e:
            print(f"Error loading config: {e}")

    def stop_all(self):
        for task in self.tasks.values():
            task.stop()

# =============================================================================
# UI Components
# =============================================================================

STYLE = """
QWidget {
    font-family: 'Inter', 'Segoe UI', sans-serif;
}

QFrame#TaskCard {
    background-color: #27272a;
    border: 1px solid #3f3f46;
    border-radius: 8px;
}

QFrame#TaskCard[status="running"] {
    border-color: #065f46;
}

QFrame#TaskCard[status="error"] {
    border-color: #7f1d1d;
}

QFrame#TaskCard[selected="true"] {
    border-color: #0891b2;
    background-color: #1e3a4d;
}

QPushButton {
    background-color: #3f3f46;
    border: none;
    border-radius: 4px;
    padding: 6px 12px;
    color: #e4e4e7;
    font-weight: 500;
}

QPushButton:hover {
    background-color: #52525b;
}

QPushButton#primary {
    background-color: #0891b2;
}

QPushButton#primary:hover {
    background-color: #06b6d4;
}

QPushButton#success {
    background-color: #059669;
}

QPushButton#success:hover {
    background-color: #10b981;
}

QPushButton#danger {
    background-color: #dc2626;
}

QPushButton#danger:hover {
    background-color: #ef4444;
}

QProgressBar {
    background-color: #27272a;
    border: none;
    border-radius: 2px;
    height: 4px;
}

QProgressBar::chunk {
    border-radius: 2px;
}

QLineEdit, QTextEdit {
    background-color: #18181b;
    border: 1px solid #3f3f46;
    border-radius: 4px;
    padding: 8px;
    color: #e4e4e7;
}

QLineEdit:focus, QTextEdit:focus {
    border-color: #0891b2;
}

QLabel {
    color: #e4e4e7;
}

QLabel#dim {
    color: #71717a;
}

QScrollArea {
    border: none;
    background: transparent;
}

QTextEdit#logView {
    font-family: 'JetBrains Mono', 'Fira Code', monospace;
    font-size: 11px;
    background-color: #09090b;
    color: #a1a1aa;
}
"""

class EnvVarsEditor(QWidget):
    """Widget for editing environment variables as key-value pairs."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setup_ui()

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(8)

        # Header with add button
        header = QHBoxLayout()
        header.addWidget(QLabel("Environment Variables"))
        header.addStretch()

        add_btn = QPushButton("+ Add Variable")
        add_btn.setFixedHeight(28)
        add_btn.clicked.connect(self.add_row)
        header.addWidget(add_btn)
        layout.addLayout(header)

        # Table for env vars
        self.table = QTableWidget(0, 3)
        self.table.setHorizontalHeaderLabels(["Variable", "Value", ""])
        self.table.horizontalHeader().setSectionResizeMode(0, QHeaderView.ResizeMode.Interactive)
        self.table.horizontalHeader().setSectionResizeMode(1, QHeaderView.ResizeMode.Stretch)
        self.table.horizontalHeader().setSectionResizeMode(2, QHeaderView.ResizeMode.Fixed)
        self.table.setColumnWidth(0, 150)
        self.table.setColumnWidth(2, 36)
        self.table.verticalHeader().setVisible(False)
        self.table.setSelectionBehavior(QAbstractItemView.SelectionBehavior.SelectRows)
        self.table.setMaximumHeight(150)
        self.table.setStyleSheet("""
            QTableWidget {
                background-color: #18181b;
                border: 1px solid #3f3f46;
                border-radius: 4px;
                gridline-color: #3f3f46;
            }
            QTableWidget::item {
                padding: 4px;
            }
            QHeaderView::section {
                background-color: #27272a;
                color: #a1a1aa;
                border: none;
                border-bottom: 1px solid #3f3f46;
                padding: 6px;
                font-weight: 500;
            }
        """)
        layout.addWidget(self.table)

        # Common env vars helper
        helper = QHBoxLayout()
        helper.addWidget(QLabel("Quick add:"))

        for name in ["PATH", "PYTHONPATH", "NODE_ENV", "DEBUG"]:
            btn = QPushButton(name)
            btn.setFixedHeight(24)
            btn.setStyleSheet("font-size: 11px; padding: 2px 8px;")
            btn.clicked.connect(lambda _, n=name: self.add_row(n))
            helper.addWidget(btn)

        helper.addStretch()
        layout.addLayout(helper)

    def add_row(self, key: str = ""):
        row = self.table.rowCount()
        self.table.insertRow(row)

        key_item = QTableWidgetItem(key if isinstance(key, str) else "")
        self.table.setItem(row, 0, key_item)
        self.table.setItem(row, 1, QTableWidgetItem(""))

        delete_btn = QPushButton("✕")
        delete_btn.setFixedSize(28, 28)
        delete_btn.setStyleSheet("color: #ef4444; background: transparent;")
        delete_btn.clicked.connect(lambda: self.remove_row(row))
        self.table.setCellWidget(row, 2, delete_btn)

        # Focus the key cell if empty
        if not key:
            self.table.setCurrentCell(row, 0)
            self.table.editItem(key_item)

    def remove_row(self, row: int):
        # Find actual row index (may have shifted)
        btn = self.sender()
        for r in range(self.table.rowCount()):
            if self.table.cellWidget(r, 2) == btn:
                self.table.removeRow(r)
                break

    def get_env_vars(self) -> dict:
        env = {}
        for row in range(self.table.rowCount()):
            key_item = self.table.item(row, 0)
            val_item = self.table.item(row, 1)
            if key_item and val_item:
                key = key_item.text().strip()
                val = val_item.text().strip()
                if key:
                    env[key] = val
        return env

    def set_env_vars(self, env: dict):
        self.table.setRowCount(0)
        for key, value in env.items():
            row = self.table.rowCount()
            self.table.insertRow(row)
            self.table.setItem(row, 0, QTableWidgetItem(key))
            self.table.setItem(row, 1, QTableWidgetItem(value))

            delete_btn = QPushButton("✕")
            delete_btn.setFixedSize(28, 28)
            delete_btn.setStyleSheet("color: #ef4444; background: transparent;")
            delete_btn.clicked.connect(lambda _, r=row: self.remove_row(r))
            self.table.setCellWidget(row, 2, delete_btn)


class DirectorySelector(QWidget):
    """Widget for selecting a working directory with visual feedback."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setup_ui()

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(8)

        # Input row
        input_layout = QHBoxLayout()

        self.dir_input = QLineEdit()
        self.dir_input.setPlaceholderText("Leave empty for current directory")
        self.dir_input.textChanged.connect(self.validate_directory)
        input_layout.addWidget(self.dir_input)

        browse_btn = QPushButton("📁 Browse")
        browse_btn.setFixedWidth(100)
        browse_btn.clicked.connect(self.browse_directory)
        input_layout.addWidget(browse_btn)

        home_btn = QPushButton("🏠")
        home_btn.setFixedWidth(36)
        home_btn.setToolTip("Home directory")
        home_btn.clicked.connect(lambda: self.set_directory(str(Path.home())))
        input_layout.addWidget(home_btn)

        layout.addLayout(input_layout)

        # Status/info row
        self.status_label = QLabel()
        self.status_label.setStyleSheet("font-size: 11px;")
        layout.addWidget(self.status_label)

        # Recent/common directories
        recent_layout = QHBoxLayout()
        recent_layout.addWidget(QLabel("Quick:"))

        quick_dirs = [
            ("Home", str(Path.home())),
            ("Projects", str(Path.home() / "Projects")),
            ("Documents", str(Path.home() / "Documents")),
            ("/tmp", "/tmp"),
        ]

        for name, path in quick_dirs:
            if Path(path).exists():
                btn = QPushButton(name)
                btn.setFixedHeight(24)
                btn.setStyleSheet("font-size: 11px; padding: 2px 8px;")
                btn.setToolTip(path)
                btn.clicked.connect(lambda _, p=path: self.set_directory(p))
                recent_layout.addWidget(btn)

        recent_layout.addStretch()
        layout.addLayout(recent_layout)

    def browse_directory(self):
        start_dir = self.dir_input.text() or str(Path.home())
        dir_path = QFileDialog.getExistingDirectory(
            self,
            "Select Working Directory",
            start_dir,
            QFileDialog.Option.ShowDirsOnly | QFileDialog.Option.DontResolveSymlinks
        )
        if dir_path:
            self.set_directory(dir_path)

    def set_directory(self, path: str):
        self.dir_input.setText(path)
        self.validate_directory()

    def validate_directory(self):
        path = self.dir_input.text().strip()

        if not path:
            self.status_label.setText("ℹ️ Will use current working directory")
            self.status_label.setStyleSheet("color: #71717a; font-size: 11px;")
            return

        # Expand ~ and env vars
        expanded = os.path.expanduser(os.path.expandvars(path))

        if Path(expanded).exists():
            if Path(expanded).is_dir():
                # Count files for info
                try:
                    items = list(Path(expanded).iterdir())
                    file_count = len([f for f in items if f.is_file()])
                    dir_count = len([f for f in items if f.is_dir()])
                    self.status_label.setText(f"✓ Valid directory ({dir_count} folders, {file_count} files)")
                    self.status_label.setStyleSheet("color: #4ade80; font-size: 11px;")
                except PermissionError:
                    self.status_label.setText("⚠️ Permission denied to list contents")
                    self.status_label.setStyleSheet("color: #fbbf24; font-size: 11px;")
            else:
                self.status_label.setText("⚠️ Path is a file, not a directory")
                self.status_label.setStyleSheet("color: #fbbf24; font-size: 11px;")
        else:
            self.status_label.setText("❌ Directory does not exist")
            self.status_label.setStyleSheet("color: #f87171; font-size: 11px;")

    def get_directory(self) -> str:
        return self.dir_input.text().strip()

    def set_text(self, text: str):
        self.dir_input.setText(text)
        self.validate_directory()


class AddTaskDialog(QDialog):
    """Dialog for adding/editing a task with full configuration."""

    def __init__(self, parent=None, edit_config: Optional[TaskConfig] = None):
        super().__init__(parent)
        self.edit_mode = edit_config is not None
        self.setWindowTitle("Edit Task" if self.edit_mode else "Add New Task")
        self.setMinimumWidth(550)
        self.setMinimumHeight(500)
        self.setup_ui()

        if edit_config:
            self.load_config(edit_config)

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setSpacing(16)

        # Basic info section
        basic_group = QGroupBox("Basic Configuration")
        basic_layout = QFormLayout(basic_group)
        basic_layout.setSpacing(12)

        self.name_input = QLineEdit()
        self.name_input.setPlaceholderText("e.g., dev-server, ai-agent, file-watcher")
        basic_layout.addRow("Task Name:", self.name_input)

        self.command_input = QLineEdit()
        self.command_input.setPlaceholderText("e.g., python server.py --port 8080")
        self.command_input.setStyleSheet("font-family: monospace;")
        basic_layout.addRow("Command:", self.command_input)

        layout.addWidget(basic_group)

        # Working directory section
        dir_group = QGroupBox("Working Directory")
        dir_layout = QVBoxLayout(dir_group)
        self.dir_selector = DirectorySelector()
        dir_layout.addWidget(self.dir_selector)
        layout.addWidget(dir_group)

        # Environment variables section
        env_group = QGroupBox("Environment Variables")
        env_layout = QVBoxLayout(env_group)
        self.env_editor = EnvVarsEditor()
        env_layout.addWidget(self.env_editor)
        layout.addWidget(env_group)

        # Options section
        options_group = QGroupBox("Options")
        options_layout = QVBoxLayout(options_group)

        checkbox_row = QHBoxLayout()
        self.auto_start = QCheckBox("Auto-start when Task Runner launches")
        self.auto_restart = QCheckBox("Auto-restart on failure (5s delay)")
        checkbox_row.addWidget(self.auto_start)
        checkbox_row.addWidget(self.auto_restart)
        checkbox_row.addStretch()
        options_layout.addLayout(checkbox_row)

        layout.addWidget(options_group)

        layout.addStretch()

        # Buttons
        btn_layout = QHBoxLayout()
        btn_layout.addStretch()

        cancel_btn = QPushButton("Cancel")
        cancel_btn.clicked.connect(self.reject)
        btn_layout.addWidget(cancel_btn)

        save_btn = QPushButton("Save Task" if self.edit_mode else "Add Task")
        save_btn.setObjectName("primary")
        save_btn.clicked.connect(self.validate_and_accept)
        btn_layout.addWidget(save_btn)

        layout.addLayout(btn_layout)

    def validate_and_accept(self):
        name = self.name_input.text().strip()
        command = self.command_input.text().strip()

        if not name:
            QMessageBox.warning(self, "Validation Error", "Please enter a task name.")
            self.name_input.setFocus()
            return

        if not command:
            QMessageBox.warning(self, "Validation Error", "Please enter a command.")
            self.command_input.setFocus()
            return

        # Validate directory if specified
        dir_path = self.dir_selector.get_directory()
        if dir_path:
            expanded = os.path.expanduser(os.path.expandvars(dir_path))
            if not Path(expanded).is_dir():
                reply = QMessageBox.question(
                    self, "Directory Not Found",
                    f"The directory '{dir_path}' does not exist.\n\nContinue anyway?",
                    QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
                )
                if reply == QMessageBox.StandardButton.No:
                    return

        self.accept()

    def load_config(self, config: TaskConfig):
        self.name_input.setText(config.name)
        self.command_input.setText(config.command)
        self.dir_selector.set_text(config.working_dir)
        self.auto_start.setChecked(config.auto_start)
        self.auto_restart.setChecked(config.auto_restart)
        self.env_editor.set_env_vars(config.env_vars)

    def get_config(self) -> Optional[TaskConfig]:
        name = self.name_input.text().strip()
        command = self.command_input.text().strip()

        if not name or not command:
            return None

        return TaskConfig(
            name=name,
            command=command,
            working_dir=self.dir_selector.get_directory(),
            auto_start=self.auto_start.isChecked(),
            auto_restart=self.auto_restart.isChecked(),
            env_vars=self.env_editor.get_env_vars()
        )


class ParameterWidget(QWidget):
    """Widget for editing a single parameter based on its type."""

    value_changed = pyqtSignal()

    def __init__(self, param_def: ParameterDef, parent=None):
        super().__init__(parent)
        self.param_def = param_def
        self.setup_ui()

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(4)

        # Label row
        label_row = QHBoxLayout()
        label = QLabel(self.param_def.label)
        if self.param_def.required:
            label.setText(f"{self.param_def.label} *")
            label.setStyleSheet("font-weight: bold;")
        label_row.addWidget(label)
        label_row.addStretch()
        layout.addLayout(label_row)

        # Input widget based on type
        if self.param_def.param_type == ParameterType.TEXT:
            self.input = QTextEdit()
            self.input.setPlaceholderText(self.param_def.placeholder or "")
            self.input.setMaximumHeight(80)
            self.input.textChanged.connect(self.value_changed.emit)
        elif self.param_def.param_type == ParameterType.DIRECTORY:
            container = QWidget()
            h_layout = QHBoxLayout(container)
            h_layout.setContentsMargins(0, 0, 0, 0)
            self.input = QLineEdit()
            self.input.setPlaceholderText(self.param_def.placeholder or "")
            self.input.textChanged.connect(self.value_changed.emit)
            h_layout.addWidget(self.input)
            browse_btn = QPushButton("📁")
            browse_btn.setFixedWidth(36)
            browse_btn.clicked.connect(self._browse_directory)
            h_layout.addWidget(browse_btn)
            layout.addWidget(container)
            if self.param_def.help_text:
                help_label = QLabel(self.param_def.help_text)
                help_label.setStyleSheet("color: #71717a; font-size: 11px;")
                layout.addWidget(help_label)
            return
        elif self.param_def.param_type == ParameterType.FILE:
            container = QWidget()
            h_layout = QHBoxLayout(container)
            h_layout.setContentsMargins(0, 0, 0, 0)
            self.input = QLineEdit()
            self.input.setPlaceholderText(self.param_def.placeholder or "")
            self.input.textChanged.connect(self.value_changed.emit)
            h_layout.addWidget(self.input)
            browse_btn = QPushButton("📄")
            browse_btn.setFixedWidth(36)
            browse_btn.clicked.connect(self._browse_file)
            h_layout.addWidget(browse_btn)
            layout.addWidget(container)
            if self.param_def.help_text:
                help_label = QLabel(self.param_def.help_text)
                help_label.setStyleSheet("color: #71717a; font-size: 11px;")
                layout.addWidget(help_label)
            return
        elif self.param_def.param_type == ParameterType.SELECT:
            self.input = QComboBox()
            self.input.addItem("")  # Empty option
            if self.param_def.options:
                self.input.addItems(self.param_def.options)
            if self.param_def.default:
                idx = self.input.findText(self.param_def.default)
                if idx >= 0:
                    self.input.setCurrentIndex(idx)
            self.input.currentTextChanged.connect(self.value_changed.emit)
        elif self.param_def.param_type == ParameterType.BOOL:
            self.input = QCheckBox(self.param_def.help_text or "")
            if self.param_def.default == "true":
                self.input.setChecked(True)
            self.input.stateChanged.connect(self.value_changed.emit)
            layout.addWidget(self.input)
            return
        elif self.param_def.param_type == ParameterType.NUMBER:
            self.input = QSpinBox()
            self.input.setRange(0, 999999)
            if self.param_def.default:
                self.input.setValue(int(self.param_def.default))
            self.input.valueChanged.connect(self.value_changed.emit)
        else:  # STRING
            self.input = QLineEdit()
            self.input.setPlaceholderText(self.param_def.placeholder or "")
            if self.param_def.default:
                self.input.setText(self.param_def.default)
            self.input.textChanged.connect(self.value_changed.emit)

        layout.addWidget(self.input)

        # Help text
        if self.param_def.help_text and self.param_def.param_type != ParameterType.BOOL:
            help_label = QLabel(self.param_def.help_text)
            help_label.setStyleSheet("color: #71717a; font-size: 11px;")
            layout.addWidget(help_label)

    def _browse_directory(self):
        path = QFileDialog.getExistingDirectory(self, "Select Directory", str(Path.home()))
        if path:
            self.input.setText(path)

    def _browse_file(self):
        path, _ = QFileDialog.getOpenFileName(self, "Select File", str(Path.home()))
        if path:
            self.input.setText(path)

    def get_value(self):
        if self.param_def.param_type == ParameterType.TEXT:
            return self.input.toPlainText().strip()
        elif self.param_def.param_type == ParameterType.BOOL:
            return self.input.isChecked()
        elif self.param_def.param_type == ParameterType.NUMBER:
            return self.input.value()
        elif self.param_def.param_type == ParameterType.SELECT:
            return self.input.currentText()
        else:
            return self.input.text().strip()

    def set_value(self, value):
        if self.param_def.param_type == ParameterType.TEXT:
            self.input.setPlainText(str(value) if value else "")
        elif self.param_def.param_type == ParameterType.BOOL:
            self.input.setChecked(bool(value))
        elif self.param_def.param_type == ParameterType.NUMBER:
            self.input.setValue(int(value) if value else 0)
        elif self.param_def.param_type == ParameterType.SELECT:
            idx = self.input.findText(str(value) if value else "")
            if idx >= 0:
                self.input.setCurrentIndex(idx)
        else:
            self.input.setText(str(value) if value else "")


class CreateAgentDialog(QDialog):
    """Dialog for creating/editing a saved agent template."""

    def __init__(self, parent=None, edit_template: Optional[AgentTemplate] = None):
        super().__init__(parent)
        self.edit_template = edit_template
        self.param_widgets: dict[str, ParameterWidget] = {}
        self.current_profile: Optional[AgentProfile] = None
        self.setWindowTitle("Edit Agent" if edit_template else "Create Agent")
        self.setMinimumWidth(600)
        self.setMinimumHeight(550)
        self.setup_ui()

        # If editing, load existing template
        if edit_template:
            self._load_template(edit_template)

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setSpacing(16)

        # Agent name
        name_group = QGroupBox("Agent Name")
        name_layout = QHBoxLayout(name_group)
        self.name_input = QLineEdit()
        self.name_input.setPlaceholderText("e.g., My Goose Agent, Claude for Web Dev...")
        name_layout.addWidget(self.name_input)

        self.icon_input = QLineEdit()
        self.icon_input.setPlaceholderText("🤖")
        self.icon_input.setMaximumWidth(50)
        self.icon_input.setToolTip("Icon (emoji)")
        name_layout.addWidget(self.icon_input)
        layout.addWidget(name_group)

        # Agent type selector
        type_group = QGroupBox("Base Agent Type")
        type_layout = QVBoxLayout(type_group)

        selector_row = QHBoxLayout()
        self.profile_combo = QComboBox()
        self.profile_combo.setMinimumHeight(36)
        self._populate_profiles()
        self.profile_combo.currentIndexChanged.connect(self._on_profile_changed)
        selector_row.addWidget(self.profile_combo, 1)

        manage_btn = QPushButton("Manage Profiles...")
        manage_btn.clicked.connect(self._open_profile_manager)
        selector_row.addWidget(manage_btn)
        type_layout.addLayout(selector_row)

        # Agent description
        self.description_label = QLabel()
        self.description_label.setStyleSheet("color: #a1a1aa; font-style: italic;")
        self.description_label.setWordWrap(True)
        type_layout.addWidget(self.description_label)

        # Engine availability check
        self.availability_label = QLabel()
        self.availability_label.setStyleSheet("font-size: 11px;")
        type_layout.addWidget(self.availability_label)

        layout.addWidget(type_group)

        # System prompt
        system_group = QGroupBox("System Prompt (optional)")
        system_layout = QVBoxLayout(system_group)
        self.system_prompt_input = QTextEdit()
        self.system_prompt_input.setPlaceholderText(
            "Instructions that will be given to the agent before each task...\n"
            "e.g., 'You are a Python expert. Always write clean, well-documented code.'"
        )
        self.system_prompt_input.setMaximumHeight(80)
        system_layout.addWidget(self.system_prompt_input)
        layout.addWidget(system_group)

        # Default parameters scroll area
        params_group = QGroupBox("Default Configuration (prompt will be asked at start)")
        params_layout = QVBoxLayout(params_group)

        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        scroll.setStyleSheet("QScrollArea { border: none; background: transparent; }")
        scroll.setMaximumHeight(220)

        self.params_container = QWidget()
        self.params_layout = QVBoxLayout(self.params_container)
        self.params_layout.setContentsMargins(0, 0, 0, 0)
        self.params_layout.setSpacing(12)
        self.params_layout.addStretch()

        scroll.setWidget(self.params_container)
        params_layout.addWidget(scroll)
        layout.addWidget(params_group)

        # Options
        options_row = QHBoxLayout()
        self.auto_restart = QCheckBox("Auto-restart on failure")
        options_row.addWidget(self.auto_restart)
        options_row.addStretch()
        layout.addLayout(options_row)

        layout.addStretch()

        # Buttons
        btn_layout = QHBoxLayout()
        btn_layout.addStretch()

        cancel_btn = QPushButton("Cancel")
        cancel_btn.clicked.connect(self.reject)
        btn_layout.addWidget(cancel_btn)

        save_btn = QPushButton("💾 Save Agent")
        save_btn.setObjectName("primary")
        save_btn.clicked.connect(self._validate_and_accept)
        btn_layout.addWidget(save_btn)

        layout.addLayout(btn_layout)

        # Initialize with first profile
        if self.profile_combo.count() > 0:
            self._on_profile_changed(0)

    def _populate_profiles(self):
        self.profile_combo.clear()
        for profile in agent_profile_manager.get_all_profiles():
            self.profile_combo.addItem(f"{profile.icon} {profile.name}", profile.id)

    def _select_profile_by_id(self, profile_id: str):
        for i in range(self.profile_combo.count()):
            if self.profile_combo.itemData(i) == profile_id:
                self.profile_combo.setCurrentIndex(i)
                break

    def _on_profile_changed(self, index: int):
        profile_id = self.profile_combo.itemData(index)
        if not profile_id:
            return

        profile = agent_profile_manager.get_profile(profile_id)
        if not profile:
            return

        self.current_profile = profile
        self.description_label.setText(profile.description)

        # Check engine availability
        self._check_engine_availability(profile)

        # Rebuild parameter widgets (excluding prompt - that's asked at start)
        self._rebuild_parameters(profile)

        # Auto-fill name if empty
        if not self.name_input.text():
            self.name_input.setText(f"My {profile.name}")
        if not self.icon_input.text():
            self.icon_input.setText(profile.icon)

    def _check_engine_availability(self, profile: AgentProfile):
        engine = profile.engine
        if not engine or profile.id == "custom":
            self.availability_label.setText("")
            return

        import shutil
        if shutil.which(engine):
            self.availability_label.setText(f"✓ {engine} found")
            self.availability_label.setStyleSheet("color: #4ade80; font-size: 11px;")
        else:
            self.availability_label.setText(f"⚠ {engine} not found - install it first")
            self.availability_label.setStyleSheet("color: #fbbf24; font-size: 11px;")

    def _rebuild_parameters(self, profile: AgentProfile):
        # Clear existing
        for widget in self.param_widgets.values():
            widget.deleteLater()
        self.param_widgets.clear()

        while self.params_layout.count() > 0:
            item = self.params_layout.takeAt(0)
            if item.widget():
                item.widget().deleteLater()

        # Add parameter widgets, but skip prompt (asked at run time)
        for param_def in profile.parameters:
            if param_def.key == "prompt" or param_def.key == "message":
                continue  # Skip prompt - it's asked when starting
            widget = ParameterWidget(param_def)
            self.param_widgets[param_def.key] = widget
            self.params_layout.addWidget(widget)

        self.params_layout.addStretch()

    def _load_template(self, template: AgentTemplate):
        self.name_input.setText(template.name)
        self.icon_input.setText(template.icon)
        self.system_prompt_input.setPlainText(template.system_prompt)
        self.auto_restart.setChecked(template.auto_restart)

        # Select the profile
        self._select_profile_by_id(template.profile_id)

        # Wait for profile to load, then set parameter values
        QTimer.singleShot(100, lambda: self._apply_template_params(template))

    def _apply_template_params(self, template: AgentTemplate):
        for key, value in template.default_parameters.items():
            if key in self.param_widgets:
                self.param_widgets[key].set_value(value)

    def _get_parameters(self) -> dict:
        params = {}
        for key, widget in self.param_widgets.items():
            params[key] = widget.get_value()
        return params

    def _validate_and_accept(self):
        name = self.name_input.text().strip()
        if not name:
            QMessageBox.warning(self, "Validation Error", "Please enter a name for this agent.")
            self.name_input.setFocus()
            return

        if not self.current_profile:
            QMessageBox.warning(self, "Validation Error", "Please select a base agent type.")
            return

        # Validate directory if specified
        params = self._get_parameters()
        directory = params.get("directory", "")
        if directory:
            expanded = os.path.expanduser(os.path.expandvars(directory))
            if not Path(expanded).is_dir():
                reply = QMessageBox.question(
                    self, "Directory Not Found",
                    f"The directory '{directory}' does not exist.\n\nContinue anyway?",
                    QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
                )
                if reply == QMessageBox.StandardButton.No:
                    return

        self.accept()

    def _open_profile_manager(self):
        dialog = AgentProfileEditorDialog(self)
        if dialog.exec() == QDialog.DialogCode.Accepted:
            self._populate_profiles()
            if self.current_profile:
                self._select_profile_by_id(self.current_profile.id)

    def get_template(self) -> Optional[AgentTemplate]:
        if not self.current_profile:
            return None

        name = self.name_input.text().strip()
        if not name:
            return None

        params = self._get_parameters()
        directory = params.get("directory", "")

        return AgentTemplate(
            id=self.edit_template.id if self.edit_template else "",
            name=name,
            profile_id=self.current_profile.id,
            default_directory=directory,
            system_prompt=self.system_prompt_input.toPlainText().strip(),
            default_parameters=params,
            auto_restart=self.auto_restart.isChecked(),
            icon=self.icon_input.text().strip() or "🤖",
        )


class QuickStartAgentDialog(QDialog):
    """Quick dialog to start a configured agent with a prompt."""

    def __init__(self, template: AgentTemplate, parent=None, default_directory: str = None):
        super().__init__(parent)
        self.template = template
        self.profile = agent_profile_manager.get_profile(template.profile_id)
        self._override_directory = default_directory  # Directory passed from file manager
        self.setWindowTitle(f"Start {template.name}")
        self.setMinimumWidth(500)
        self.setup_ui()

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setSpacing(16)

        # Agent info header
        header = QHBoxLayout()
        icon_label = QLabel(self.template.icon)
        icon_label.setStyleSheet("font-size: 24px;")
        header.addWidget(icon_label)

        info = QVBoxLayout()
        name_label = QLabel(self.template.name)
        name_label.setStyleSheet("font-weight: bold; font-size: 14px;")
        info.addWidget(name_label)

        if self.profile:
            type_label = QLabel(f"Based on {self.profile.name}")
            type_label.setStyleSheet("color: #71717a; font-size: 11px;")
            info.addWidget(type_label)
        header.addLayout(info)
        header.addStretch()
        layout.addLayout(header)

        # Working directory (can override default)
        dir_group = QGroupBox("Working Directory")
        dir_layout = QHBoxLayout(dir_group)

        self.dir_input = QLineEdit()
        # Use override directory (from file manager) if provided, else use template default
        default_dir = self._override_directory or self.template.default_directory
        self.dir_input.setText(default_dir)
        self.dir_input.setPlaceholderText("Leave empty to use default")
        dir_layout.addWidget(self.dir_input)

        browse_btn = QPushButton("📁")
        browse_btn.setFixedWidth(36)
        browse_btn.clicked.connect(self._browse_directory)
        dir_layout.addWidget(browse_btn)
        layout.addWidget(dir_group)

        # Prompt input
        prompt_group = QGroupBox("Task / Prompt *")
        prompt_layout = QVBoxLayout(prompt_group)

        self.prompt_input = QTextEdit()
        self.prompt_input.setPlaceholderText("Describe what you want the agent to do...")
        self.prompt_input.setMinimumHeight(120)
        prompt_layout.addWidget(self.prompt_input)
        layout.addWidget(prompt_group)

        # Command preview
        preview_group = QGroupBox("Command Preview")
        preview_layout = QVBoxLayout(preview_group)
        self.command_preview = QLabel()
        self.command_preview.setStyleSheet("""
            background-color: #18181b;
            padding: 8px;
            border-radius: 4px;
            font-family: monospace;
            font-size: 11px;
            color: #a1a1aa;
        """)
        self.command_preview.setWordWrap(True)
        preview_layout.addWidget(self.command_preview)
        layout.addWidget(preview_group)

        self._update_preview()
        self.dir_input.textChanged.connect(self._update_preview)
        self.prompt_input.textChanged.connect(self._update_preview)

        layout.addStretch()

        # Buttons
        btn_layout = QHBoxLayout()
        btn_layout.addStretch()

        cancel_btn = QPushButton("Cancel")
        cancel_btn.clicked.connect(self.reject)
        btn_layout.addWidget(cancel_btn)

        start_btn = QPushButton("▶ Start Agent")
        start_btn.setObjectName("success")
        start_btn.clicked.connect(self._validate_and_accept)
        btn_layout.addWidget(start_btn)

        layout.addLayout(btn_layout)

    def _browse_directory(self):
        start_dir = self.dir_input.text() or str(Path.home())
        path = QFileDialog.getExistingDirectory(self, "Select Directory", start_dir)
        if path:
            self.dir_input.setText(path)

    def _update_preview(self):
        if not self.profile:
            return

        params = dict(self.template.default_parameters)
        directory = self.dir_input.text().strip() or self.template.default_directory
        prompt = self.prompt_input.toPlainText().strip()

        # Add system prompt from template
        if self.template.system_prompt:
            for param_def in self.profile.parameters:
                if param_def.key == "system_prompt":
                    params["system_prompt"] = self.template.system_prompt
                    break

        # Add prompt to params
        if prompt:
            # Find the prompt key for this profile
            for param_def in self.profile.parameters:
                if param_def.key in ("prompt", "message"):
                    params[param_def.key] = prompt
                    break

        params["directory"] = directory

        if self.profile.id == "custom":
            engine = params.get("engine", "")
            args = params.get("args", "")
            cmd = f"{engine} {args}".strip()
        else:
            cmd = self.profile.build_command(params)

        if directory:
            cmd = f"cd {os.path.expanduser(directory)} && {cmd}"

        # Truncate for preview
        if len(cmd) > 200:
            cmd = cmd[:200] + "..."

        self.command_preview.setText(cmd)

    def _validate_and_accept(self):
        prompt = self.prompt_input.toPlainText().strip()
        if not prompt:
            QMessageBox.warning(self, "Validation Error", "Please enter a prompt/task description.")
            self.prompt_input.setFocus()
            return

        directory = self.dir_input.text().strip() or self.template.default_directory
        if directory:
            expanded = os.path.expanduser(os.path.expandvars(directory))
            if not Path(expanded).is_dir():
                reply = QMessageBox.question(
                    self, "Directory Not Found",
                    f"The directory '{directory}' does not exist.\n\nContinue anyway?",
                    QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
                )
                if reply == QMessageBox.StandardButton.No:
                    return

        self.accept()

    def get_task_config(self) -> Optional[TaskConfig]:
        if not self.profile:
            return None

        params = dict(self.template.default_parameters)
        directory = self.dir_input.text().strip() or self.template.default_directory
        prompt = self.prompt_input.toPlainText().strip()

        # Add system prompt from template if defined
        if self.template.system_prompt:
            # Check if profile supports system_prompt parameter
            for param_def in self.profile.parameters:
                if param_def.key == "system_prompt":
                    params["system_prompt"] = self.template.system_prompt
                    break

        # Add prompt to params
        for param_def in self.profile.parameters:
            if param_def.key in ("prompt", "message"):
                params[param_def.key] = prompt
                break

        params["directory"] = directory

        # Build command
        if self.profile.id == "custom":
            engine = params.get("engine", "")
            args = params.get("args", "")
            command = f"{engine} {args}".strip()
        else:
            command = self.profile.build_command(params)

        # Expand directory
        if directory:
            directory = os.path.expanduser(os.path.expandvars(directory))

        # Generate name with prompt preview
        prompt_preview = prompt[:30] + "..." if len(prompt) > 30 else prompt
        name = f"{self.template.icon} {self.template.name}"

        # Get environment variables
        env_vars = self.profile.get_env_vars(params)

        # Mark template as used
        agent_template_manager.mark_used(self.template.id)

        return TaskConfig(
            name=name,
            command=command,
            working_dir=directory,
            auto_start=False,
            auto_restart=self.template.auto_restart,
            env_vars=env_vars,
            agent_profile_id=self.profile.id,
            agent_parameters=params,
            session_id=None,
        )

    def get_prompt(self) -> str:
        return self.prompt_input.toPlainText().strip()


class AgentProfileEditorDialog(QDialog):
    """Dialog for managing custom agent profiles."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setWindowTitle("Manage Agent Profiles")
        self.setMinimumWidth(700)
        self.setMinimumHeight(500)
        self.setup_ui()
        self._load_profiles()

    def setup_ui(self):
        layout = QHBoxLayout(self)

        # Left: Profile list
        left_panel = QVBoxLayout()

        list_label = QLabel("Agent Profiles")
        list_label.setStyleSheet("font-weight: bold;")
        left_panel.addWidget(list_label)

        self.profile_list = QTableWidget(0, 2)
        self.profile_list.setHorizontalHeaderLabels(["Name", "Type"])
        self.profile_list.horizontalHeader().setSectionResizeMode(0, QHeaderView.ResizeMode.Stretch)
        self.profile_list.horizontalHeader().setSectionResizeMode(1, QHeaderView.ResizeMode.Fixed)
        self.profile_list.setColumnWidth(1, 80)
        self.profile_list.setSelectionBehavior(QAbstractItemView.SelectionBehavior.SelectRows)
        self.profile_list.setSelectionMode(QAbstractItemView.SelectionMode.SingleSelection)
        self.profile_list.verticalHeader().setVisible(False)
        self.profile_list.itemSelectionChanged.connect(self._on_selection_changed)
        left_panel.addWidget(self.profile_list)

        btn_row = QHBoxLayout()
        add_btn = QPushButton("+ New Profile")
        add_btn.clicked.connect(self._add_profile)
        btn_row.addWidget(add_btn)

        self.delete_btn = QPushButton("Delete")
        self.delete_btn.setObjectName("danger")
        self.delete_btn.setEnabled(False)
        self.delete_btn.clicked.connect(self._delete_profile)
        btn_row.addWidget(self.delete_btn)
        left_panel.addLayout(btn_row)

        layout.addLayout(left_panel, 1)

        # Right: Profile editor
        right_panel = QVBoxLayout()

        editor_label = QLabel("Edit Profile")
        editor_label.setStyleSheet("font-weight: bold;")
        right_panel.addWidget(editor_label)

        form = QFormLayout()

        self.name_input = QLineEdit()
        self.name_input.setPlaceholderText("My Custom Agent")
        form.addRow("Name:", self.name_input)

        self.engine_input = QLineEdit()
        self.engine_input.setPlaceholderText("my-agent-cli")
        form.addRow("Engine/Binary:", self.engine_input)

        self.description_input = QLineEdit()
        self.description_input.setPlaceholderText("Description of what this agent does")
        form.addRow("Description:", self.description_input)

        self.icon_input = QLineEdit()
        self.icon_input.setPlaceholderText("🤖")
        self.icon_input.setMaximumWidth(60)
        form.addRow("Icon:", self.icon_input)

        self.supports_sessions = QCheckBox("Supports session resume")
        form.addRow("", self.supports_sessions)

        self.session_flag_input = QLineEdit()
        self.session_flag_input.setPlaceholderText("--resume")
        form.addRow("Session Flag:", self.session_flag_input)

        right_panel.addLayout(form)

        # Parameters editor (simplified - just show as JSON for now)
        params_label = QLabel("Parameters (JSON):")
        right_panel.addWidget(params_label)

        self.params_editor = QTextEdit()
        self.params_editor.setPlaceholderText('[\n  {"key": "directory", "label": "Directory", "param_type": "directory", "required": true}\n]')
        self.params_editor.setStyleSheet("font-family: monospace;")
        right_panel.addWidget(self.params_editor)

        save_btn = QPushButton("Save Profile")
        save_btn.setObjectName("primary")
        save_btn.clicked.connect(self._save_profile)
        right_panel.addWidget(save_btn)

        layout.addLayout(right_panel, 2)

        # Bottom buttons
        close_btn = QPushButton("Close")
        close_btn.clicked.connect(self.accept)

        self.selected_profile_id: Optional[str] = None

    def _load_profiles(self):
        self.profile_list.setRowCount(0)
        for profile in agent_profile_manager.get_all_profiles():
            row = self.profile_list.rowCount()
            self.profile_list.insertRow(row)

            name_item = QTableWidgetItem(f"{profile.icon} {profile.name}")
            name_item.setData(Qt.ItemDataRole.UserRole, profile.id)
            self.profile_list.setItem(row, 0, name_item)

            type_item = QTableWidgetItem("Built-in" if profile.builtin else "Custom")
            type_item.setForeground(QColor("#71717a") if profile.builtin else QColor("#4ade80"))
            self.profile_list.setItem(row, 1, type_item)

    def _on_selection_changed(self):
        selected = self.profile_list.selectedItems()
        if not selected:
            self.selected_profile_id = None
            self.delete_btn.setEnabled(False)
            return

        profile_id = selected[0].data(Qt.ItemDataRole.UserRole)
        profile = agent_profile_manager.get_profile(profile_id)
        if not profile:
            return

        self.selected_profile_id = profile_id
        self.delete_btn.setEnabled(not profile.builtin)

        # Load into editor
        self.name_input.setText(profile.name)
        self.engine_input.setText(profile.engine)
        self.description_input.setText(profile.description)
        self.icon_input.setText(profile.icon)
        self.supports_sessions.setChecked(profile.supports_sessions)
        self.session_flag_input.setText(profile.session_flag or "")

        # Parameters as JSON
        params_json = json.dumps([p.to_dict() for p in profile.parameters], indent=2)
        self.params_editor.setPlainText(params_json)

        # Disable editing for built-in
        is_editable = not profile.builtin
        self.name_input.setEnabled(is_editable)
        self.engine_input.setEnabled(is_editable)
        self.description_input.setEnabled(is_editable)
        self.icon_input.setEnabled(is_editable)
        self.supports_sessions.setEnabled(is_editable)
        self.session_flag_input.setEnabled(is_editable)
        self.params_editor.setEnabled(is_editable)

    def _add_profile(self):
        # Create new blank profile
        new_profile = AgentProfile(
            id=f"custom-{datetime.now().strftime('%Y%m%d%H%M%S')}",
            name="New Agent",
            engine="",
            description="Custom agent configuration",
            parameters=[
                ParameterDef(
                    key="directory",
                    label="Working Directory",
                    param_type=ParameterType.DIRECTORY,
                ),
                ParameterDef(
                    key="prompt",
                    label="Prompt",
                    param_type=ParameterType.TEXT,
                ),
            ],
            builtin=False,
            icon="🤖",
        )
        agent_profile_manager.add_profile(new_profile)
        self._load_profiles()

        # Select the new profile
        for row in range(self.profile_list.rowCount()):
            item = self.profile_list.item(row, 0)
            if item and item.data(Qt.ItemDataRole.UserRole) == new_profile.id:
                self.profile_list.selectRow(row)
                break

    def _delete_profile(self):
        if not self.selected_profile_id:
            return

        profile = agent_profile_manager.get_profile(self.selected_profile_id)
        if not profile or profile.builtin:
            return

        reply = QMessageBox.question(
            self, "Delete Profile",
            f"Delete the profile '{profile.name}'?",
            QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
        )
        if reply == QMessageBox.StandardButton.Yes:
            agent_profile_manager.delete_profile(self.selected_profile_id)
            self._load_profiles()

    def _save_profile(self):
        if not self.selected_profile_id:
            return

        profile = agent_profile_manager.get_profile(self.selected_profile_id)
        if not profile or profile.builtin:
            return

        # Parse parameters JSON
        try:
            params_data = json.loads(self.params_editor.toPlainText())
            parameters = [ParameterDef.from_dict(p) for p in params_data]
        except (json.JSONDecodeError, KeyError) as e:
            QMessageBox.warning(self, "Invalid JSON", f"Error parsing parameters: {e}")
            return

        # Update profile
        updated = AgentProfile(
            id=self.selected_profile_id,
            name=self.name_input.text().strip() or "Unnamed",
            engine=self.engine_input.text().strip(),
            description=self.description_input.text().strip(),
            parameters=parameters,
            supports_sessions=self.supports_sessions.isChecked(),
            session_flag=self.session_flag_input.text().strip() or None,
            builtin=False,
            icon=self.icon_input.text().strip() or "🤖",
        )
        agent_profile_manager.update_profile(updated)
        self._load_profiles()

        QMessageBox.information(self, "Saved", "Profile saved successfully.")


class SparklineWidget(QWidget):
    """Mini chart showing resource history."""

    def __init__(self, color: str = "#4ade80", parent=None):
        super().__init__(parent)
        self.data: list[float] = []
        self.color = QColor(color)
        self.setFixedSize(60, 20)

    def set_data(self, data: list[float]):
        self.data = list(data)
        self.update()

    def paintEvent(self, event):
        if not self.data or len(self.data) < 2:
            return

        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)

        w, h = self.width(), self.height()
        padding = 2

        # Calculate scaling
        max_val = max(self.data) if max(self.data) > 0 else 1
        min_val = 0

        # Draw filled area
        path = QPainterPath()
        step = (w - 2 * padding) / (len(self.data) - 1)

        for i, val in enumerate(self.data):
            x = padding + i * step
            y = h - padding - ((val - min_val) / (max_val - min_val)) * (h - 2 * padding)

            if i == 0:
                path.moveTo(x, h - padding)
                path.lineTo(x, y)
            else:
                path.lineTo(x, y)

        path.lineTo(padding + (len(self.data) - 1) * step, h - padding)
        path.closeSubpath()

        # Fill with gradient
        fill_color = QColor(self.color)
        fill_color.setAlpha(50)
        painter.fillPath(path, fill_color)

        # Draw line
        pen = QPen(self.color)
        pen.setWidth(1)
        painter.setPen(pen)

        for i, val in enumerate(self.data):
            x = padding + i * step
            y = h - padding - ((val - min_val) / (max_val - min_val)) * (h - 2 * padding)

            if i == 0:
                painter.drawPoint(int(x), int(y))
            else:
                prev_x = padding + (i - 1) * step
                prev_val = self.data[i - 1]
                prev_y = h - padding - ((prev_val - min_val) / (max_val - min_val)) * (h - 2 * padding)
                painter.drawLine(int(prev_x), int(prev_y), int(x), int(y))


class ResourceBar(QWidget):
    """Compact resource bar with label and sparkline."""

    def __init__(self, label: str, color: str, unit: str = "%", parent=None):
        super().__init__(parent)
        self.unit = unit
        self.color = color
        self.setup_ui(label)

    def setup_ui(self, label: str):
        layout = QHBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(4)

        # Label
        lbl = QLabel(label)
        lbl.setStyleSheet("color: #71717a; font-size: 10px;")
        lbl.setFixedWidth(28)
        layout.addWidget(lbl)

        # Value
        self.value_label = QLabel("0%")
        self.value_label.setStyleSheet(f"color: {self.color}; font-size: 10px; font-weight: bold;")
        self.value_label.setFixedWidth(45)
        layout.addWidget(self.value_label)

        # Sparkline
        self.sparkline = SparklineWidget(self.color)
        layout.addWidget(self.sparkline)

    def set_value(self, value: float, history: list[float] = None):
        if self.unit == "MB":
            self.value_label.setText(f"{value:.0f}MB")
        else:
            self.value_label.setText(f"{value:.1f}%")

        if history:
            self.sparkline.set_data(history)


class TaskCard(QFrame):
    """Widget representing a single task."""

    action_requested = pyqtSignal(str, str)  # action, task_id
    selected = pyqtSignal(str)  # task_id

    def __init__(self, task: ManagedTask, parent=None):
        super().__init__(parent)
        self.task = task
        self.setObjectName("TaskCard")
        self._is_selected = False
        self.setup_ui()
        self.update_status()
        self.setCursor(Qt.CursorShape.PointingHandCursor)

        task.status_changed.connect(self.update_status)
        task.resources_updated.connect(self.update_resources)

    def mousePressEvent(self, event):
        """Handle click to select this task card."""
        if event.button() == Qt.MouseButton.LeftButton:
            self.selected.emit(self.task.id)
        super().mousePressEvent(event)

    def set_selected(self, selected: bool):
        """Set the selected state of this card."""
        self._is_selected = selected
        self.setProperty("selected", selected)
        self.style().unpolish(self)
        self.style().polish(self)

    def setup_ui(self):
        main_layout = QVBoxLayout(self)
        main_layout.setContentsMargins(12, 10, 12, 10)
        main_layout.setSpacing(8)

        # Top row: status, name, buttons
        top_row = QHBoxLayout()
        top_row.setSpacing(8)

        # Status dot
        self.status_dot = QLabel("●")
        self.status_dot.setFixedWidth(20)
        top_row.addWidget(self.status_dot)

        # Task info
        info = QVBoxLayout()
        info.setSpacing(2)

        # Name row with optional agent badge
        name_row = QHBoxLayout()
        name_row.setSpacing(6)

        self.name_label = QLabel(self.task.config.name)
        self.name_label.setStyleSheet("font-weight: bold; font-size: 13px;")
        name_row.addWidget(self.name_label)

        # Agent type badge
        self.agent_badge = QLabel()
        self.agent_badge.setStyleSheet("""
            background-color: #1e3a5f;
            color: #60a5fa;
            padding: 2px 6px;
            border-radius: 3px;
            font-size: 10px;
            font-weight: bold;
        """)
        self.agent_badge.setVisible(False)
        name_row.addWidget(self.agent_badge)
        name_row.addStretch()

        info.addLayout(name_row)

        self.detail_label = QLabel()
        self.detail_label.setObjectName("dim")
        self.detail_label.setStyleSheet("font-size: 11px;")
        info.addWidget(self.detail_label)

        # Prompt preview for agent tasks
        self.prompt_preview = QLabel()
        self.prompt_preview.setStyleSheet("""
            color: #a1a1aa;
            font-size: 10px;
            font-style: italic;
            background-color: #1f1f23;
            padding: 4px 8px;
            border-radius: 4px;
        """)
        self.prompt_preview.setWordWrap(True)
        self.prompt_preview.setMaximumHeight(40)
        self.prompt_preview.setVisible(False)
        info.addWidget(self.prompt_preview)

        # Update agent badge and prompt if this is an agent task
        if self.task.config.is_agent_task:
            profile = agent_profile_manager.get_profile(self.task.config.agent_profile_id)
            if profile:
                self.agent_badge.setText(f"Agent: {profile.name}")
                self.agent_badge.setVisible(True)

            # Show prompt preview
            run_prompt = self.task.config.agent_parameters.get("_run_prompt", "")
            if run_prompt:
                preview = run_prompt[:80] + "..." if len(run_prompt) > 80 else run_prompt
                self.prompt_preview.setText(f'"{preview}"')
                self.prompt_preview.setVisible(True)

        top_row.addLayout(info, 1)

        # Action buttons
        self.start_btn = QPushButton("▶")
        self.start_btn.setObjectName("success")
        self.start_btn.setFixedWidth(36)
        self.start_btn.clicked.connect(lambda: self.action_requested.emit("start", self.task.id))
        top_row.addWidget(self.start_btn)

        self.stop_btn = QPushButton("⏹")
        self.stop_btn.setFixedWidth(36)
        self.stop_btn.clicked.connect(lambda: self.action_requested.emit("stop", self.task.id))
        top_row.addWidget(self.stop_btn)

        self.restart_btn = QPushButton("↻")
        self.restart_btn.setFixedWidth(36)
        self.restart_btn.clicked.connect(lambda: self.action_requested.emit("restart", self.task.id))
        top_row.addWidget(self.restart_btn)

        self.terminal_btn = QPushButton("🖥")
        self.terminal_btn.setFixedWidth(36)
        self.terminal_btn.setToolTip("Open in Terminal (tmux)")
        self.terminal_btn.clicked.connect(self._open_in_terminal)
        top_row.addWidget(self.terminal_btn)

        edit_btn = QPushButton("✎")
        edit_btn.setFixedWidth(36)
        edit_btn.setToolTip("Edit Task")
        edit_btn.clicked.connect(lambda: self.action_requested.emit("edit", self.task.id))
        top_row.addWidget(edit_btn)

        delete_btn = QPushButton("✕")
        delete_btn.setFixedWidth(36)
        delete_btn.setObjectName("danger")
        delete_btn.clicked.connect(lambda: self.action_requested.emit("delete", self.task.id))
        top_row.addWidget(delete_btn)

        main_layout.addLayout(top_row)

        # Resource monitoring row (only visible when running)
        self.resource_widget = QWidget()
        resource_layout = QHBoxLayout(self.resource_widget)
        resource_layout.setContentsMargins(28, 0, 0, 0)
        resource_layout.setSpacing(16)

        self.cpu_bar = ResourceBar("CPU", "#4ade80", "%")
        resource_layout.addWidget(self.cpu_bar)

        self.mem_bar = ResourceBar("MEM", "#60a5fa", "MB")
        resource_layout.addWidget(self.mem_bar)

        # Extra stats
        self.threads_label = QLabel()
        self.threads_label.setStyleSheet("color: #71717a; font-size: 10px;")
        resource_layout.addWidget(self.threads_label)

        resource_layout.addStretch()

        self.resource_widget.setVisible(False)
        main_layout.addWidget(self.resource_widget)

    def update_status(self):
        status = self.task.status

        colors = {
            TaskStatus.RUNNING: "#4ade80",       # Green
            TaskStatus.STOPPED: "#71717a",       # Gray
            TaskStatus.ERROR: "#f87171",         # Red
            TaskStatus.STARTING: "#fbbf24",      # Yellow
            TaskStatus.AWAITING_INPUT: "#f472b6", # Pink/Magenta - attention needed
        }
        color = colors.get(status, "#71717a")
        self.status_dot.setStyleSheet(f"color: {color}; font-size: 16px;")

        is_running = status in (TaskStatus.RUNNING, TaskStatus.AWAITING_INPUT)

        if status == TaskStatus.AWAITING_INPUT:
            self.detail_label.setText(f"⚠ Awaiting Input • {self.task.uptime}")
            self.setProperty("status", "attention")
            self.resource_widget.setVisible(HAS_PSUTIL)
        elif status == TaskStatus.RUNNING:
            self.detail_label.setText(f"Running • {self.task.uptime}")
            self.setProperty("status", "running")
            self.resource_widget.setVisible(HAS_PSUTIL)
        elif status == TaskStatus.ERROR:
            self.detail_label.setText(f"Error (exit: {self.task.exit_code})")
            self.setProperty("status", "error")
            self.resource_widget.setVisible(False)
        else:
            self.detail_label.setText(status.value)
            self.setProperty("status", "stopped")
            self.resource_widget.setVisible(False)

        # Toggle button visibility
        self.start_btn.setVisible(not is_running)
        self.stop_btn.setVisible(is_running)
        self.restart_btn.setVisible(is_running)
        self.terminal_btn.setVisible(self.task.can_open_in_terminal())

        self.style().unpolish(self)
        self.style().polish(self)

    def _open_in_terminal(self):
        """Open the task in the system terminal via tmux."""
        if self.task.open_in_terminal():
            debug_log(f"Opened task {self.task.id} in terminal")
        else:
            debug_log(f"Failed to open task {self.task.id} in terminal")

    def update_resources(self, task_id: str = None):
        """Update resource display with current stats."""
        if self.task.status != TaskStatus.RUNNING:
            return

        res = self.task.resources
        self.cpu_bar.set_value(res.cpu_percent, list(res.cpu_history))
        self.mem_bar.set_value(res.memory_mb, list(res.memory_history))
        self.threads_label.setText(f"Threads: {res.num_threads}")

class LogViewer(QWidget):
    """Widget for viewing task logs with input capability."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self.current_task: Optional[ManagedTask] = None
        self.setup_ui()

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)

        # Header
        header = QHBoxLayout()
        self.title = QLabel("Select a task to view logs")
        self.title.setStyleSheet("font-weight: bold;")
        header.addWidget(self.title)
        header.addStretch()

        self.terminal_btn = QPushButton("🖥 Open in Terminal")
        self.terminal_btn.setToolTip("Open in system terminal (tmux)")
        self.terminal_btn.clicked.connect(self._open_in_terminal)
        self.terminal_btn.setVisible(False)
        header.addWidget(self.terminal_btn)

        clear_btn = QPushButton("Clear")
        clear_btn.clicked.connect(self.clear_logs)
        header.addWidget(clear_btn)
        layout.addLayout(header)

        # Log output
        self.log_view = QTextEdit()
        self.log_view.setObjectName("logView")
        self.log_view.setReadOnly(True)
        self.log_view.setLineWrapMode(QTextEdit.LineWrapMode.NoWrap)
        layout.addWidget(self.log_view)

        # Input area (hidden by default)
        self.input_widget = QWidget()
        self.input_widget.setVisible(False)
        input_layout = QHBoxLayout(self.input_widget)
        input_layout.setContentsMargins(0, 0, 0, 0)

        self.input_field = QLineEdit()
        self.input_field.setPlaceholderText("Enter input for the running task...")
        self.input_field.returnPressed.connect(self.send_input)
        input_layout.addWidget(self.input_field)

        send_btn = QPushButton("Send")
        send_btn.clicked.connect(self.send_input)
        input_layout.addWidget(send_btn)

        layout.addWidget(self.input_widget)

    def set_task(self, task: Optional[ManagedTask]):
        if self.current_task:
            try:
                self.current_task.output_received.disconnect(self._on_output)
                self.current_task.status_changed.disconnect(self._on_status_change)
            except:
                pass

        self.current_task = task
        self.log_view.clear()

        if task:
            self.title.setText(f"Logs: {task.config.name}")
            self.log_view.setPlainText("\n".join(task.log_buffer))
            self.log_view.moveCursor(QTextCursor.MoveOperation.End)
            task.output_received.connect(self._on_output)
            task.status_changed.connect(self._on_status_change)
            self._update_input_visibility()
        else:
            self.title.setText("Select a task to view logs")
            self.input_widget.setVisible(False)

    def _on_output(self, task_id: str, text: str):
        if self.current_task and self.current_task.id == task_id:
            self.log_view.append(text)
            self.log_view.moveCursor(QTextCursor.MoveOperation.End)

    def _on_status_change(self, task_id: str):
        """Handle task status changes to update input visibility."""
        if self.current_task and self.current_task.id == task_id:
            self._update_input_visibility()

    def _update_input_visibility(self):
        """Show/hide input field and terminal button based on task status."""
        is_active = self.current_task and self.current_task.status in (TaskStatus.RUNNING, TaskStatus.AWAITING_INPUT)
        if is_active:
            self.input_widget.setVisible(True)
            self.input_field.setEnabled(True)
            self.terminal_btn.setVisible(self.current_task.can_open_in_terminal())
            # Highlight input field if awaiting input
            if self.current_task.status == TaskStatus.AWAITING_INPUT:
                self.input_field.setStyleSheet("border: 2px solid #f472b6; background-color: #1f1f23;")
                self.input_field.setPlaceholderText("⚠ Task is waiting for your input...")
            else:
                self.input_field.setStyleSheet("")
                self.input_field.setPlaceholderText("Enter input for the running task...")
        else:
            self.input_widget.setVisible(False)
            self.terminal_btn.setVisible(False)

    def _open_in_terminal(self):
        """Open the current task in the system terminal via tmux."""
        if self.current_task and self.current_task.open_in_terminal():
            debug_log(f"Opened task {self.current_task.id} in terminal from LogViewer")
        else:
            debug_log("Failed to open task in terminal from LogViewer")

    def send_input(self):
        """Send input to the current task."""
        if not self.current_task or not self.input_field.text():
            return

        text = self.input_field.text()
        self.current_task.write_stdin(text)
        self.input_field.clear()

    def clear_logs(self):
        self.log_view.clear()
        if self.current_task:
            self.current_task.log_buffer.clear()


class SettingsDialog(QDialog):
    """Dialog for configuring application settings."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setWindowTitle("Settings")
        self.setMinimumWidth(400)
        self.setup_ui()

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setSpacing(16)

        # Notifications section
        notif_group = QGroupBox("Notifications")
        notif_layout = QVBoxLayout(notif_group)

        self.enable_notif = QCheckBox("Enable desktop notifications")
        self.enable_notif.setChecked(app_settings.notifications_enabled)
        notif_layout.addWidget(self.enable_notif)

        self.notif_attention = QCheckBox("Notify when task needs input")
        self.notif_attention.setChecked(app_settings.notification_on_attention)
        notif_layout.addWidget(self.notif_attention)

        self.notif_error = QCheckBox("Notify on task error")
        self.notif_error.setChecked(app_settings.notification_on_error)
        notif_layout.addWidget(self.notif_error)

        self.notif_complete = QCheckBox("Notify on task completion")
        self.notif_complete.setChecked(app_settings.notification_on_complete)
        notif_layout.addWidget(self.notif_complete)

        layout.addWidget(notif_group)

        # Connect enable toggle to enable/disable sub-options
        self.enable_notif.toggled.connect(self._update_notif_options)
        self._update_notif_options(app_settings.notifications_enabled)

        # Info about notifications
        if not HAS_NOTIFICATIONS:
            warn_label = QLabel("Desktop notifications may not be available on this system.")
            warn_label.setStyleSheet("color: #fbbf24; font-style: italic;")
            layout.addWidget(warn_label)

        layout.addStretch()

        # Buttons
        btn_layout = QHBoxLayout()
        btn_layout.addStretch()

        cancel_btn = QPushButton("Cancel")
        cancel_btn.clicked.connect(self.reject)
        btn_layout.addWidget(cancel_btn)

        save_btn = QPushButton("Save")
        save_btn.setObjectName("success")
        save_btn.clicked.connect(self.save_settings)
        btn_layout.addWidget(save_btn)

        layout.addLayout(btn_layout)

    def _update_notif_options(self, enabled: bool):
        """Enable/disable notification sub-options based on master toggle."""
        self.notif_attention.setEnabled(enabled)
        self.notif_error.setEnabled(enabled)
        self.notif_complete.setEnabled(enabled)

    def save_settings(self):
        """Save settings and close dialog."""
        global app_settings
        app_settings.notifications_enabled = self.enable_notif.isChecked()
        app_settings.notification_on_attention = self.notif_attention.isChecked()
        app_settings.notification_on_error = self.notif_error.isChecked()
        app_settings.notification_on_complete = self.notif_complete.isChecked()
        app_settings.save()
        self.accept()


class AgentSelectionDialog(QDialog):
    """Dialog to select an agent when multiple are available (used from file manager)."""

    def __init__(self, templates: list[AgentTemplate], directory: str = None, parent=None):
        super().__init__(parent)
        self.templates = templates
        self.directory = directory
        self.selected_template: Optional[AgentTemplate] = None
        self.setWindowTitle("Select Agent")
        self.setMinimumWidth(400)
        self.setup_ui()

    def setup_ui(self):
        layout = QVBoxLayout(self)
        layout.setSpacing(16)

        # Header
        header_label = QLabel("Select an agent to run:")
        header_label.setStyleSheet("font-weight: bold; font-size: 14px;")
        layout.addWidget(header_label)

        # Show directory being used
        if self.directory:
            dir_label = QLabel(f"Directory: {self.directory}")
            dir_label.setStyleSheet("color: #71717a; font-size: 11px;")
            dir_label.setWordWrap(True)
            layout.addWidget(dir_label)

        # Agent buttons
        for template in self.templates:
            btn = QPushButton(f"{template.icon}  {template.name}")
            btn.setStyleSheet("""
                QPushButton {
                    text-align: left;
                    padding: 12px 16px;
                    font-size: 13px;
                }
            """)
            btn.clicked.connect(lambda checked, t=template: self._select_template(t))
            layout.addWidget(btn)

        layout.addStretch()

        # Cancel button
        cancel_btn = QPushButton("Cancel")
        cancel_btn.clicked.connect(self.reject)
        layout.addWidget(cancel_btn)

    def _select_template(self, template: AgentTemplate):
        self.selected_template = template
        self.accept()

    def get_selected_template(self) -> Optional[AgentTemplate]:
        return self.selected_template


class MainWindow(QWidget):
    """Main application window."""

    def __init__(self, manager: TaskManager, parent=None):
        super().__init__(parent)
        self.manager = manager
        self.task_cards: dict[str, TaskCard] = {}
        self.selected_task_id: Optional[str] = None
        self.setWindowTitle("Task Runner")
        self.setMinimumSize(700, 500)
        self.setup_ui()
        self.connect_signals()
        self.refresh_tasks()

        # Update uptime display
        self.uptime_timer = QTimer()
        self.uptime_timer.timeout.connect(self.update_uptimes)
        self.uptime_timer.start(1000)

    def setup_ui(self):
        self.setStyleSheet(STYLE)

        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)

        # Header
        header = QFrame()
        header.setStyleSheet("background-color: #18181b; border-bottom: 1px solid #3f3f46;")
        header_layout = QHBoxLayout(header)
        header_layout.setContentsMargins(16, 12, 16, 12)

        title = QLabel("⚡ Task Runner")
        title.setStyleSheet("font-size: 16px; font-weight: bold;")
        header_layout.addWidget(title)

        self.status_label = QLabel()
        self.status_label.setStyleSheet("color: #71717a;")
        header_layout.addWidget(self.status_label)
        header_layout.addStretch()

        add_btn = QPushButton("+ Add Task")
        add_btn.clicked.connect(self.add_task)
        header_layout.addWidget(add_btn)

        create_agent_btn = QPushButton("+ Create Agent")
        create_agent_btn.clicked.connect(self.create_agent)
        header_layout.addWidget(create_agent_btn)

        self.start_agent_btn = QPushButton("▶ Start Agent")
        self.start_agent_btn.setObjectName("primary")
        self.start_agent_menu = QMenu()
        self._update_agent_menu()
        self.start_agent_btn.setMenu(self.start_agent_menu)
        header_layout.addWidget(self.start_agent_btn)

        settings_btn = QPushButton("⚙")
        settings_btn.setFixedWidth(36)
        settings_btn.setToolTip("Settings")
        settings_btn.clicked.connect(self.open_settings)
        header_layout.addWidget(settings_btn)

        layout.addWidget(header)

        # Main content with splitter
        splitter = QSplitter(Qt.Orientation.Vertical)
        splitter.setStyleSheet("QSplitter { background-color: #09090b; }")

        # Task list
        task_container = QWidget()
        task_container.setStyleSheet("background-color: #09090b;")
        task_layout = QVBoxLayout(task_container)
        task_layout.setContentsMargins(12, 12, 12, 12)

        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        scroll.setStyleSheet("background: transparent;")

        self.task_list = QWidget()
        self.task_list_layout = QVBoxLayout(self.task_list)
        self.task_list_layout.setContentsMargins(0, 0, 0, 0)
        self.task_list_layout.setSpacing(8)
        self.task_list_layout.addStretch()

        scroll.setWidget(self.task_list)
        task_layout.addWidget(scroll)
        splitter.addWidget(task_container)

        # Log viewer
        log_container = QWidget()
        log_container.setStyleSheet("background-color: #09090b;")
        log_layout = QVBoxLayout(log_container)
        log_layout.setContentsMargins(12, 12, 12, 12)

        self.log_viewer = LogViewer()
        log_layout.addWidget(self.log_viewer)
        splitter.addWidget(log_container)

        splitter.setSizes([300, 200])
        layout.addWidget(splitter)

    def connect_signals(self):
        self.manager.task_added.connect(self.on_task_added)
        self.manager.task_removed.connect(self.on_task_removed)
        self.manager.task_updated.connect(self.on_task_updated)

    def refresh_tasks(self):
        for task_id, task in self.manager.tasks.items():
            self.add_task_card(task)
        self.update_status()

    def add_task_card(self, task: ManagedTask):
        card = TaskCard(task)
        card.action_requested.connect(self.handle_action)
        card.selected.connect(self.select_task)
        self.task_cards[task.id] = card
        self.task_list_layout.insertWidget(self.task_list_layout.count() - 1, card)

    def select_task(self, task_id: str):
        """Select a task and show its logs."""
        # Deselect previous
        if self.selected_task_id and self.selected_task_id in self.task_cards:
            self.task_cards[self.selected_task_id].set_selected(False)

        # Select new
        self.selected_task_id = task_id
        if task_id in self.task_cards:
            self.task_cards[task_id].set_selected(True)

        # Show logs
        task = self.manager.get_task(task_id)
        if task:
            self.log_viewer.set_task(task)

    def add_task(self):
        dialog = AddTaskDialog(self)
        if dialog.exec() == QDialog.DialogCode.Accepted:
            config = dialog.get_config()
            if config:
                self.manager.add_task(config)

    def open_settings(self):
        """Open the settings dialog."""
        dialog = SettingsDialog(self)
        dialog.exec()

    def create_agent(self, edit_template: Optional[AgentTemplate] = None):
        """Open the Create Agent dialog to create/edit an agent template."""
        dialog = CreateAgentDialog(self, edit_template=edit_template)
        if dialog.exec() == QDialog.DialogCode.Accepted:
            template = dialog.get_template()
            if template:
                if edit_template:
                    agent_template_manager.update_template(template)
                else:
                    agent_template_manager.add_template(template)
                self._update_agent_menu()

    def _update_agent_menu(self):
        """Update the Start Agent dropdown menu with available templates."""
        self.start_agent_menu.clear()

        templates = agent_template_manager.get_all_templates()

        if templates:
            for template in templates:
                # Create submenu for each agent
                agent_submenu = self.start_agent_menu.addMenu(f"{template.icon} {template.name}")

                start_action = agent_submenu.addAction("▶ Start")
                start_action.triggered.connect(lambda checked, t=template: self._quick_start_agent(t))

                edit_action = agent_submenu.addAction("✎ Edit")
                edit_action.triggered.connect(lambda checked, t=template: self.create_agent(t))

                agent_submenu.addSeparator()

                delete_action = agent_submenu.addAction("🗑 Delete")
                delete_action.triggered.connect(lambda checked, t=template: self._delete_agent(t))

            self.start_agent_menu.addSeparator()

        # Add "Create Agent" option at the bottom
        create_action = self.start_agent_menu.addAction("+ Create New Agent...")
        create_action.triggered.connect(self.create_agent)

        # Update button enabled state
        self.start_agent_btn.setEnabled(True)

    def _delete_agent(self, template: AgentTemplate):
        """Delete an agent template after confirmation."""
        reply = QMessageBox.question(
            self, "Delete Agent",
            f"Delete the agent '{template.name}'?\n\nThis cannot be undone.",
            QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
        )
        if reply == QMessageBox.StandardButton.Yes:
            agent_template_manager.delete_template(template.id)
            self._update_agent_menu()

    def _quick_start_agent(self, template: AgentTemplate, directory: str = None):
        """Show the quick start dialog for a template."""
        dialog = QuickStartAgentDialog(template, self, default_directory=directory)
        if dialog.exec() == QDialog.DialogCode.Accepted:
            config = dialog.get_task_config()
            if config:
                # Store the prompt in agent_parameters for display
                config.agent_parameters["_run_prompt"] = dialog.get_prompt()
                task_id = self.manager.add_task(config)
                task = self.manager.get_task(task_id)
                if task:
                    task.start()
                    self.select_task(task_id)

    def open_quick_start_agent(self, directory: str = None):
        """Open a dialog to select an agent and start it with the given directory.

        This is called when launching from file manager context menu.
        """
        templates = agent_template_manager.get_all_templates()

        if not templates:
            # No agents configured - offer to create one
            reply = QMessageBox.question(
                self, "No Agents Configured",
                "You don't have any agents configured yet.\n\n"
                "Would you like to create one now?",
                QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
            )
            if reply == QMessageBox.StandardButton.Yes:
                self.create_agent()
            return

        if len(templates) == 1:
            # Only one agent - use it directly
            self._quick_start_agent(templates[0], directory)
        else:
            # Multiple agents - show selection dialog
            dialog = AgentSelectionDialog(templates, directory, self)
            if dialog.exec() == QDialog.DialogCode.Accepted:
                template = dialog.get_selected_template()
                if template:
                    self._quick_start_agent(template, directory)

    def handle_action(self, action: str, task_id: str):
        task = self.manager.get_task(task_id)
        if not task:
            return

        if action == "start":
            task.start()
        elif action == "stop":
            task.stop()
        elif action == "restart":
            task.restart()
        elif action == "edit":
            self.edit_task(task)
        elif action == "delete":
            reply = QMessageBox.question(
                self, "Delete Task",
                f"Delete task '{task.config.name}'?",
                QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
            )
            if reply == QMessageBox.StandardButton.Yes:
                self.manager.remove_task(task_id)

    def edit_task(self, task: ManagedTask):
        dialog = AddTaskDialog(self, edit_config=task.config)
        if dialog.exec() == QDialog.DialogCode.Accepted:
            new_config = dialog.get_config()
            if new_config:
                was_running = task.status == TaskStatus.RUNNING
                if was_running:
                    task.stop()

                task.config = new_config
                self.manager.save_config()

                # Refresh the card
                if task.id in self.task_cards:
                    self.task_cards[task.id].task = task
                    self.task_cards[task.id].name_label.setText(new_config.name)
                    self.task_cards[task.id].update_status()

                if was_running:
                    task.start()

    def on_task_added(self, task_id: str):
        task = self.manager.get_task(task_id)
        if task:
            self.add_task_card(task)
        self.update_status()

    def on_task_removed(self, task_id: str):
        if task_id in self.task_cards:
            card = self.task_cards.pop(task_id)
            card.deleteLater()
        self.update_status()

    def on_task_updated(self, task_id: str):
        self.update_status()

    def update_status(self):
        total = len(self.manager.tasks)
        running = sum(1 for t in self.manager.tasks.values() if t.status == TaskStatus.RUNNING)
        self.status_label.setText(f"{running}/{total} running")

    def update_uptimes(self):
        for card in self.task_cards.values():
            if card.task.status == TaskStatus.RUNNING:
                card.update_status()

# =============================================================================
# System Tray
# =============================================================================

class TrayIcon(QSystemTrayIcon):
    """System tray icon with quick access menu."""

    def __init__(self, manager: TaskManager, main_window: MainWindow, parent=None):
        super().__init__(parent)
        self.manager = manager
        self.main_window = main_window

        # Track attention state
        self._tasks_needing_attention: set[str] = set()
        self._normal_icon = self._create_icon(attention=False)
        self._attention_icon = self._create_icon(attention=True)

        self.setIcon(self._normal_icon)
        self.setToolTip("Task Runner")
        self.setup_menu()

        self.activated.connect(self.on_activated)

        # Update menu when tasks change
        manager.task_added.connect(self._on_task_added)
        manager.task_removed.connect(self._on_task_removed)
        manager.task_updated.connect(self.setup_menu)

        # Connect to existing tasks
        for task_id, task in manager.tasks.items():
            task.attention_required.connect(self._on_attention_changed)
            task.status_changed.connect(self._on_task_status_changed)

    def _on_task_added(self, task_id: str):
        """Handle new task added - connect attention signal."""
        task = self.manager.tasks.get(task_id)
        if task:
            task.attention_required.connect(self._on_attention_changed)
            task.status_changed.connect(self._on_task_status_changed)
        self.setup_menu()

    def _on_task_removed(self, task_id: str):
        """Handle task removed - clean up attention tracking."""
        self._tasks_needing_attention.discard(task_id)
        self._update_icon()
        self.setup_menu()

    def _on_task_status_changed(self, task_id: str):
        """Handle task status change for error notifications."""
        task = self.manager.tasks.get(task_id)
        if task and task.status == TaskStatus.ERROR:
            self._tasks_needing_attention.discard(task_id)
            self._update_icon()
            # Send error notification
            if app_settings.notifications_enabled and app_settings.notification_on_error:
                self.showMessage(
                    "Task Error",
                    f"'{task.config.name}' has stopped with an error (exit code: {task.exit_code})",
                    QSystemTrayIcon.MessageIcon.Critical,
                    5000
                )

    def _on_attention_changed(self, task_id: str, needs_attention: bool):
        """Handle attention state change from a task."""
        task = self.manager.tasks.get(task_id)
        if not task:
            return

        if needs_attention:
            self._tasks_needing_attention.add(task_id)
            # Send notification
            if app_settings.notifications_enabled and app_settings.notification_on_attention:
                self.showMessage(
                    "Attention Required",
                    f"'{task.config.name}' requires your input",
                    QSystemTrayIcon.MessageIcon.Warning,
                    5000
                )
        else:
            self._tasks_needing_attention.discard(task_id)

        self._update_icon()
        self.setup_menu()

    def _update_icon(self):
        """Update tray icon based on attention state."""
        if self._tasks_needing_attention:
            self.setIcon(self._attention_icon)
            self.setToolTip(f"Task Runner - {len(self._tasks_needing_attention)} task(s) need attention")
        else:
            self.setIcon(self._normal_icon)
            self.setToolTip("Task Runner")

    def _create_icon(self, attention: bool = False) -> QIcon:
        pixmap = QPixmap(64, 64)
        pixmap.fill(Qt.GlobalColor.transparent)
        painter = QPainter(pixmap)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)

        # Background color changes based on attention state
        if attention:
            painter.setBrush(QColor("#f472b6"))  # Pink/magenta for attention
        else:
            painter.setBrush(QColor("#06b6d4"))  # Cyan for normal

        painter.setPen(Qt.PenStyle.NoPen)
        painter.drawRoundedRect(8, 8, 48, 48, 12, 12)
        painter.setBrush(QColor("#ffffff"))
        triangle = QPolygon()
        triangle.append(QPoint(24, 18))
        triangle.append(QPoint(24, 46))
        triangle.append(QPoint(46, 32))
        painter.drawPolygon(triangle)

        # Add attention indicator (exclamation mark badge)
        if attention:
            painter.setBrush(QColor("#fbbf24"))  # Yellow badge
            painter.drawEllipse(44, 4, 16, 16)
            painter.setPen(QColor("#000000"))
            font = painter.font()
            font.setBold(True)
            font.setPixelSize(12)
            painter.setFont(font)
            painter.drawText(48, 16, "!")

        painter.end()
        return QIcon(pixmap)

    def setup_menu(self, _=None):
        menu = QMenu()

        # Start Agent submenu
        templates = agent_template_manager.get_all_templates()
        if templates:
            agent_menu = menu.addMenu("🤖 Agents")
            for template in templates:
                # Create submenu for each agent
                agent_submenu = agent_menu.addMenu(f"{template.icon} {template.name}")

                start_action = agent_submenu.addAction("▶ Start")
                start_action.triggered.connect(lambda _, t=template: self._quick_start_agent(t))

                edit_action = agent_submenu.addAction("✎ Edit")
                edit_action.triggered.connect(lambda _, t=template: self._edit_agent(t))

                agent_submenu.addSeparator()

                delete_action = agent_submenu.addAction("🗑 Delete")
                delete_action.triggered.connect(lambda _, t=template: self._delete_agent(t))

            agent_menu.addSeparator()
            agent_menu.addAction("+ Create New Agent...", self.main_window.create_agent)
        else:
            menu.addAction("🤖 Create Agent...", self.main_window.create_agent)

        menu.addSeparator()

        # Quick task controls - separate attention, running, and stopped
        attention = [t for t in self.manager.tasks.values() if t.status == TaskStatus.AWAITING_INPUT]
        running = [t for t in self.manager.tasks.values() if t.status == TaskStatus.RUNNING]
        stopped = [t for t in self.manager.tasks.values() if t.status not in (TaskStatus.RUNNING, TaskStatus.AWAITING_INPUT)]

        if attention:
            menu.addSection("⚠ Needs Attention")
            for task in attention[:5]:
                action = menu.addAction(f"⚠ {task.config.name}")
                action.triggered.connect(lambda _, t=task: self._focus_task(t))

        if running:
            menu.addSection("Running")
            for task in running[:5]:
                action = menu.addAction(f"⏹ {task.config.name}")
                action.triggered.connect(lambda _, t=task: t.stop())

        if stopped:
            menu.addSection("Stopped")
            for task in stopped[:5]:
                action = menu.addAction(f"▶ {task.config.name}")
                action.triggered.connect(lambda _, t=task: t.start())

        menu.addSeparator()
        menu.addAction("📊 Open Dashboard", self.show_window)
        menu.addAction("+ Add Task", self.main_window.add_task)
        menu.addSeparator()

        if running:
            menu.addAction("⏹ Stop All", self.stop_all)

        menu.addAction("❌ Quit", self.quit_app)

        self.setContextMenu(menu)

    def _quick_start_agent(self, template: AgentTemplate):
        """Quick start an agent from the tray menu."""
        self.main_window._quick_start_agent(template)
        self.show_window()

    def _edit_agent(self, template: AgentTemplate):
        """Edit an agent from the tray menu."""
        self.main_window.create_agent(template)
        self.show_window()

    def _delete_agent(self, template: AgentTemplate):
        """Delete an agent from the tray menu."""
        self.main_window._delete_agent(template)

    def _focus_task(self, task: ManagedTask):
        """Focus on a task that needs attention."""
        self.show_window()
        # Select the task in the main window
        self.main_window.select_task(task.id)

    def on_activated(self, reason):
        if reason == QSystemTrayIcon.ActivationReason.Trigger:
            self.show_window()

    def show_window(self):
        self.main_window.show()
        self.main_window.raise_()
        self.main_window.activateWindow()

    def stop_all(self):
        self.manager.stop_all()

    def quit_app(self):
        self.manager.stop_all()
        QApplication.quit()

# =============================================================================
# Main Entry Point
# =============================================================================

def parse_args():
    """Parse command line arguments."""
    parser = argparse.ArgumentParser(
        description="Task Runner - Background task manager with AI agent support"
    )
    parser.add_argument(
        "--debug", action="store_true",
        help="Enable debug mode with verbose logging"
    )
    parser.add_argument(
        "--agent-dir", metavar="DIR",
        help="Open Quick Start Agent dialog with the specified directory"
    )
    return parser.parse_args()


def main():
    global HAS_NOTIFICATIONS, DEBUG

    args = parse_args()

    if args.debug:
        DEBUG = True
        check_environment()

    app = QApplication(sys.argv)
    app.setApplicationName("Task Runner")
    app.setQuitOnLastWindowClosed(False)
    app.setStyle("Fusion")

    # Dark palette
    from PyQt6.QtGui import QPalette
    palette = QPalette()
    palette.setColor(QPalette.ColorRole.Window, QColor("#09090b"))
    palette.setColor(QPalette.ColorRole.WindowText, QColor("#e4e4e7"))
    palette.setColor(QPalette.ColorRole.Base, QColor("#18181b"))
    palette.setColor(QPalette.ColorRole.Text, QColor("#e4e4e7"))
    palette.setColor(QPalette.ColorRole.Button, QColor("#27272a"))
    palette.setColor(QPalette.ColorRole.ButtonText, QColor("#e4e4e7"))
    palette.setColor(QPalette.ColorRole.Highlight, QColor("#0891b2"))
    app.setPalette(palette)

    if not QSystemTrayIcon.isSystemTrayAvailable():
        QMessageBox.critical(None, "Error", "System tray not available!")
        sys.exit(1)

    # Now we can safely check notification support
    HAS_NOTIFICATIONS = QSystemTrayIcon.supportsMessages()

    manager = TaskManager()
    main_window = MainWindow(manager)
    tray = TrayIcon(manager, main_window)
    tray.show()

    # If --agent-dir was provided, open the Quick Start Agent dialog
    if args.agent_dir:
        directory = os.path.abspath(args.agent_dir)
        if os.path.isdir(directory):
            # Show the main window and open Quick Start Agent dialog
            main_window.show()
            # Use a timer to ensure the window is fully initialized
            QTimer.singleShot(100, lambda: main_window.open_quick_start_agent(directory))
        else:
            QMessageBox.warning(
                None, "Invalid Directory",
                f"The directory does not exist:\n{directory}"
            )
    else:
        # Show notification for normal startup
        tray.showMessage(
            "Task Runner",
            f"Running with {len(manager.tasks)} saved tasks",
            QSystemTrayIcon.MessageIcon.Information,
            2000
        )

    # Handle SIGINT gracefully
    signal.signal(signal.SIGINT, lambda *_: tray.quit_app())

    sys.exit(app.exec())

if __name__ == "__main__":
    main()

PYTHON_EOF
}

write_icon() {
    cat > "$ICON_FILE" << 'ICON_EOF'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" style="stop-color:#0891b2"/>
      <stop offset="100%" style="stop-color:#0e7490"/>
    </linearGradient>
  </defs>
  <rect x="4" y="4" width="56" height="56" rx="12" fill="url(#bg)"/>
  <polygon points="26,18 26,46 46,32" fill="white" opacity="0.95"/>
  <circle cx="52" cy="12" r="9" fill="#18181b"/>
  <circle cx="52" cy="12" r="7" fill="#4ade80"/>
</svg>

ICON_EOF
}

write_desktop_entry() {
    cat > "$DESKTOP_FILE" << EOF
[Desktop Entry]
Name=Task Runner
Comment=Background task manager with system tray
GenericName=Task Manager
Exec=python $APP_DIR/task_runner.py
Icon=$APP_NAME
Type=Application
Categories=Utility;System;Monitor;
Keywords=tasks;background;process;manager;agent;runner;
StartupNotify=false
StartupWMClass=task-runner
Terminal=false
EOF
}

# =============================================================================
# Main
# =============================================================================

case "${1:-}" in
    remove|uninstall|--remove|--uninstall|-r)
        uninstall
        ;;
    *)
        install
        ;;
esac
