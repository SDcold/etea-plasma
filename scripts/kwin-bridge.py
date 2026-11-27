#!/usr/bin/env python3
# The link between ETEA and KWin on Plasma, where the shell can't ask the compositor
# anything directly: no event socket like Hyprland's or niri's.
#
# It takes the name org.etea.Plasma on the session bus, loads scripts/kwin/etea.js into
# KWin, and from then on:
#   - prints what the script reports, one JSON object per line on stdout:
#       {"state": {desktops, current, output, outputs, windows}}
#       {"layouts": {"codes": [...], "names": [...], "current_idx": n}}
#   - runs ETEA's IPC when one of its KWin shortcuts is pressed,
#   - reads commands on stdin and hands them to the script ("desktop 3", "focus <id>",
#     "close <id>", "state"), or does them itself ("layout next", "layout 2", "layouts us,fr").
# When stdin closes (the shell stopped), it takes the script back out of KWin and leaves.
#   kwin-bridge.py <shell path>

import json
import os
import subprocess
import sys

from gi.repository import Gio, GLib

SHELL = sys.argv[1].rstrip("/")
SCRIPT = os.path.join(SHELL, "scripts", "kwin", "etea.js")
PLUGIN = "etea-plasma"
NAME = "org.etea.Plasma"
PATH = "/org/etea/Plasma"
WAIT = 20  # seconds a Next() call is held before it's answered empty and asked again

INTERFACE = Gio.DBusNodeInfo.new_for_xml(f"""
<node>
  <interface name="{NAME}">
    <method name="State"><arg type="s" direction="in"/></method>
    <method name="Shortcut"><arg type="s" direction="in"/></method>
    <method name="Next"><arg type="s" direction="out"/></method>
  </interface>
</node>""").interfaces[0]

bus = Gio.bus_get_sync(Gio.BusType.SESSION)
loop = GLib.MainLoop()
commands = []
waiting = None  # the script's Next() call, held until there's something to say
held = 0


def say(kind, value):
    sys.stdout.write(json.dumps({kind: value}) + "\n")
    sys.stdout.flush()


def warn(*words):
    print("kwin-bridge:", *words, file=sys.stderr, flush=True)


def call(service, path, interface, method, args=None, reply=None):
    return bus.call_sync(service, path, interface, method, args, GLib.VariantType(reply) if reply else None,
                         Gio.DBusCallFlags.NONE, 5000, None)


# --- The script inside KWin ---

def scripting(method, args=None, reply=None):
    return call("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting", method, args, reply)


def load():
    try:
        scripting("unloadScript", GLib.Variant("(s)", (PLUGIN,)), "(b)")
        scripting("loadScript", GLib.Variant("(ss)", (SCRIPT, PLUGIN)), "(i)")
        scripting("start")
    except GLib.Error as error:
        warn("can't load the KWin script,", error.message)
        sys.exit(1)


def unload():
    try:
        scripting("unloadScript", GLib.Variant("(s)", (PLUGIN,)), "(b)")
    except GLib.Error:
        pass


def answer():
    global waiting, held
    if waiting is None:
        return
    lines = "\n".join(commands)
    commands.clear()
    waiting.return_value(GLib.Variant("(s)", (lines,)))
    waiting = None
    if held:
        GLib.source_remove(held)
        held = 0


def give_up():
    global held
    held = 0
    answer()
    return False


def on_call(connection, sender, path, interface, method, params, invocation):
    global waiting, held
    if method == "State":
        try:
            say("state", json.loads(params.unpack()[0]))
        except ValueError as error:
            warn("unreadable state,", error)
        invocation.return_value(None)
    elif method == "Shortcut":
        invocation.return_value(None)
        subprocess.Popen(["qs", "-p", SHELL, "ipc", "call", *params.unpack()[0].split()],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif method == "Next":
        answer()  # a second listener replaces the first (the script was loaded again)
        waiting = invocation
        if commands:
            answer()
        else:
            held = GLib.timeout_add_seconds(WAIT, give_up)


# --- Keyboard layouts, which KWin keeps on its own D-Bus object ---

def keyboard(method, args=None, reply=None):
    return call("org.kde.keyboard", "/Layouts", "org.kde.KeyboardLayouts", method, args, reply)


def read_layouts(*_):
    try:
        layouts = keyboard("getLayoutsList", None, "(a(sss))").unpack()[0]
        current = keyboard("getLayout", None, "(u)").unpack()[0]
    except GLib.Error as error:
        warn("can't read the keyboard layouts,", error.message)
        return
    say("layouts", {"codes": [short for short, _, _ in layouts],
                    "names": [long or short for short, _, long in layouts],
                    "current_idx": current})


def switch_layout(value):
    try:
        if value == "next":
            keyboard("switchToNextLayout")
        else:
            keyboard("setLayout", GLib.Variant("(u)", (int(value),)), "(b)")
    except (GLib.Error, ValueError) as error:
        warn("can't switch the layout,", error)


def set_layouts(codes):
    """Plasma's keyboard layouts, as Settings › Language picks them: written where System
    Settings keeps them (kxkbrc), each keeping the variant it had, then KWin is told."""
    def read(key):
        result = subprocess.run(["kreadconfig6", "--file", "kxkbrc", "--group", "Layout", "--key", key],
                                capture_output=True, text=True)
        return result.stdout.strip().split(",") if result.stdout.strip() else []

    layouts, variants = read("LayoutList"), read("VariantList")
    kept = {layout: (variants[i] if i < len(variants) else "") for i, layout in enumerate(layouts)}
    codes = [code for code in codes.split(",") if code]
    if not codes:
        return
    for key, value in (("Use", "true"), ("LayoutList", ",".join(codes)),
                       ("VariantList", ",".join(kept.get(code, "") for code in codes))):
        subprocess.run(["kwriteconfig6", "--file", "kxkbrc", "--group", "Layout", "--key", key, value])
    bus.emit_signal(None, "/Layouts", "org.kde.keyboard", "reloadConfig", None)


# --- What the shell asks for ---

def on_input(channel, condition):
    if condition & (GLib.IO_HUP | GLib.IO_ERR):
        loop.quit()
        return False
    line = sys.stdin.readline()
    if not line:
        loop.quit()
        return False
    line = line.strip()
    if line.startswith("layout "):
        switch_layout(line.split(" ", 1)[1])
    elif line.startswith("layouts "):
        set_layouts(line.split(" ", 1)[1])
    elif line:
        commands.append(line)
        answer()
    return True


def on_name(connection, name):
    load()
    read_layouts()


def on_lost(connection, name):
    warn("another bridge holds", NAME)
    loop.quit()


bus.register_object(PATH, INTERFACE, on_call, None, None)
for signal in ("layoutChanged", "layoutListChanged"):
    bus.signal_subscribe("org.kde.keyboard", "org.kde.KeyboardLayouts", signal, "/Layouts", None,
                         Gio.DBusSignalFlags.NONE, read_layouts)
Gio.bus_own_name_on_connection(bus, NAME, Gio.BusNameOwnerFlags.REPLACE | Gio.BusNameOwnerFlags.ALLOW_REPLACEMENT,
                               on_name, on_lost)
GLib.io_add_watch(GLib.IOChannel.unix_new(sys.stdin.fileno()), GLib.PRIORITY_DEFAULT,
                  GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, on_input)
try:
    from gi.repository import GLibUnix
    on_signal = GLibUnix.signal_add
except ImportError:
    on_signal = GLib.unix_signal_add
for number in (2, 15):
    on_signal(GLib.PRIORITY_DEFAULT, number, lambda: loop.quit() or False)

try:
    loop.run()
finally:
    unload()
