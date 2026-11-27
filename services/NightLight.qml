pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The warm screen for the evening, through hyprsunset. If it isn't running yet, the first
// press starts it. On Plasma it's KWin's own Night Light, held on all the time while it's on.
Singleton {
    id: root

    // Plasma: KWin's Night Light set to always on, at our warmth, or off
    function plasmaNight(on, warmth) {
        writer.exec(["sh", "-c", `kwriteconfig6 --file kwinrc --group NightColor --key Active ${on} && kwriteconfig6 --file kwinrc --group NightColor --key Mode Constant && kwriteconfig6 --file kwinrc --group NightColor --key NightTemperature ${warmth} && qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure`]);
        settle.restart();
    }

    property bool available: false // hyprsunset is installed
    property bool running: false // and answering through hyprctl
    property int temperature: 6500
    readonly property bool on: temperature < 5800
    readonly property int warm: Config.nightWarmth

    // Moving the slider while it's on warms the screen right away
    onWarmChanged: {
        if (on && running && Compositor.plasma) {
            plasmaNight(true, warm);
            temperature = warm;
        } else if (on && running) {
            writer.exec(["hyprctl", "hyprsunset", "temperature", String(warm)]);
            temperature = warm;
        }
    }

    function toggle() {
        if (Compositor.plasma)
            plasmaNight(!on, warm);
        else if (running)
            writer.exec(["hyprctl", "hyprsunset", ...(on ? ["identity"] : ["temperature", String(warm)])]);
        else if (!on) {
            Quickshell.execDetached(["hyprsunset", "-t", String(warm)]);
            settle.restart();
        }
        temperature = on ? 6500 : warm;
        running = true;
    }

    Process {
        id: writer
    }

    Process {
        command: ["sh", "-c", Compositor.plasma ? "command -v kwriteconfig6 && command -v qdbus6" : "command -v hyprsunset"]
        running: true
        onExited: code => root.available = code === 0
    }

    Process {
        id: reader

        command: Compositor.plasma ? ["sh", "-c", "[ \"$(qdbus6 org.kde.KWin /org/kde/KWin/NightLight org.kde.KWin.NightLight.running)\" = true ] && qdbus6 org.kde.KWin /org/kde/KWin/NightLight org.kde.KWin.NightLight.targetTemperature || echo 6500"] : ["hyprctl", "hyprsunset", "temperature"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = parseInt(text);
                root.running = !isNaN(value);
                // Without hyprsunset, nothing is warming the screen
                root.temperature = root.running ? value : 6500;
            }
        }
    }

    // Asks again once a freshly started hyprsunset has had time to answer
    Timer {
        id: settle

        interval: 1500
        onTriggered: reader.running = true
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: 30000
        onTriggered: reader.running = true
    }
}
