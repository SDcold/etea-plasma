#!/usr/bin/env bash
# Sets ETEA Plasma up, asking before each step: ETEA Shell in a Plasma session, in place of
# the Plasma desktop and panels, with KWin still managing the windows.
#   ./install.sh              install, or update the session after moving the folder
#   ./install.sh --dry-run    show everything it would do, change nothing
#   ./install.sh --try        swap plasmashell for ETEA in the Plasma session you're in, now
#   ./install.sh --back       and swap back
#   ./install.sh --uninstall  take ETEA Plasma out
set -uo pipefail

shell_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
units="$config_home/systemd/user"
session_file="/usr/share/wayland-sessions/etea-plasma.desktop"
everywhere="$config_home/etea/plasma-everywhere"
# The Plasma parts that stand aside in an ETEA session: the desktop and panels, and the
# splash screen, which waits for them
aside=(plasma-plasmashell plasma-ksplash)

dry=0
mode=install
for arg in "$@"; do
    case "$arg" in
        --dry-run) dry=1 ;;
        --uninstall) mode=uninstall ;;
        --try) mode=try ;;
        --back) mode=back ;;
        -h | --help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (try --help)"; exit 1 ;;
    esac
done

# A little colour, when the terminal has some
if [[ -t 1 ]] && command -v tput >/dev/null && (($(tput colors 2>/dev/null || echo 0) >= 8)); then
    ink=$'\e[0m' dim=$'\e[2m' bold=$'\e[1m' glow=$'\e[38;5;183m' sea=$'\e[38;5;116m' warm=$'\e[38;5;216m' bad=$'\e[38;5;210m'
else
    ink="" dim="" bold="" glow="" sea="" warm="" bad=""
fi

say() { printf '%s\n' "$*"; }
step() { printf '\n%s✦ %s%s\n' "$glow$bold" "$*" "$ink"; }
good() { printf '  %s✓%s %s\n' "$sea" "$ink" "$*"; }
note() { printf '  %s·%s %s\n' "$dim" "$ink" "$*"; }
warn() { printf '  %s!%s %s\n' "$warm" "$ink" "$*"; }
fail() { printf '  %s✗%s %s\n' "$bad" "$ink" "$*"; }

# yes/no, with the answer Enter gives in capitals
ask() {
    local question="$1" default="${2:-y}" hint answer
    [[ "$default" == y ]] && hint="Y/n" || hint="y/N"
    printf '  %s?%s %s %s[%s]%s ' "$glow" "$ink" "$question" "$dim" "$hint" "$ink"
    read -r answer || answer=""
    answer="${answer:-$default}"
    [[ "${answer,,}" == y* || "${answer,,}" == o* ]]
}

# Every change goes through here, so --dry-run can show it instead
run() {
    if ((dry)); then
        printf '  %s(dry run)%s %s\n' "$dim" "$ink" "$*"
        return 0
    fi
    "$@"
}

# Writes stdin to a file, or shows what would be written
write_file() {
    local file="$1" content
    content="$(cat)"
    if ((dry)); then
        printf '  %s(dry run) would write %s:%s\n' "$dim" "$file" "$ink"
        printf '%s\n' "$content" | sed "s/^/      $dim/;s/$/$ink/"
        return 0
    fi
    printf '%s\n' "$content" >"$file"
}

backup() {
    local file="$1" copy
    [[ -f "$file" ]] || return 0
    copy="$file.etea-backup-$(date +%Y%m%d-%H%M%S)"
    # Never over an earlier backup, even one taken the same second
    local n=1 base="$copy"
    while [[ -e "$copy" ]]; do
        copy="$base-$((++n))"
    done
    run cp -p "$file" "$copy" && note "Backed up $(basename "$file") to $(basename "$copy")"
}


