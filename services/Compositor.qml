pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// What the shell asks of the compositor it runs on, Hyprland, niri or KWin on Plasma, in one
// place. On niri and Plasma ETEA is only the decoration: the world, the bar, the widgets and
// the panels, while the compositor keeps its own workspaces and animations.
Singleton {
    id: root

    readonly property string name: {
        if (Quickshell.env("NIRI_SOCKET"))
            return "niri";
        if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
            return "hyprland";
        if (Quickshell.env("KDE_FULL_SESSION") || (Quickshell.env("XDG_CURRENT_DESKTOP") ?? "").split(":").includes("KDE"))
            return "plasma";
        return "hyprland";
    }
    readonly property bool niri: name === "niri"
    readonly property bool plasma: name === "plasma"
    readonly property bool hyprland: name === "hyprland"
    // Somewhere ETEA only dresses up: no page turns, no window looks of its own
    readonly property bool decor: niri || plasma

    // The compositor's state, the same shape whichever tells it: workspaces { id, idx, name,
    // output, is_active, is_focused }, windows { id, title, app_id, workspace_id, is_focused,
    // … }. On niri from its event stream, on Plasma from KWin through scripts/kwin-bridge.py,
    // where workspaces are the virtual desktops, numbered from 1 and shown on every screen.
    property var workspaces: []
    property var windows: []
    property var outputs: ({}) // niri: name → { logical: { width, height, … } }
    property var layouts: ({ names: [], codes: [], current_idx: 0 })
    property string activeOutput: "" // Plasma: the screen KWin works on

    // The output you're working on, by name, and as a screen to put a window on
    readonly property string focusedOutput: {
        if (niri)
            return workspaces.find(workspace => workspace.is_focused)?.output ?? "";
        if (plasma)
            return activeOutput;
        return Hyprland.focusedMonitor?.name ?? "";
    }
    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === focusedOutput) ?? Quickshell.screens[0] ?? null

    // The workspaces on one output, top to bottom
    function workspacesOn(output) {
        return workspaces.filter(workspace => workspace.output === output).sort((a, b) => a.idx - b.idx);
    }

    // A window on all of Plasma's desktops is on each of them
    function windowsOn(workspaceId) {
        return windows.filter(window => window.workspace_id === workspaceId || window.on_all || window.desktops?.includes(workspaceId));
    }

    // niri shows fullscreen as a window as big as its output; KWin says so
    function fullscreenOn(output) {
        const workspace = workspaces.find(w => w.output === output && w.is_active);
        if (!workspace)
            return false;
        if (plasma)
            return windowsOn(workspace.id).some(window => window.fullscreen && !window.minimized && window.output === output);
        const size = outputs[output]?.logical;
        if (!size)
            return false;
        return windowsOn(workspace.id).some(window => window.layout?.window_size?.[0] >= size.width && window.layout?.window_size?.[1] >= size.height);
    }

    function niriAction(args) {
        Quickshell.execDetached(["niri", "msg", "action"].concat(args));
    }

    // --- What the shell asks for, wherever it runs ---

    // A workspace by its number, as the bar counts them
    function focusWorkspace(idx) {
        if (niri)
            niriAction(["focus-workspace", String(idx)]);
        else if (plasma)
            bridge.ask(`desktop ${idx}`);
    }

    function focusWindow(id) {
        if (niri)
            niriAction(["focus-window", "--id", String(id)]);
        else if (plasma)
            bridge.ask(`focus ${id}`);
    }

    function closeWindow() {
        if (niri)
            niriAction(["close-window"]);
        else if (plasma)
            bridge.ask("close active");
    }

    // The keyboard's next layout, or one by its place in the list
    function switchLayout(index) {
        const which = index === undefined ? "next" : String(index);
        if (niri)
            niriAction(["switch-layout", which]);
        else if (plasma)
            bridge.ask(`layout ${which}`);
    }

    // Plasma only: the keyboard's layouts, by code, written to Plasma's own settings
    function setLayouts(codes) {
        if (plasma)
            bridge.ask(`layouts ${codes.join(",")}`);
    }

    // Leaving the session, which the compositor ends
    readonly property var quitCommand: niri ? ["niri", "msg", "action", "quit", "--skip-confirmation"] : plasma ? ["qdbus6", "org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown.logout"] : ["hyprctl", "dispatch", "hl.dsp.exit()"]

    // One event from niri, applied to what we know
    function apply(event) {
        const [kind, data] = Object.entries(event)[0] ?? [];
        switch (kind) {
        case "WorkspacesChanged":
            workspaces = data.workspaces;
            break;
        case "WorkspaceActivated": {
            const output = workspaces.find(w => w.id === data.id)?.output;
            workspaces = workspaces.map(w => Object.assign({}, w, {
                is_active: w.id === data.id || (w.output !== output && w.is_active),
                is_focused: data.focused ? w.id === data.id : w.is_focused
            }));
            break;
        }
        case "WorkspaceActiveWindowChanged":
            workspaces = workspaces.map(w => w.id === data.workspace_id ? Object.assign({}, w, { active_window_id: data.active_window_id }) : w);
            break;
        case "WindowsChanged":
            windows = data.windows;
            break;
        case "WindowOpenedOrChanged": {
            const others = windows.filter(w => w.id !== data.window.id);
            windows = (data.window.is_focused ? others.map(w => Object.assign({}, w, { is_focused: false })) : others).concat([data.window]);
            break;
        }
        case "WindowClosed":
            windows = windows.filter(w => w.id !== data.id);
            break;
        case "WindowFocusChanged":
            windows = windows.map(w => w.is_focused === (w.id === data.id) ? w : Object.assign({}, w, { is_focused: w.id === data.id }));
            break;
        case "WindowLayoutsChanged": {
            const layouts = new Map(data.changes);
            windows = windows.map(w => layouts.has(w.id) ? Object.assign({}, w, { layout: layouts.get(w.id) }) : w);
            break;
        }
        case "KeyboardLayoutsChanged":
            layouts = Object.assign({ codes: [] }, data.keyboard_layouts);
            break;
        case "KeyboardLayoutSwitched":
            layouts = Object.assign({}, layouts, { current_idx: data.idx });
            break;
        }
    }

    // The stream opens with the whole state, then tells each change
    Process {
        id: events

        running: root.niri
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.apply(JSON.parse(line));
                } catch (error) {
                    console.warn("ETEA niri: can't read an event,", error);
                }
            }
        }
        onExited: reopen.restart()
    }

    Timer {
        id: reopen

        interval: 1000
        onTriggered: events.running = root.niri
    }

    // The outputs' sizes, which the stream doesn't carry, read again when niri reloads
    Process {
        id: outputs

        running: root.niri
        command: ["niri", "msg", "--json", "outputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.outputs = JSON.parse(text);
                } catch (error) {
                    console.warn("ETEA niri: can't read the outputs,", error);
                }
            }
        }
    }

    // --- Plasma: KWin, through the bridge ---

    // KWin's desktops are the same on every screen: each screen gets its own copy of them
    function readPlasma(state) {
        const screens = state.outputs.length ? state.outputs : Quickshell.screens.map(screen => screen.name);
        activeOutput = state.output || screens[0] || "";
        const list = [];
        for (const output of screens)
            for (const desktop of state.desktops)
                list.push({ id: desktop.idx, idx: desktop.idx, name: desktop.name, output: output, is_active: desktop.idx === state.current, is_focused: desktop.idx === state.current && output === activeOutput });
        workspaces = list;
        windows = state.windows;
    }

    Process {
        id: bridge

        property var queue: []

        function ask(line) {
            if (running)
                write(line + "\n");
            else
                queue.push(line);
        }

        running: root.plasma
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellPath("scripts/kwin-bridge.py"), Quickshell.shellPath("").replace(/\/$/, "")]
        onStarted: {
            for (const line of queue.splice(0))
                write(line + "\n");
        }
        stdout: SplitParser {
            onRead: line => {
                try {
                    const message = JSON.parse(line);
                    if (message.state)
                        root.readPlasma(message.state);
                    else if (message.layouts)
                        root.layouts = message.layouts;
                } catch (error) {
                    console.warn("ETEA Plasma: can't read the bridge,", error);
                }
            }
        }
        stderr: SplitParser {
            onRead: line => console.warn("ETEA", line)
        }
        // Back after a crash, KWin restarting with it
        onExited: rebridge.restart()
    }

    Timer {
        id: rebridge

        interval: 2000
        onTriggered: bridge.running = root.plasma
    }
}
