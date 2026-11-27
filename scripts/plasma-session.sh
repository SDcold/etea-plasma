#!/bin/sh
# Says whether this Plasma session is ETEA's: exits 0 when it is, 1 when it's plain Plasma.
# The systemd units installed by install.sh ask it before starting ETEA or plasmashell.
# It's ETEA's when "Plasma (ETEA)" was picked at the login screen (the login manager names the
# session file in DESKTOP_SESSION, afresh at each login), or in every Plasma session once
# ~/.config/etea/plasma-everywhere exists.
case "${DESKTOP_SESSION:-}" in
    *etea-plasma*) exit 0 ;;
esac
[ -e "${XDG_CONFIG_HOME:-$HOME/.config}/etea/plasma-everywhere" ] && exit 0
exit 1
