function send(name) {
    callDBus("org.obelisk.Shell", "/org/obelisk/Shell", "org.obelisk.Shell", "Toggle", name);
}

registerShortcut("Obelisk: Launcher", "Obelisk: Open launcher", "Meta+S", function () { send("launcher"); });
registerShortcut("Obelisk: Control center", "Obelisk: Open control center", "Meta+A", function () { send("control"); });
// Clipboard opens at the mouse pointer, like Win+V.
registerShortcut("Obelisk: Clipboard", "Obelisk: Clipboard history", "Meta+V", function () {
    var p = workspace.cursorPos;
    callDBus("org.obelisk.Shell", "/org/obelisk/Shell", "org.obelisk.Shell", "Command", "clipboard", p.x + "," + p.y);
});
registerShortcut("Obelisk: Power menu", "Obelisk: Power menu", "Meta+Esc", function () { send("power"); });
registerShortcut("Obelisk: Wallpaper", "Obelisk: Wallpaper picker", "Meta+Shift+W", function () { send("wallpaper"); });
registerShortcut("Obelisk: Assistant", "Obelisk: AI assistant", "Meta+Z", function () { send("ai"); });
registerShortcut("Obelisk: Ask about screen", "Obelisk: Ask AI about part of the screen", "Meta+Shift+Z", function () {
    callDBus("org.obelisk.Shell", "/org/obelisk/Shell", "org.obelisk.Shell", "Command", "ai", "screen");
});
registerShortcut("Obelisk: Ask about text", "Obelisk: Ask AI about highlighted text", "Meta+X", function () {
    callDBus("org.obelisk.Shell", "/org/obelisk/Shell", "org.obelisk.Shell", "Command", "ai", "text");
});
registerShortcut("Obelisk: Settings", "Obelisk: Settings", "Meta+,", function () { send("settings"); });

function dock(n) {
    return function () {
        callDBus("org.obelisk.Shell", "/org/obelisk/Shell", "org.obelisk.Shell", "Command", "dock", String(n));
    };
}
for (var n = 1; n <= 9; n++)
    registerShortcut("Obelisk: Dock " + n, "Obelisk: Open dock app " + n, "", dock(n));

function volume(what) {
    return function () {
        callDBus("org.obelisk.Shell", "/org/obelisk/Shell", "org.obelisk.Shell", "Command", "volume", what);
    };
}
var volumeKeys = [
    ["Volume up", "up"], ["Volume down", "down"], ["Volume up a little", "up-small"],
    ["Volume down a little", "down-small"], ["Mute", "mute"], ["Microphone mute", "mic-mute"],
    ["Microphone volume up", "mic-up"], ["Microphone volume down", "mic-down"]
];
for (var k = 0; k < volumeKeys.length; k++)
    registerShortcut("Obelisk: " + volumeKeys[k][0], "Obelisk: " + volumeKeys[k][0], "", volume(volumeKeys[k][1]));

function media(what) {
    return function () {
        callDBus("org.obelisk.Shell", "/org/obelisk/Shell", "org.obelisk.Shell", "Command", "media", what);
    };
}
var mediaKeys = [["Play or pause", "toggle"], ["Next track", "next"], ["Previous track", "previous"], ["Stop", "stop"], ["Pause", "pause"]];
for (var m = 0; m < mediaKeys.length; m++)
    registerShortcut("Obelisk: " + mediaKeys[m][0], "Obelisk: " + mediaKeys[m][0], "", media(mediaKeys[m][1]));

// Tell the shell when an app opens a question box ("Save changes?") on top of its
// window, so the shut-down screen can say which app is waiting for you. Such
// dialogs are hidden from the task list, so the shell can't see them itself.
function reportDialog(w) {
    if (!w || !w.transient || !w.modal || !w.pid) return;
    callDBus("org.obelisk.Shell", "/org/obelisk/Shell", "org.obelisk.Shell", "Command", "dialog", String(w.pid));
}
workspace.windowAdded.connect(reportDialog);
