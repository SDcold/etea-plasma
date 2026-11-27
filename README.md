<img src="assets/logo.png" width="112" alt="The ETEA logo: three golden four-pointed stars">

# ETEA Plasma

**Exit The Earth Atmosphere, on KDE Plasma.** [ETEA Shell](https://github.com/SDcold/etea-shell)
brought to a Plasma session: the world, the bar, the widgets, the menus and the panels of ETEA,
built on [Quickshell](https://quickshell.outfoxxed.me), in place of the Plasma desktop and panels,
while KWin keeps managing your windows, desktops and effects.

![The desktop on Vesper: a sky clock, karaoke lyrics, weather, music, calendar, the machine as a constellation and the music rising from the ground](doc/Screenshots/Desktop1.png)

ETEA Shell was made for Hyprland, where it also turns the planet when you change pages, draws
the windows' frames and locks the screen. ETEA Plasma is the same shell dressing up Plasma
instead: KWin stays in charge of everything that touches windows, and ETEA paints the sky
around them. Pick **Plasma (ETEA)** at the login screen and the rest of Plasma (KWin, System
Settings, Dolphin, KDE Connect, the screen locker) is still there, just without its panels.

> ⚠️ Young and experimental. It's ETEA Shell plus a bridge to KWin, tested on Plasma 6.8 with
> KWin on Wayland, on Arch (CachyOS). Expect rough edges, and please say what you find in an
> issue.

## What you get

- **Worlds, not themes.** Each planet brings its own sky, ground and colours, and you can make
  one from any picture.
- **A bar you arrange.** Islands, a band or bare sky, any module on any end. Your Plasma virtual
  desktops show as pages: a tiny constellation each, one star per window, a click to go there.
- **Menus and panels** for sound (per-app volume, output and microphone), Wi-Fi and VPN,
  Bluetooth (with pairing), power, calendar and moon, music, keyboard languages, and a control
  centre with quick tiles and a notification journal grouped by app.
- **Desktop widgets** written straight on the sky or set in porthole cards: clock, system,
  music, weather, calendar, tasks, a photo frame, and karaoke lyrics that light up as the song
  goes.
- **A launcher shaped like a sky map.** Apps by constellation, your favourites brightest. It also
  does maths (`sqrt(2)*pi`), commands (`>`), emoji (`:heart`, `:cœur`), web searches (`?`), and
  finds your open windows.
- **Everyday tools:** clipboard history with image previews, captures (through Spectacle), KWin's
  colour picker and night light, stay-awake, battery alerts, OSDs.
- **French and English**, and adding a language is one JSON file.

| | |
|---|---|
| ![The same desktop on Néré, the ocean world](doc/Screenshots/Desktop2.png) | ![And on Aster, the evening that never ends](doc/Screenshots/Desktop3.png) |
| Néré, the ocean world | Aster, the evening that never ends |
| ![The launcher: apps as constellations, your favourites brightest](doc/Screenshots/Launcher.png) | ![Settings, where you choose your world or make one from a picture](doc/Screenshots/settings.png) |
| The launcher | Settings: choose your world |

The screenshots come from ETEA Shell on Hyprland; on Plasma the windows wear KWin's own
decorations.

### What stays with Plasma

Some of ETEA Shell needs a compositor that lets the shell take part in drawing windows, which
KWin doesn't. So on Plasma:

| ETEA Shell on Hyprland | ETEA Plasma |
|---|---|
| The planet turns when you change pages, the orbit view (`Super + Tab`) | KWin switches desktops its own way (its slide, its Overview on `Super + W`) |
| Windows born from a star, ink frames, glow, gaps, glass | KWin's decorations, effects and rules |
| ETEA's lock screen with its scenes | Plasma's screen locker, `Super + L` and on idle as Plasma sets it |
| ETEA's capture overlay and screen recording | Spectacle, in region mode |
| hyprsunset, hyprpicker | KWin's Night Light (held always on while it's on) and colour picker |
| Keyboard layouts set by ETEA | Plasma's own layouts, which Settings › Language reads and writes |
| Screens through hyprctl | Screens through `kscreen-doctor` (no mirroring yet) |

## How it works

Quickshell can draw ETEA's layers on KWin (it speaks the layer-shell protocol), but KWin has no
socket a shell can listen to like Hyprland's or niri's. ETEA Plasma bridges that gap:

- **`scripts/kwin-bridge.py`** starts with the shell. It takes the name `org.etea.Plasma` on the
  session bus and loads **`scripts/kwin/etea.js`** into KWin as a KWin script.
- The script tells the bridge about the virtual desktops, the windows and the active screen
  whenever they change, and the bridge hands that to the shell as JSON lines.
- The shell answers through the bridge ("go to desktop 3", "raise this window"), and the script
  carries it out inside KWin. KWin scripts can't be called over D-Bus, so the script keeps one
  call to the bridge waiting, and the bridge answers it with the next thing to do.
- ETEA's shortcuts are registered by that script as **KWin shortcuts**: they show in System
  Settings › Shortcuts › KWin as "ETEA: …", where you can change them.
- Keyboard layouts go through KWin's `org.kde.keyboard` object.

The bridge takes the script back out of KWin when the shell stops.

In the **Plasma (ETEA)** session, two systemd drop-ins keep `plasmashell` and the splash screen
from starting, and a user unit starts ETEA instead. They ask `scripts/plasma-session.sh` whose
session it is, which reads the session the login manager names in `DESKTOP_SESSION` afresh at
each login. Your regular Plasma session is left as it was.

## Requirements

- **KDE Plasma 6 on Wayland** (tested on 6.8).
- **Quickshell 0.2.1 or newer**, with its Pipewire, Mpris, UPower, Bluetooth, Networking, Pam,
  Polkit and Notifications services (the AUR `quickshell-git` package has them all).
- Python 3 with **PyGObject** (the bridge) and **python-evdev** (so a tap on Super opens the
  launcher; you need to be in the `input` group for it).
- PipeWire with `pactl`, NetworkManager, BlueZ, UPower and power-profiles-daemon.
- Command-line helpers: `cava`, `cliphist`, `wl-clipboard`, `brightnessctl`, `jq`, `curl`,
  `libnotify`, `xdg-user-dirs`, `kdialog`, and from Plasma itself `spectacle`, `kscreen-doctor`,
  `qdbus6` and `kwriteconfig6`.

The Poppins font and the icons ship with the shell, nothing to install there.

On Arch, something like:

```sh
yay -S quickshell-git cava cliphist wl-clipboard brightnessctl jq curl libnotify xdg-user-dirs \
    kdialog spectacle kscreen qt6-tools kconfig networkmanager bluez-utils upower \
    power-profiles-daemon libpulse python-gobject python-evdev
```

## Installation

### The guided way

```sh
git clone https://github.com/SDcold/etea-plasma.git ~/.config/etea-plasma
~/.config/etea-plasma/install.sh
```

The installer asks before every change. It:

1. checks for Plasma 6 on Wayland,
2. installs what's missing (Arch and Fedora),
3. offers to add you to the `input` group for the Super key,
4. adds **Plasma (ETEA)** to the login screen (this needs `sudo`, for
   `/usr/share/wayland-sessions`),
5. sets up the systemd user units,
6. can also let kitty wear the world's colours.

Then log out and pick **Plasma (ETEA)**.

- `install.sh --dry-run` shows everything it would do without touching anything.
- `install.sh --try` swaps plasmashell for ETEA right now, in the Plasma session you're in;
  `install.sh --back` swaps it back. Nothing is kept: the next login is plain Plasma again.
- `install.sh --uninstall` takes everything back out.

The installer can also give ETEA **every** Plasma session, not only Plasma (ETEA): that's the
file `~/.config/etea/plasma-everywhere`, delete it to stop.

### By hand

1. **Get it**:

   ```sh
   git clone https://github.com/SDcold/etea-plasma.git ~/.config/etea-plasma
   ```

2. **Add the session** to the login screen:

   ```sh
   sudo install -Dm644 ~/.config/etea-plasma/plasma/etea-plasma.desktop \
       /usr/share/wayland-sessions/etea-plasma.desktop
   ```

3. **Install the units** from `plasma/`, replacing `@SHELL_DIR@` with the folder you cloned to
   and `@QS@` with the path of `qs`:
   - `etea-plasma.service` and `etea-plasma-clipboard.service` go in
     `~/.config/systemd/user/`;
   - `stand-aside.conf` goes in both
     `~/.config/systemd/user/plasma-plasmashell.service.d/etea.conf` and
     `~/.config/systemd/user/plasma-ksplash.service.d/etea.conf`.

   Then:

   ```sh
   systemctl --user daemon-reload
   systemctl --user enable etea-plasma.service etea-plasma-clipboard.service
   ```

4. **kitty in the world's colours** (optional). At the end of `~/.config/kitty/kitty.conf`:

   ```ini
   include ~/.config/etea/kitty-colors.conf
   ```

## First steps

| Keys | What happens |
|---|---|
| `Super` or `Super + Space` | The launcher |
| KWin's own (`Ctrl + F1 …` out of the box) | Go to a desktop |
| `Super + A` / `Super + N` | Left panel (calendar, tasks, focus timer) / control centre |
| `Super + V` | Clipboard |
| `Super + Shift + S` | Capture, with Spectacle |
| `Super + I` | Settings |
| `Ctrl + Super + T` | Wallpaper |
| `Super + Escape` | Session menu |
| `Super + L` | Lock (Plasma's locker) |
| `Super + /` | Every shortcut |

They're KWin shortcuts: change them in System Settings › Shortcuts › KWin. If one is already
taken by something else in Plasma (Plasma gives `Super + A` to activities, for one), KWin leaves
ETEA's without a key until you free it there. Right click the empty sky to add widgets.

## Settings and ETEA Shell

ETEA Plasma keeps its settings in `~/.config/etea/settings.json`, **the same file as ETEA
Shell**. If you also use ETEA on Hyprland, your world, bar and widgets follow you from one
session to the other. Settings that only mean something on Hyprland (page turns, window looks,
the lock screen) are left out of the Settings window on Plasma, and kept for when you're back on
Hyprland.

## Updating

**Settings › About** checks GitHub for anything new and updates in one press, then the shell
reloads by itself. That works for a `git clone` install. By hand:

```sh
cd ~/.config/etea-plasma && git pull
```

ETEA Plasma follows ETEA Shell: its changes come in from upstream (the `upstream` remote in a
working copy, `https://github.com/SDcold/etea-shell`) and are merged here with the Plasma
parts on top.

## Configuration

Settings write to `~/.config/etea/settings.json`, and editing that file by hand works too: the
shell picks changes up live. A few things can be driven from scripts over IPC:

```sh
qs ipc -p ~/.config/etea-plasma call launcher toggle     # the launcher
qs ipc -p ~/.config/etea-plasma call panels right        # the control centre
qs ipc -p ~/.config/etea-plasma call wake toggle         # stay awake on/off
qs ipc -p ~/.config/etea-plasma call desk state          # where the widgets are
```

`qs ipc -p ~/.config/etea-plasma show` lists everything that's available.

Weather comes from [Open-Meteo](https://open-meteo.com) (with a rough location from
[ipinfo.io](https://ipinfo.io) unless you type a city), lyrics from [LRCLIB](https://lrclib.net).
Both are only asked while their widget is on your desktop.

## Hacking on it

The whole shell is QML, and hot reload is on, so saving a file updates the desktop under your
eyes. The Plasma parts:

- `services/Compositor.qml` picks the compositor (Hyprland, niri or Plasma) and holds the
  workspaces, windows and layouts in one shape for all of them;
- `scripts/kwin-bridge.py` and `scripts/kwin/etea.js` are the bridge to KWin;
- `modules/plasma/` holds what only runs on Plasma;
- `plasma/` holds the session file and the systemd units.

To try a change without touching your session, run it in a KWin of its own, invisible, with its
own D-Bus:

```sh
dbus-run-session sh -c 'kwin_wayland --virtual --socket wayland-test --width 1600 --height 900 &
    sleep 3; KDE_FULL_SESSION=true XDG_CURRENT_DESKTOP=KDE WAYLAND_DISPLAY=wayland-test \
    qs -p ~/.config/etea-plasma'
```

Then `spectacle -b -n -f -o shot.png`, run with the same `WAYLAND_DISPLAY` inside that session,
takes a picture of it. Set `XDG_CONFIG_HOME` to a scratch folder as well if your own Plasma
settings shouldn't be touched.

## Credits

- [ETEA Shell](https://github.com/SDcold/etea-shell), which this is, on Plasma.
- [Quickshell](https://quickshell.outfoxxed.me) by outfoxxed, which makes all of this possible.
- [KDE Plasma](https://kde.org/plasma-desktop) and KWin, which do the rest.
- Icons: [Phosphor](https://phosphoricons.com) (MIT) and [Material Symbols](https://fonts.google.com/icons)
  (Apache 2.0), to pick from in Settings › Bar › Icons.
- Font: [Poppins](https://fonts.google.com/specimen/Poppins) (SIL Open Font License).
- Emoji names: Unicode and CLDR data (Unicode License v3).
- Lyrics: [LRCLIB](https://lrclib.net). Weather: [Open-Meteo](https://open-meteo.com).
- Ideas borrowed with love from [end4's dots](https://github.com/end-4/dots-hyprland) and
  [Caelestia](https://github.com/caelestia-dots/shell).

## License

ETEA Plasma, like ETEA Shell, is free software under the
[GNU General Public License v3.0](LICENSE): use it, study it, change it and share it, as long as
what you share stays under the same terms. That covers the code and the artwork made for it.
Poppins, Material Symbols and Phosphor keep their own licenses (`assets/fonts/OFL.txt`,
`assets/icons/LICENSE.txt` and `assets/icons/phosphor/LICENSE.txt`).
