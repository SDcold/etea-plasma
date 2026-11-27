// ETEA Plasma's eyes and hands inside KWin. Loaded by scripts/kwin-bridge.py, it tells the
// bridge (on D-Bus, as org.etea.Plasma) about the desktops, the windows and the screen in
// use, registers ETEA's shortcuts with KWin, and carries out what the shell asks: going to
// a desktop, raising or closing a window. KWin scripts can't be called over D-Bus, so it
// keeps one call to the bridge's Next() waiting, and the bridge answers it with the next
// thing to do.

const BUS = "org.etea.Plasma";
const PATH = "/org/etea/Plasma";

function call(method, ...args) {
    callDBus(BUS, PATH, BUS, method, ...args);
}

// Desktops are numbered from 1 in the order KWin lays them out, which is what ETEA calls pages
function position(desktop) {
    return workspace.desktops.indexOf(desktop) + 1;
}

function shown(window) {
    return (window.normalWindow || window.dialog) && !window.skipTaskbar && !window.deleted;
}

function describe(window) {
    return {
        id: window.internalId.toString(),
        title: window.caption,
        app_id: window.desktopFileName || window.resourceClass,
        desktops: window.onAllDesktops ? [] : window.desktops.map(position),
        on_all: window.onAllDesktops,
        workspace_id: window.onAllDesktops ? null : position(window.desktops[0]),
        is_focused: window === workspace.activeWindow,
        fullscreen: window.fullScreen,
        minimized: window.minimized,
        output: window.output ? window.output.name : "",
        pid: window.pid
    };
}

// Several changes often come together (a window opening raises it too): they're sent once
let queued = false;
const later = new QTimer();
later.singleShot = true;
later.interval = 30;
later.timeout.connect(send);

function tell() {
    if (!queued) {
        queued = true;
        later.start();
    }
}

function send() {
    queued = false;
    call("State", JSON.stringify({
        desktops: workspace.desktops.map((desktop, index) => ({ idx: index + 1, name: desktop.name })),
        current: position(workspace.currentDesktop),
        output: workspace.activeScreen ? workspace.activeScreen.name : "",
        outputs: workspace.screens.map(screen => screen.name),
        windows: workspace.stackingOrder.filter(shown).map(describe)
    }));
}

function watch(window) {
    for (const change of [window.captionChanged, window.desktopsChanged, window.fullScreenChanged, window.minimizedChanged, window.outputChanged])
        if (change)
            change.connect(tell);
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(window => {
    watch(window);
    tell();
});
workspace.windowRemoved.connect(tell);
workspace.windowActivated.connect(tell);
workspace.currentDesktopChanged.connect(tell);
workspace.desktopsChanged.connect(tell);
workspace.screensChanged.connect(tell);
if (workspace.activeScreenChanged)
    workspace.activeScreenChanged.connect(tell);

function find(id) {
    return workspace.windowList().find(window => window.internalId.toString() === id);
}

// What the shell asks for, one line at a time: "desktop 3", "focus <id>", "close <id>",
// "state", or "" when the bridge had nothing to say for a while
function obey(line) {
    const [what, value] = [line.split(" ")[0], line.split(" ").slice(1).join(" ")];
    if (what === "desktop") {
        const desktop = workspace.desktops[Number(value) - 1];
        if (desktop)
            workspace.currentDesktop = desktop;
    } else if (what === "focus") {
        const window = find(value);
        if (window) {
            if (!window.onAllDesktops && window.desktops.length && !window.desktops.includes(workspace.currentDesktop))
                workspace.currentDesktop = window.desktops[0];
            window.minimized = false;
            workspace.activeWindow = window;
        }
    } else if (what === "close") {
        const window = find(value) || workspace.activeWindow;
        if (window)
            window.closeWindow();
    } else if (what === "state") {
        tell();
    }
}

// The waiting call: answered with a command, or empty after a while, and asked again. If the
// bridge has gone (the shell stopped), it stops asking until the bridge loads it again.
function listen() {
    callDBus(BUS, PATH, BUS, "Next", reply => {
        if (typeof reply !== "string")
            return;
        for (const line of reply.split("\n"))
            if (line)
                obey(line);
        listen();
    });
}

// Shortcuts, as KWin's own: they show in System Settings under KWin, where they can be changed
const shortcuts = [
    ["Launcher", "Meta+Space", "launcher toggle"],
    ["Logbook", "Meta+A", "panels left"],
    ["Control centre", "Meta+N", "panels right"],
    ["Clipboard history", "Meta+V", "clipboard toggle"],
    ["Capture", "Meta+Shift+S", "capture toggle"],
    ["Settings", "Meta+I", "settings toggle"],
    ["Wallpaper", "Meta+Ctrl+T", "skies open"],
    ["Session menu", "Meta+Escape", "session toggle"],
    ["Every shortcut", "Meta+/", "cheatsheet toggle"]
];
for (const [title, keys, ipc] of shortcuts)
    registerShortcut(`ETEA: ${title}`, `ETEA: ${title}`, keys, () => call("Shortcut", ipc));

listen();
tell();