# A unit or drop-in from plasma/, with this folder and qs filled in
fill() {
    sed -e "s|@SHELL_DIR@|$shell_dir|g" -e "s|@QS@|$(command -v qs || echo /usr/bin/qs)|g" "$shell_dir/plasma/$1"
}

banner() {
    say ""
    say "  $glow      ✦$ink"
    say "  $glow   ·  │  ·$ink        ${bold}ETEA Plasma$ink"
    say "  $glow  ✦───●───✦$ink     ${dim}Exit The Earth Atmosphere, on KDE Plasma$ink"
    say "  $glow   ·  │  ·$ink"
    say "  $glow      ✦$ink        ${dim}from $shell_dir$ink"
    ((dry)) && say "" && warn "Dry run: nothing will be changed."
}

running_here() {
    pgrep -f "qs -p $shell_dir" >/dev/null
}

# Plasma 6 on Wayland
check_plasma() {
    step "Plasma"
    if ! command -v startplasma-wayland >/dev/null || ! command -v kwin_wayland >/dev/null; then
        fail "Plasma on Wayland isn't installed (no startplasma-wayland or kwin_wayland)."
        return 1
    fi
    local version
    version="$(plasmashell --version 2>/dev/null | awk '{print $2}')"
    if [[ -n "$version" && "${version%%.*}" -lt 6 ]]; then
        fail "Plasma $version is too old: ETEA Plasma needs Plasma 6."
        return 1
    fi
    good "Plasma ${version:-6} with KWin on Wayland."
}

# command → package, for the families we know. "py:<module>" is a Python module.
packages_for() {
    case "$1" in
        arch)
            cat <<'LIST'
qs quickshell-git
cava cava
cliphist cliphist
wl-copy wl-clipboard
brightnessctl brightnessctl
jq jq
curl curl
notify-send libnotify
xdg-user-dir xdg-user-dirs
kdialog kdialog
spectacle spectacle
kscreen-doctor kscreen
qdbus6 qt6-tools
kwriteconfig6 kconfig
busctl systemd
nmcli networkmanager
bluetoothctl bluez-utils
upower upower
powerprofilesctl power-profiles-daemon
pactl libpulse
py:gi python-gobject
py:evdev python-evdev
LIST
            ;;
        fedora)
            cat <<'LIST'
qs quickshell
cava cava
cliphist cliphist
wl-copy wl-clipboard
brightnessctl brightnessctl
jq jq
curl curl
notify-send libnotify
xdg-user-dir xdg-user-dirs
kdialog kdialog
spectacle spectacle
kscreen-doctor kscreen
qdbus6 qt6-qttools
kwriteconfig6 kf6-kconfig
busctl systemd
nmcli NetworkManager
bluetoothctl bluez
upower upower
powerprofilesctl power-profiles-daemon
pactl pulseaudio-utils
py:gi python3-gobject
py:evdev python3-evdev
LIST
            ;;
    esac
}

has() {
    if [[ "$1" == py:* ]]; then
        python3 -c "import ${1#py:}" 2>/dev/null
    else
        command -v "$1" >/dev/null
    fi
}

family=""
detect_family() {
    if command -v pacman >/dev/null; then
        family=arch
    elif command -v dnf >/dev/null; then
        family=fedora
    fi
}

