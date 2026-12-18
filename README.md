# HDMIx

HDMIx is a lightweight Linux display manager for automatically detecting external monitors, recovering from display hot-plug problems, switching display layouts, and routing audio to HDMI/DisplayPort devices.

It is a single executable Python program with no database or project build system required. An optional systemd user service is created by the installer. HDMIx works best with GNOME on Wayland, and also provides portable fallbacks for X11 and wlroots-based Wayland compositors.

## Features

- Detects external HDMI, DisplayPort, and USB-C DisplayPort connectors through Linux DRM (`/sys/class/drm`).
- Automatically mirrors displays when an external monitor is connected.
- Supports mirror, extend, external-only, and laptop-only layouts.
- Finds the highest common resolution for GNOME mirror mode.
- Routes PipeWire audio to an HDMI/DisplayPort sink with `wpctl`.
- Sends desktop notifications through `notify-send` when available.
- Provides a graphical control panel using PySide6.
- Provides status output suitable for shell scripts and diagnostics.
- Handles GNOME Mutter DBus, X11 `xrandr`, and wlroots `wlr-randr` environments.
- Uses bounded subprocess timeouts so unavailable desktop tools do not hang the application.
- Uses a low-frequency polling fallback when GNOME DBus bindings are unavailable.

## Support matrix

| Environment | Display configuration backend | Hotplug mode |
|---|---|---|
| GNOME Wayland | Mutter `org.gnome.Mutter.DisplayConfig` | DBus signal + heartbeat |
| X11 | `xrandr` | polling |
| wlroots Wayland | `wlr-randr` | polling |
| Other desktops | DRM status for diagnostics; configuration depends on an installed supported backend | polling |

HDMIx is designed to be conservative across distributions. It cannot guarantee identical behavior on every compositor: display configuration is controlled by the desktop compositor, while DRM connector status is provided by the kernel.

## Requirements

### Runtime

- Linux with a working DRM/KMS display driver.
- Python 3.9 or newer.
- A user graphical session with `DISPLAY` or `WAYLAND_DISPLAY` set for display changes.
- At least one supported display backend:
  - GNOME Wayland: `python3-dbus` and `python3-gobject`/`python3-gi`.
  - X11: `xrandr`.
  - wlroots Wayland: `wlr-randr`.
- Optional utilities:
  - `PySide6` for `--gui`.
  - `wpctl` for HDMI/DisplayPort audio routing.
  - `notify-send` for desktop notifications.

The Linux utilities are intentionally not placed in `requirements.txt`; they are not Python packages and should be installed using the host distribution's package manager.

### Debian/Ubuntu

```bash
sudo apt update
sudo apt install python3 python3-dbus python3-gi gir1.2-glib-2.0 \
  x11-xserver-utils pipewire-audio libnotify-bin
```

For wlroots support, install the package named `wlr-randr` if it is available in your distribution repositories. Install PySide6 in a virtual environment as described below.

### Fedora

```bash
sudo dnf install python3 python3-dbus python3-gobject xorg-x11-server-utils \
  pipewire-utils libnotify
```

Install `wlr-randr` from the Fedora repositories when available. The package names can differ between Fedora releases and spins.

### Arch Linux

```bash
sudo pacman -S python python-dbus python-gobject xorg-xrandr \
  libnotify pipewire
```

Install `wlr-randr` from the official repositories or an approved community source if your compositor requires it.

## Installation

Clone or copy the project, then make the launcher executable:

```bash
git clone <repository-url> HDMIx
cd HDMIx
chmod +x hdmix
```

The included installer provides a user-local installation and command wrappers:

```bash
chmod +x install.sh
./install.sh deps
./install.sh install
```

The default installation prefix is `~/.local`. Set `HDMIX_PREFIX` to install to another user-writable prefix:

```bash
HDMIX_PREFIX="$HOME/.local" ./install.sh install
```

The installer validates Python syntax, installs the executable and documentation, and prepares a systemd user-service definition. It does not use `sudo` or modify system directories.

Create an isolated Python environment for the optional GUI dependency:

```bash
python3 -m venv .venv
. .venv/bin/activate
python -m pip install --upgrade pip
python -m pip install -r requirements.txt
```

The command-line display functions do not require PySide6. If you only need status, mirroring, or daemon mode, the system Python and the relevant desktop utilities are sufficient.

## Usage

Run the graphical control panel:

```bash
./hdmix --gui
```

Show kernel connector and desktop display diagnostics:

```bash
./hdmix --status
```

Apply a display mode:

```bash
./hdmix --mirror
./hdmix --extend
./hdmix --external-only
./hdmix --internal-only
./hdmix --audio
```

Inspect the current session and available backend tools:

