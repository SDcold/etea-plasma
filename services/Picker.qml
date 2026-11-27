pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Picks a colour anywhere on screen and copies it, then says which one.
Singleton {
    id: root

    function pick() {
        picker.running = true;
    }

    Process {
        id: picker

        // On Plasma, KWin's own picker, which answers with the colour as (ARGB): copied by hand
        command: Compositor.plasma ? ["sh", "-c", `value=$(busctl --user --timeout=120 call org.kde.KWin /ColorPicker org.kde.kwin.ColorPicker pick | awk '{print $2}') && [ -n "$value" ] && hex=$(printf '#%06x' $((value & 0xffffff))) && printf %s "$hex" | wl-copy && echo "$hex"`] : ["hyprpicker", "-a", "-f", "hex"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    announcer.exec(["notify-send", "-a", Lang.t("Pipette"), Lang.t("Couleur copiée"), text.trim()]);
            }
        }
    }

    Process {
        id: announcer
    }
}