install_packages() {
    step "What ETEA needs"
    detect_family
    local wanted=() missing=() command package
    while read -r command package; do
        has "$command" && continue
        missing+=("${command#py:}")
        wanted+=("$package")
    done < <(packages_for "${family:-arch}")

    if ((${#wanted[@]} == 0)); then
        good "Everything is there."
        return 0
    fi
    warn "Missing: ${missing[*]}"
    if [[ -z "$family" ]]; then
        warn "Your distribution isn't one this script knows. Please install whatever provides those."
        return 0
    fi

    local installer=()
    if [[ "$family" == arch ]]; then
        if command -v paru >/dev/null; then
            installer=(paru -S --needed)
        elif command -v yay >/dev/null; then
            installer=(yay -S --needed)
        elif [[ " ${wanted[*]} " == *" quickshell-git "* ]]; then
            warn "Quickshell comes from the AUR, and no AUR helper (paru or yay) was found."
            warn "Install quickshell-git yourself, then run this again."
            local repo=()
            for package in "${wanted[@]}"; do
                [[ "$package" != quickshell-git ]] && repo+=("$package")
            done
            wanted=("${repo[@]}")
            ((${#wanted[@]})) || return 0
            installer=(sudo pacman -S --needed)
        else
            installer=(sudo pacman -S --needed)
        fi
    else
        installer=(sudo dnf install)
    fi

    say ""
    note "${installer[*]} ${wanted[*]}"
    if ask "Install them now?" y; then
        if ! run "${installer[@]}" "${wanted[@]}"; then
            fail "The install didn't finish. You can run the line above yourself and come back."
        fi
    else
        note "Skipped. ETEA will run, but whatever uses those will be missing."
    fi
}

# Super on its own opens the launcher through a small listener on the keyboard, which needs
# the input group
super_key() {
    step "Super on its own"
    if id -nG "$USER" | tr ' ' '\n' | grep -qx input; then
        good "You're in the input group: a tap on Super opens the launcher."
        return 0
    fi
    note "A tap on Super opens ETEA's launcher through a listener that reads the keyboard,"
    note "which needs the input group. Without it, Super + Space still opens it."
    if ask "Add $USER to the input group? (takes effect at the next login)" y; then
        run sudo usermod -aG input "$USER" && good "Added."
    fi
}

# The entry at the login screen, and the units that make the swap in it
session() {
    step "The Plasma (ETEA) session"
    if [[ -f "$session_file" ]] && cmp -s "$session_file" "$shell_dir/plasma/etea-plasma.desktop"; then
        good "\"Plasma (ETEA)\" is already offered at the login screen."
    elif ask "Add \"Plasma (ETEA)\" to the sessions offered at the login screen? (needs sudo)" y; then
        run sudo install -Dm644 "$shell_dir/plasma/etea-plasma.desktop" "$session_file" &&
            good "Added. Pick it at the login screen, next to Plasma."
    else
        note "Skipped. ETEA can still take every Plasma session (next step), or try it with --try."
    fi

    run mkdir -p "$units"
    fill etea-plasma.service | write_file "$units/etea-plasma.service"
    fill etea-plasma-clipboard.service | write_file "$units/etea-plasma-clipboard.service"
    local part
    for part in "${aside[@]}"; do
        run mkdir -p "$units/$part.service.d"
        fill stand-aside.conf | write_file "$units/$part.service.d/etea.conf"
    done
    run systemctl --user daemon-reload
    run systemctl --user --quiet enable etea-plasma.service etea-plasma-clipboard.service
    good "ETEA starts in place of plasmashell in the Plasma (ETEA) session."

    if [[ -e "$everywhere" ]]; then
        good "ETEA also takes every Plasma session (remove $everywhere to stop that)."
    elif ask "Use ETEA in every Plasma session too, not only Plasma (ETEA)?" n; then
        run mkdir -p "$(dirname "$everywhere")"
        run touch "$everywhere"
        good "Every Plasma session is ETEA's now."
    fi
}

# kitty in the world's colours: one include line at the end of kitty.conf
kitty_conf="$config_home/kitty/kitty.conf"
kitty_line="include ~/.config/etea/kitty-colors.conf"

terminal_colours() {
    command -v kitty >/dev/null || return 0
    step "kitty"
    if [[ -f "$kitty_conf" ]] && grep -qxF -e "$kitty_line" "$kitty_conf"; then
        good "kitty already wears the world's colours."
        return 0
    fi
    ask "Let kitty wear the world's colours? It adds one line to kitty.conf." y || return 0
    run mkdir -p "$(dirname "$kitty_conf")"
    backup "$kitty_conf"
    { [[ -f "$kitty_conf" ]] && cat "$kitty_conf"; printf '\n# The world'"'"'s colours, written by ETEA\n%s\n' "$kitty_line"; } | write_file "$kitty_conf"
    good "kitty follows the world. Turn it off in Settings › Windows."
}

in_plasma() {
    [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* && -n "${WAYLAND_DISPLAY:-}" ]]
}

# Swap plasmashell for ETEA in the session you're in, until --back or the next login
try_now() {
    banner
    step "Trying ETEA in this session"
    if ! in_plasma; then
        fail "This isn't a Plasma session on Wayland."
        exit 1
    fi
    if running_here; then
        good "ETEA is already running."
        return 0
    fi
    run systemctl --user stop plasma-plasmashell.service
    if ((dry)); then
        run setsid -f qs -p "$shell_dir"
    else
        setsid -f qs -p "$shell_dir" >/dev/null 2>&1
        setsid -f sh -c 'wl-paste --type text --watch cliphist store' >/dev/null 2>&1
    fi
    good "ETEA is up. ./install.sh --back brings the Plasma desktop back."
}

swap_back() {
    banner
    step "Back to the Plasma desktop"
    if running_here; then
        run pkill -f "qs -p $shell_dir"
    fi
    run pkill -f "wl-paste --type text --watch cliphist store"
    run systemctl --user start plasma-plasmashell.service
    good "plasmashell is back."
}

uninstall() {
    banner
    step "Taking ETEA Plasma out"
    run systemctl --user --quiet disable etea-plasma.service etea-plasma-clipboard.service
    run rm -f "$units/etea-plasma.service" "$units/etea-plasma-clipboard.service"
    local part
    for part in "${aside[@]}"; do
        run rm -f "$units/$part.service.d/etea.conf"
        run rmdir --ignore-fail-on-non-empty "$units/$part.service.d" 2>/dev/null
    done
    run rm -f "$everywhere"
    run systemctl --user daemon-reload
    good "Plasma starts its own desktop again in every session."
    if [[ -f "$session_file" ]] && ask "Remove \"Plasma (ETEA)\" from the login screen? (needs sudo)" y; then
        run sudo rm -f "$session_file" && good "Removed."
    fi
    if running_here && ask "Stop the running ETEA and bring plasmashell back now?" y; then
        run pkill -f "qs -p $shell_dir"
        run systemctl --user start plasma-plasmashell.service
    fi
    if [[ -f "$kitty_conf" ]] && grep -qxF -e "$kitty_line" "$kitty_conf" && ask "Stop kitty from wearing the world's colours?" y; then
        backup "$kitty_conf"
        grep -vxF -e "$kitty_line" -e "# The world's colours, written by ETEA" "$kitty_conf" | write_file "$kitty_conf"
        good "kitty keeps its own colours again."
    fi
    note "Your settings stay in ~/.config/etea, shared with ETEA Shell on Hyprland."
    say ""
}

goodbye() {
    say ""
    say "  ${bold}Ready for orbit.$ink Log out and pick ${sea}Plasma (ETEA)$ink at the login screen,"
    say "  or try it right now with ${sea}./install.sh --try$ink. A few keys to start with:"
    say "  ${sea}Super$ink           the launcher (or Super + Space)"
    say "  ${sea}Super + I$ink       settings"
    say "  ${sea}Super + /$ink       every shortcut"
    say "  ${dim}They're KWin shortcuts, changed in System Settings › Shortcuts › KWin.$ink"
    say "  ${dim}Right click the empty sky to add widgets.$ink"
    say ""
}

case "$mode" in
    uninstall) uninstall; exit 0 ;;
    try) try_now; exit 0 ;;
    back) swap_back; exit 0 ;;
esac

banner
check_plasma || exit 1
install_packages
super_key
session
terminal_colours
goodbye
