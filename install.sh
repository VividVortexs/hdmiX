#!/usr/bin/env bash
set -Eeuo pipefail

APP_NAME="hdmix"
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PREFIX="${HDMIX_PREFIX:-${HOME}/.local}"
APP_DIR="${PREFIX}/share/${APP_NAME}"
BIN_DIR="${PREFIX}/bin"
BIN_PATH="${BIN_DIR}/${APP_NAME}"
SERVICE_DIR="${HOME}/.config/systemd/user"
SERVICE_PATH="${SERVICE_DIR}/${APP_NAME}.service"
PYTHON_BIN="${PYTHON_BIN:-python3}"

die() {
    printf 'hdmix installer: %s\n' "$*" >&2
    exit 1
}

info() {
    printf 'hdmix installer: %s\n' "$*"
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

usage() {
    cat <<'EOF'
Usage: ./install.sh <command>

Installation:
  install       Install hdmix to ~/.local (or HDMIX_PREFIX)
  uninstall     Remove only files installed by this script
  deps          Print distribution-specific dependency commands

Runtime commands:
  gui           Launch the graphical control panel
  status        Show display and connector status
  check         Check session and optional backend tools
  mirror        Mirror the displays
  extend        Extend the desktop
  external      Use the external display only
  internal      Use the laptop display only
  audio         Route audio to HDMI/DisplayPort
  toggle        Cycle supported display modes
  fix           Rescan DRM connectors and mirror
  daemon        Run the hot-plug daemon in the foreground

User service commands:
  enable        Enable and start the user daemon
  disable       Stop and disable the user daemon
  restart       Restart the user daemon
  logs          Follow user daemon logs

Environment:
  HDMIX_PREFIX  Installation prefix (default: ~/.local)
  PYTHON_BIN    Python interpreter used for validation (default: python3)
EOF
}

print_deps() {
    cat <<'EOF'
Debian/Ubuntu:
  sudo apt update
  sudo apt install python3 python3-dbus python3-gi gir1.2-glib-2.0 \
    x11-xserver-utils pipewire-audio libnotify-bin

Fedora:
  sudo dnf install python3 python3-dbus python3-gobject \
    xorg-x11-server-utils pipewire-utils libnotify

Arch Linux:
  sudo pacman -S python python-dbus python-gobject xorg-xrandr \
    libnotify pipewire

Optional Python GUI dependency:
  python3 -m venv .venv
  . .venv/bin/activate
  python -m pip install -r requirements.txt
EOF
}

write_service() {
    mkdir -p "$SERVICE_DIR"
    sed "s|@HDMIX_EXEC@|${BIN_PATH} --daemon|g; s|@HDMIX_DIR@|${APP_DIR}|g" \
        "$SCRIPT_DIR/hdmix.service.in" > "$SERVICE_PATH"
}

install_app() {
    require_command "$PYTHON_BIN"
    require_command install
    [[ -f "$SCRIPT_DIR/hdmix" ]] || die "hdmix script is missing"

    "$PYTHON_BIN" -m py_compile "$SCRIPT_DIR/hdmix" || die "Python syntax check failed"
    mkdir -p "$APP_DIR" "$BIN_DIR"
    install -m 0755 "$SCRIPT_DIR/hdmix" "$APP_DIR/hdmix"
    install -m 0644 "$SCRIPT_DIR/README.md" "$APP_DIR/README.md"
    install -m 0644 "$SCRIPT_DIR/requirements.txt" "$APP_DIR/requirements.txt"
    ln -sfn "$APP_DIR/hdmix" "$BIN_PATH"
    write_service

    info "installed to $APP_DIR"
    info "command: $BIN_PATH"
    info "add $BIN_DIR to PATH if it is not already present"
    info "run '$BIN_PATH --check' to inspect the current session"
}

uninstall_app() {
    if [[ -f "$SERVICE_PATH" ]]; then
        if command -v systemctl >/dev/null 2>&1; then
            systemctl --user disable --now "${APP_NAME}.service" >/dev/null 2>&1 || true
        fi
        rm -f "$SERVICE_PATH"
    fi
    rm -f "$BIN_PATH"
    rm -rf "$APP_DIR"
    info "removed HDMIx files from $PREFIX and the user service"
}

service_command() {
    command -v systemctl >/dev/null 2>&1 || die "systemctl is required for user service commands"
    [[ -f "$SERVICE_PATH" ]] || die "not installed; run './install.sh install' first"
    systemctl --user "$@" "${APP_NAME}.service"
}

run_installed() {
    [[ -x "$BIN_PATH" ]] || die "not installed; run './install.sh install' first"
    exec "$BIN_PATH" "$@"
}

command_name="${1:-help}"
case "$command_name" in
    install) install_app ;;
    uninstall) uninstall_app ;;
    deps) print_deps ;;
    gui) run_installed --gui ;;
    status) run_installed --status ;;
    check) run_installed --check ;;
    mirror) run_installed --mirror ;;
    extend) run_installed --extend ;;
    external) run_installed --external-only ;;
    internal) run_installed --internal-only ;;
    audio) run_installed --audio ;;
    toggle) run_installed --toggle ;;
    fix) run_installed --fix ;;
    daemon) run_installed --daemon ;;
    enable) service_command enable --now ;;
    disable) service_command disable --now ;;
    restart) service_command restart ;;
    logs)
        command -v journalctl >/dev/null 2>&1 || die "journalctl is required for logs"
        exec journalctl --user -u "${APP_NAME}.service" -f
        ;;
    help|-h|--help) usage ;;
    *) usage >&2; exit 2 ;;
esac