```bash
./hdmix --check
```

After installation, the same operations are available through `install.sh`:

```bash
./install.sh mirror
./install.sh extend
./install.sh internal
./install.sh audio
./install.sh fix
```

Switch back to the laptop display only:

```bash
./hdmix --internal-only
```

Cycle through the available modes in a GNOME session:

```bash
./hdmix --toggle
```

Force a DRM rescan and mirror immediately:

```bash
./hdmix --fix
```

Run automatic hot-plug handling in the foreground:

```bash
./hdmix --daemon
```

Press `Ctrl+C` to stop the daemon.

## Command reference

| Option | Description |
|---|---|
| `--gui` | Open the PySide6 control panel. |
| `--status` | Print DRM connector and GNOME display state. |
| `--mirror` | Clone internal and external displays. |
| `--extend` | Place the external display to the right of the internal display. |
| `--external-only` | Disable the internal display and use the external display. |
| `--internal-only` | Disable the external display and use the laptop display. |
| `--audio` | Select the HDMI/DisplayPort PipeWire sink as the default. |
| `--check` | Report session type and optional backend availability. |
| `--toggle` | Cycle mirror, extend, and external-only modes where supported. |
| `--fix` | Wake connector detection, then apply mirror mode. |
| `--daemon` | Watch for hot-plug changes and apply mirror mode automatically. |

If no option is provided, HDMIx opens the GUI.

## Running as a user service

The daemon must run inside the logged-in user's graphical session. A system-level service is not recommended because it normally cannot access the user's DBus session or Wayland socket.

The installer creates `~/.config/systemd/user/hdmix.service`. Enable it for the current user:

```bash
./install.sh enable
systemctl --user status hdmix.service
```

The generated service uses the selected `HDMIX_PREFIX`, so it also works when HDMIx is installed outside `~/.local`.

## Logging and state

HDMIx writes its log to:

```text
${XDG_STATE_HOME:-$HOME/.local/state}/hdmix.log
```

The program also writes diagnostic output to standard output, so service logs are available with:

```bash
journalctl --user -u hdmix.service -f
```

Equivalent installer commands are `./install.sh disable`, `./install.sh restart`, and `./install.sh logs`. To remove the user-local installation and service definition, run `./install.sh uninstall`.

## Permissions and DRM rescans

Reading connector state normally works as an unprivileged user. The optional DRM `detect` and `dpms` writes may be rejected by the kernel or driver; HDMIx treats that as non-fatal and continues using the desktop display backend.

Do not run the GUI as root. If a specific driver requires elevated permissions for a DRM recovery operation, configure a narrowly scoped system policy instead of granting the whole application unrestricted root access.

## Troubleshooting

### `GNOME Mutter DBus not reachable`

This is expected outside GNOME or when the Python DBus bindings are missing. Use the appropriate fallback backend, or install the distribution packages for `python3-dbus` and `python3-gi`.

### `Could not apply profile: no supported display backend was found`

Check that you are in a graphical session and that the expected utility is installed:

```bash
echo "$XDG_SESSION_TYPE"
command -v xrandr
command -v wlr-randr
command -v wpctl
```

Only install the utility matching your session. `xrandr` cannot configure a native Wayland compositor unless an X11 session is actually active.

### The monitor is visible in hardware but not in the desktop

Run:

```bash
./hdmix --status
./hdmix --fix
```

Then inspect the kernel connector state and the desktop backend's own output:

```bash
cat /sys/class/drm/card*-*/status
xrandr --query                 # X11
wlr-randr                      # wlroots Wayland
```

### HDMI audio does not switch

Confirm that PipeWire exposes an HDMI sink:

```bash
wpctl status
```

HDMI audio may not appear until the display link is active. Run `./hdmix --gui` and use “Route Audio to HDMI / TV” after enabling the display.

### The GUI does not start

Install the Python dependency in the active environment:

```bash
python3 -m pip install -r requirements.txt
```

For headless machines, use `--status`, the mode flags, or `--daemon` instead of `--gui`.

## Development checks

Run the syntax and smoke checks from the project directory:

```bash
python3 -m py_compile hdmix
python3 -m tokenize -e hdmix >/dev/null
./hdmix --status
```

Hardware-dependent display operations should be tested on the target desktop session with a real external display connected. The fallback commands intentionally depend on the installed compositor and cannot be fully simulated in a headless environment.

## Project layout

```text
HDMIx/
├── hdmix             # Executable daemon, CLI, and PySide6 GUI
├── README.md         # Installation, operation, and troubleshooting guide
└── requirements.txt  # Python package requirements
```

## License

No license file is currently included. Add a `LICENSE` file before distributing HDMIx publicly.
