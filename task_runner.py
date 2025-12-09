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
from pathlib import Path
from datetime import datetime
from dataclasses import dataclass, field, asdict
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
    Qt, QProcess, QTimer, pyqtSignal, QObject, QByteArray, QRectF, QPoint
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

# =============================================================================
# Data Models
# =============================================================================

class TaskStatus(Enum):
    STOPPED = "stopped"
    RUNNING = "running"
    ERROR = "error"
    STARTING = "starting"

@dataclass
class TaskConfig:
    name: str
    command: str
    working_dir: str = ""
    auto_start: bool = False
    auto_restart: bool = False
    env_vars: dict = field(default_factory=dict)

    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: dict) -> "TaskConfig":
        return cls(**data)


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
    """Manages a single background task/process."""

    status_changed = pyqtSignal(str)  # task_id
    output_received = pyqtSignal(str, str)  # task_id, text
    resources_updated = pyqtSignal(str)  # task_id

    def __init__(self, task_id: str, config: TaskConfig, parent=None):
        super().__init__(parent)
        self.id = task_id
        self.config = config
        self.status = TaskStatus.STOPPED
        self.process: Optional[QProcess] = None
        self.log_buffer: list[str] = []
        self.max_log_lines = 1000
        self.started_at: Optional[datetime] = None
        self.exit_code: Optional[int] = None
        self.resources = ResourceStats()
        self._psutil_process: Optional["psutil.Process"] = None

    def start(self):
        if self.status == TaskStatus.RUNNING:
            return

        self.status = TaskStatus.STARTING
        self.exit_code = None
        self.status_changed.emit(self.id)

        self.process = QProcess()
        self.process.setProcessChannelMode(QProcess.ProcessChannelMode.MergedChannels)

        if self.config.working_dir:
            self.process.setWorkingDirectory(self.config.working_dir)

        if self.config.env_vars:
            env = self.process.processEnvironment()
            for key, value in self.config.env_vars.items():
                env.insert(key, value)
            self.process.setProcessEnvironment(env)

        self.process.readyReadStandardOutput.connect(self._on_output)
        self.process.started.connect(self._on_started)
        self.process.finished.connect(self._on_finished)
        self.process.errorOccurred.connect(self._on_error)

        self._log(f"[TASK] Starting: {self.config.command}")
        self.started_at = datetime.now()

        # Parse command - handle shell commands properly
        self.process.start("/bin/sh", ["-c", self.config.command])

    def _init_psutil(self):
        """Initialize psutil process tracking after process starts."""
        if not HAS_PSUTIL or not self.process:
            return

        pid = self.process.processId()
        if pid > 0:
            try:
                self._psutil_process = psutil.Process(pid)
                # Initial CPU call to start measurement
                self._psutil_process.cpu_percent()
            except (psutil.NoSuchProcess, psutil.AccessDenied):
                self._psutil_process = None

    def collect_resources(self):
        """Collect current resource usage stats."""
        if not HAS_PSUTIL or not self._psutil_process or self.status != TaskStatus.RUNNING:
            return

        try:
            # Get stats for main process and all children
            cpu = self._psutil_process.cpu_percent()
            mem_info = self._psutil_process.memory_info()
            mem_mb = mem_info.rss / (1024 * 1024)
            mem_pct = self._psutil_process.memory_percent()
            threads = self._psutil_process.num_threads()

            # Try to get file descriptors (Linux only)
            try:
                fds = self._psutil_process.num_fds()
            except (AttributeError, psutil.AccessDenied):
                fds = 0

            # Include children processes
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
        if self.process and self.status == TaskStatus.RUNNING:
            self._log("[TASK] Stopping...")
            self.process.terminate()
            if not self.process.waitForFinished(3000):
                self._log("[TASK] Force killing...")
                self.process.kill()

    def write_stdin(self, text: str):
        """Send input to the process's stdin."""
        if self.process and self.status == TaskStatus.RUNNING:
            data = (text + "\n").encode("utf-8")
            self.process.write(data)
            self._log(f"[INPUT] {text}")

    def restart(self):
        self.stop()
        QTimer.singleShot(500, self.start)

    def _on_output(self):
        if self.process:
            data = self.process.readAllStandardOutput()
            text = bytes(data).decode("utf-8", errors="replace")
            self._log(text.rstrip())

    def _on_started(self):
        self.status = TaskStatus.RUNNING
        self._init_psutil()
        self.status_changed.emit(self.id)

    def _on_finished(self, exit_code: int, exit_status: QProcess.ExitStatus):
        self.exit_code = exit_code
        self._psutil_process = None

        if exit_status == QProcess.ExitStatus.CrashExit:
            self.status = TaskStatus.ERROR
            self._log(f"[TASK] Crashed!")
        else:
            self.status = TaskStatus.STOPPED
            self._log(f"[TASK] Exited with code {exit_code}")

        self.status_changed.emit(self.id)

        # Auto-restart if configured
        if self.config.auto_restart and exit_code != 0:
            self._log("[TASK] Auto-restarting in 5s...")
            QTimer.singleShot(5000, self.start)

    def _on_error(self, error: QProcess.ProcessError):
        if error == QProcess.ProcessError.FailedToStart:
            self.status = TaskStatus.ERROR
            self._log("[TASK] Failed to start!")
            self.status_changed.emit(self.id)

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

    def __init__(self, task: ManagedTask, parent=None):
        super().__init__(parent)
        self.task = task
        self.setObjectName("TaskCard")
        self.setup_ui()
        self.update_status()

        task.status_changed.connect(self.update_status)
        task.resources_updated.connect(self.update_resources)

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

        self.name_label = QLabel(self.task.config.name)
        self.name_label.setStyleSheet("font-weight: bold; font-size: 13px;")
        info.addWidget(self.name_label)

        self.detail_label = QLabel()
        self.detail_label.setObjectName("dim")
        self.detail_label.setStyleSheet("font-size: 11px;")
        info.addWidget(self.detail_label)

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

        logs_btn = QPushButton("📋")
        logs_btn.setFixedWidth(36)
        logs_btn.setToolTip("View Logs")
        logs_btn.clicked.connect(lambda: self.action_requested.emit("logs", self.task.id))
        top_row.addWidget(logs_btn)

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
            TaskStatus.RUNNING: "#4ade80",
            TaskStatus.STOPPED: "#71717a",
            TaskStatus.ERROR: "#f87171",
            TaskStatus.STARTING: "#fbbf24",
        }
        self.status_dot.setStyleSheet(f"color: {colors[status]}; font-size: 16px;")

        if status == TaskStatus.RUNNING:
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
        self.start_btn.setVisible(status != TaskStatus.RUNNING)
        self.stop_btn.setVisible(status == TaskStatus.RUNNING)
        self.restart_btn.setVisible(status == TaskStatus.RUNNING)

        self.style().unpolish(self)
        self.style().polish(self)

    def update_resources(self, task_id: str = None):
        """Update resource display with current stats."""
        if self.task.status != TaskStatus.RUNNING:
            return

        res = self.task.resources
        self.cpu_bar.set_value(res.cpu_percent, list(res.cpu_history))
        self.mem_bar.set_value(res.memory_mb, list(res.memory_history))
        self.threads_label.setText(f"Threads: {res.num_threads}")

