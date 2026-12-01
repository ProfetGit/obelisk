pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Receives shortcut/DBus commands from tools/obelisk-hub (one line per command).
Singleton {
    id: root

    signal command(string name, string arg)

    Process {
        id: proc
        command: ["python3", "-I", Quickshell.shellDir + "/tools/obelisk-hub"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const sp = line.indexOf(" ");
                const name = sp < 0 ? line : line.slice(0, sp);
                const arg = sp < 0 ? "" : line.slice(sp + 1);
                root.command(name, arg);
            }
        }
        onExited: (code, status) => restart.start()
    }

    Timer {
        id: restart
        interval: 1000
        onTriggered: proc.running = true
    }
}
