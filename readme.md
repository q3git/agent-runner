# ⚡ Task Runner

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)
[![Python 3.10+](https://img.shields.io/badge/Python-3.10+-green.svg)](https://www.python.org/)
[![PyQt6](https://img.shields.io/badge/GUI-PyQt6-41cd52.svg)](https://www.riverbankcomputing.com/software/pyqt/)
[![Arch Linux](https://img.shields.io/badge/Arch-CachyOS-1793d1.svg)](https://cachyos.org/)
[![Wayland](https://img.shields.io/badge/Wayland-Ready-yellow.svg)](https://wayland.freedesktop.org/)

A lightweight, modern background task manager with system tray integration for Linux. Perfect for managing AI agents, dev servers, build watchers, and any long-running processes.

![Task Runner Screenshot](docs/screenshot.png)

## ✨ Features

- 🖥️ **System Tray Integration** — Quick access from any desktop environment
- 📋 **Real-time Logs** — Live stdout/stderr capture with timestamps
- 📊 **Resource Monitoring** — CPU & memory usage with sparkline graphs
- 🔄 **Auto-restart** — Automatically restart failed tasks
- 🚀 **Auto-start** — Launch tasks when Task Runner starts
- 🌍 **Environment Variables** — Configure per-task env vars
- 📁 **Working Directory** — Set custom cwd for each task
- 💾 **Persistent Config** — Tasks survive restarts
- 🎨 **Modern Dark UI** — Clean, native-feeling interface
- 🐧 **Wayland Native** — Full support for modern Linux desktops

## 🖼️ Screenshots

<details>
<summary>Click to expand screenshots</summary>

### Main Window
![Main Window](docs/main-window.png)

### Add Task Dialog
![Add Task](docs/add-task.png)

### System Tray Menu
![Tray Menu](docs/tray-menu.png)

### Resource Monitoring
![Resources](docs/resources.png)

</details>

## 📦 Installation

### One-Line Install (Arch/CachyOS)

```bash
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/task-runner/main/dist/install.sh | bash
```

### Manual Install

```bash
# Clone the repository
git clone https://github.com/YOUR_USERNAME/task-runner.git
cd task-runner

# Run the installer
./dist/install.sh
```

### Dependencies

The installer will automatically install these if missing:

| Package | Purpose |
|---------|---------|
| `python-pyqt6` | GUI framework |
| `python-psutil` | Resource monitoring |

## 🚀 Usage

### Launch

```bash
# From app menu
# Search "Task Runner"

# Or from terminal
task-runner

# Or directly
python ~/.local/share/task-runner/task_runner.py
```

### Adding Tasks

1. Click **"+ Add Task"**
2. Enter a name (e.g., `dev-server`)
3. Enter the command (e.g., `npm run dev`)
4. Optionally set working directory
5. Optionally add environment variables
6. Click **"Add Task"**

### Example Tasks

| Name | Command | Use Case |
|------|---------|----------|
| `dev-server` | `npm run dev` | Frontend development |
| `ai-agent` | `python agent.py --model gpt4` | AI/ML agents |
| `file-watcher` | `watchexec -e py pytest` | Auto-testing |
| `docker-app` | `docker compose up` | Containerized apps |
| `ollama` | `ollama serve` | Local LLM server |
| `jupyter` | `jupyter lab --no-browser` | Notebooks |

### Keyboard Shortcuts

| Action | Shortcut |
|--------|----------|
| Show/Hide Window | Click tray icon |
| Quick Stop | Right-click tray → task name |

## ⚙️ Configuration

### File Locations

| Path | Purpose |
|------|---------|
| `~/.local/share/task-runner/` | Application files |
| `~/.config/task-runner/tasks.json` | Task configurations |
| `~/.config/task-runner/logs/` | Task log files |

### Task Config Format

```json
{
  "next_id": 3,
  "tasks": {
    "task-1": {
      "name": "dev-server",
      "command": "npm run dev",
      "working_dir": "/home/user/project",
      "auto_start": true,
      "auto_restart": false,
      "env_vars": {
        "NODE_ENV": "development",
        "PORT": "3000"
      }
    }
  }
}
```

## 🔧 Development

### Project Structure

```
task-runner/
├── task_runner.py        # Main application
├── task-runner.desktop   # Desktop entry template
├── icon.svg              # Application icon
├── build.sh              # Installer generator
├── dist/
│   └── install.sh        # Generated installer
├── docs/
│   └── *.png             # Screenshots
├── README.md
├── LICENSE
└── .gitignore
```

### Building

After making changes to the source files:

```bash
# Regenerate the installer
./build.sh

# Test locally without installing
python task_runner.py

# Test the installer
./dist/install.sh
```

### Version Bumping

Edit `task_runner.py`:

```python
__version__ = "1.1.0"
```

Then rebuild:

```bash
./build.sh
git add -A
git commit -m "Bump version to 1.1.0"
git tag v1.1.0
git push && git push --tags
```

## 🤝 Contributing

Contributions are welcome! Here's how:

1. **Fork** the repository
2. **Create** a feature branch (`git checkout -b feature/amazing-feature`)
3. **Commit** your changes (`git commit -m 'Add amazing feature'`)
4. **Push** to the branch (`git push origin feature/amazing-feature`)
5. **Open** a Pull Request

### Ideas for Contributions

- [ ] Task groups/folders
- [ ] Desktop notifications on failure
- [ ] Resource usage limits (kill on threshold)
- [ ] Import/Export task configs
- [ ] Remote task execution (SSH)
- [ ] Task templates
- [ ] Search/filter tasks
- [ ] Dark/Light theme toggle
- [ ] Localization

## 🐛 Troubleshooting

<details>
<summary><b>Tray icon not showing</b></summary>

Make sure your desktop environment supports StatusNotifierItem (SNI):

- **KDE Plasma**: Works out of the box
- **GNOME**: Install `gnome-shell-extension-appindicator`
- **Hyprland/Sway**: Enable tray module in waybar/eww

```bash
# GNOME fix
sudo pacman -S gnome-shell-extension-appindicator
# Then enable in Extensions app
```
</details>

<details>
<summary><b>App won't start</b></summary>

Run from terminal to see errors:

```bash
python ~/.local/share/task-runner/task_runner.py
```

Common issues:
- Missing dependencies: `sudo pacman -S python-pyqt6 python-psutil`
- Wrong Python version: Requires Python 3.10+
</details>

<details>
<summary><b>Tasks not persisting</b></summary>

Check config file permissions:

```bash
ls -la ~/.config/task-runner/
# Should be owned by your user

# Fix if needed
sudo chown -R $USER:$USER ~/.config/task-runner/
```
</details>

<details>
<summary><b>High CPU usage</b></summary>

Resource monitoring polls every 2 seconds. If this is too frequent, edit `task_runner.py`:

```python
# Find this line in TaskManager.__init__
self._resource_timer.start(2000)  # Change to 5000 for 5s
```
</details>

## 🗑️ Uninstall

```bash
# Using the installer
./install.sh remove

# Or manually
rm -rf ~/.local/share/task-runner
rm -rf ~/.config/task-runner
rm ~/.local/share/applications/task-runner.desktop
rm ~/.config/autostart/task-runner.desktop
rm ~/.local/share/icons/hicolor/scalable/apps/task-runner.svg
```

## 📜 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- [PyQt6](https://www.riverbankcomputing.com/software/pyqt/) — GUI framework
- [psutil](https://github.com/giampaolo/psutil) — Process monitoring
- [CachyOS](https://cachyos.org/) — Performance-focused Arch derivative