class LogViewer(QWidget):
    """Widget for viewing task logs."""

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

    def set_task(self, task: Optional[ManagedTask]):
        if self.current_task:
            try:
                self.current_task.output_received.disconnect(self._on_output)
            except:
                pass

        self.current_task = task
        self.log_view.clear()

        if task:
            self.title.setText(f"Logs: {task.config.name}")
            self.log_view.setPlainText("\n".join(task.log_buffer))
            self.log_view.moveCursor(QTextCursor.MoveOperation.End)
            task.output_received.connect(self._on_output)
        else:
            self.title.setText("Select a task to view logs")

    def _on_output(self, task_id: str, text: str):
        if self.current_task and self.current_task.id == task_id:
            self.log_view.append(text)
            self.log_view.moveCursor(QTextCursor.MoveOperation.End)

    def clear_logs(self):
        self.log_view.clear()
        if self.current_task:
            self.current_task.log_buffer.clear()

class MainWindow(QWidget):
    """Main application window."""

    def __init__(self, manager: TaskManager, parent=None):
        super().__init__(parent)
        self.manager = manager
        self.task_cards: dict[str, TaskCard] = {}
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
        add_btn.setObjectName("primary")
        add_btn.clicked.connect(self.add_task)
        header_layout.addWidget(add_btn)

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
        self.task_cards[task.id] = card
        self.task_list_layout.insertWidget(self.task_list_layout.count() - 1, card)

    def add_task(self):
        dialog = AddTaskDialog(self)
        if dialog.exec() == QDialog.DialogCode.Accepted:
            config = dialog.get_config()
            if config:
                self.manager.add_task(config)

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
        elif action == "logs":
            self.console.set_task(task)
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

        self.setIcon(self.create_icon())
        self.setToolTip("Task Runner")
        self.setup_menu()

        self.activated.connect(self.on_activated)

        # Update menu when tasks change
        manager.task_added.connect(self.setup_menu)
        manager.task_removed.connect(self.setup_menu)
        manager.task_updated.connect(self.setup_menu)

    def create_icon(self) -> QIcon:
        pixmap = QPixmap(64, 64)
        pixmap.fill(Qt.GlobalColor.transparent)
        painter = QPainter(pixmap)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        painter.setBrush(QColor("#06b6d4"))
        painter.setPen(Qt.PenStyle.NoPen)
        painter.drawRoundedRect(8, 8, 48, 48, 12, 12)
        painter.setBrush(QColor("#ffffff"))
        triangle = QPolygon()
        triangle.append(QPoint(24, 18))
        triangle.append(QPoint(24, 46))
        triangle.append(QPoint(46, 32))
        painter.drawPolygon(triangle)
        painter.end()
        return QIcon(pixmap)

    def setup_menu(self, _=None):
        menu = QMenu()

        # Quick task controls
        running = [t for t in self.manager.tasks.values() if t.status == TaskStatus.RUNNING]
        stopped = [t for t in self.manager.tasks.values() if t.status != TaskStatus.RUNNING]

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

def main():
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

    manager = TaskManager()
    main_window = MainWindow(manager)
    tray = TrayIcon(manager, main_window)
    tray.show()

    # Show notification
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
