#!/bin/bash
#
# Build script for Task Runner
# Assembles install.sh from source files in the same directory
#
# Project structure:
#   task-runner/
#   ├── build.sh           (this script)
#   ├── task_runner.py     (main application)
#   ├── task-runner.desktop (desktop entry template)
#   ├── icon.svg           (app icon)
#   └── dist/
#       └── install.sh     (generated installer)
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="$SCRIPT_DIR/dist"
OUTPUT="$DIST_DIR/install.sh"

# Source files
PYTHON_FILE="$SCRIPT_DIR/task_runner.py"
DESKTOP_FILE="$SCRIPT_DIR/task-runner.desktop"
ICON_FILE="$SCRIPT_DIR/icon.svg"

# File manager integration paths (these are generated inline, not from files)

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info() { echo -e "${GREEN}[✓]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[!]${NC} $1"; }
log_error() { echo -e "${RED}[✗]${NC} $1"; exit 1; }

echo -e "${CYAN}"
echo "╔═══════════════════════════════════════╗"
echo "║     Task Runner - Build Script        ║"
echo "╚═══════════════════════════════════════╝"
echo -e "${NC}"

# Check required files exist
echo "Checking source files..."

[ -f "$PYTHON_FILE" ] || log_error "Missing: task_runner.py"
log_info "Found: task_runner.py ($(wc -l < "$PYTHON_FILE") lines)"

[ -f "$DESKTOP_FILE" ] || log_error "Missing: task-runner.desktop"
log_info "Found: task-runner.desktop"

[ -f "$ICON_FILE" ] || log_error "Missing: icon.svg"
log_info "Found: icon.svg"

# Create dist directory
mkdir -p "$DIST_DIR"

# Get version from Python file or use date
VERSION=$(grep -oP '__version__\s*=\s*"\K[^"]+' "$PYTHON_FILE" 2>/dev/null || date +%Y.%m.%d)
log_info "Version: $VERSION"

echo ""
echo "Building installer..."

# Generate the install script
cat > "$OUTPUT" << 'HEADER_EOF'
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
HEADER_EOF

# Add version to banner
echo "    echo \"║            Version: $(printf '%-20s' "$VERSION")║\"" >> "$OUTPUT"

cat >> "$OUTPUT" << 'HEADER_CONT_EOF'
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

HEADER_CONT_EOF

# Embed the Python application
echo "" >> "$OUTPUT"
echo "write_main_app() {" >> "$OUTPUT"
echo "    cat > \"\$APP_DIR/task_runner.py\" << 'PYTHON_EOF'" >> "$OUTPUT"
cat "$PYTHON_FILE" >> "$OUTPUT"
echo "" >> "$OUTPUT"
echo "PYTHON_EOF" >> "$OUTPUT"
echo "}" >> "$OUTPUT"

# Embed the icon
echo "" >> "$OUTPUT"
echo "write_icon() {" >> "$OUTPUT"
echo "    cat > \"\$ICON_FILE\" << 'ICON_EOF'" >> "$OUTPUT"
cat "$ICON_FILE" >> "$OUTPUT"
echo "" >> "$OUTPUT"
echo "ICON_EOF" >> "$OUTPUT"
echo "}" >> "$OUTPUT"

# Embed the desktop entry (with variable substitution)
echo "" >> "$OUTPUT"
echo "write_desktop_entry() {" >> "$OUTPUT"
echo "    cat > \"\$DESKTOP_FILE\" << EOF" >> "$OUTPUT"
# Process the desktop file to replace placeholders
sed 's|{{APP_DIR}}|$APP_DIR|g; s|{{APP_NAME}}|$APP_NAME|g' "$DESKTOP_FILE" >> "$OUTPUT"
echo "EOF" >> "$OUTPUT"
echo "}" >> "$OUTPUT"

# Add main entry point
cat >> "$OUTPUT" << 'FOOTER_EOF'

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
FOOTER_EOF

# Make executable
chmod +x "$OUTPUT"

# Calculate stats
INSTALLER_SIZE=$(du -h "$OUTPUT" | cut -f1)
INSTALLER_LINES=$(wc -l < "$OUTPUT")

echo ""
log_info "Build complete!"
echo ""
echo "  Output:  $OUTPUT"
echo "  Size:    $INSTALLER_SIZE"
echo "  Lines:   $INSTALLER_LINES"
echo ""
echo "  Test with:  $OUTPUT"
echo "  Distribute: cp $OUTPUT /path/to/share/"
echo ""
