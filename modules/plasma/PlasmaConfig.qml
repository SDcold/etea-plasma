import QtQuick
import Quickshell
import Quickshell.Io

// On Plasma, ETEA's shortcuts are KWin's: scripts/kwin/etea.js registers them, so they show
// and can be changed in System Settings, under Shortcuts › KWin, as "ETEA: …". KWin gives a
// bare Super to plasmashell's launcher, which doesn't run here, so Super on its own reaches
// ETEA's launcher through the same small listener as on niri.
Scope {
    Process {
        id: superTap

        running: true
        command: ["python3", Quickshell.shellPath("scripts/super-tap.py"), Quickshell.shellPath("").replace(/\/$/, "")]
        stderr: SplitParser {
            onRead: line => console.warn("ETEA", line)
        }
        // Back after a crash, but not when it can't read the keyboard at all
        onExited: code => {
            if (code !== 1)
                retap.restart();
        }
    }

    Timer {
        id: retap

        interval: 3000
        onTriggered: superTap.running = true
    }
}
