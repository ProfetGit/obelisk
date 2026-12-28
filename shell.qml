//@ pragma UseQApplication
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=6000
//@ pragma Env QT_QPA_PLATFORMTHEME=kde
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.bar
import qs.popouts
import qs.dock
import qs.launcher
import qs.notifs
import qs.osd
import qs.power
import qs.wallpaper
import qs.clipboard
import qs.settings
import qs.session

ShellRoot {
    // Keeps ~/.config/obelisk/lock-state.qml (lock screen wallpaper + accent) current.
    readonly property bool lockStateOn: LockState.text.length > 0
    // Keeps KDE/GTK/terminal colours in step with the accent.
    readonly property bool appColoursOn: AppColours.on

    Variants {
        model: Quickshell.screens
        Wallpaper {}
    }

    Variants {
        model: Quickshell.screens
        Bar {}
    }

    Variants {
        model: Quickshell.screens
        Dock {}
    }

    Variants {
        model: Quickshell.screens
        PopoutHost {}
    }

    Variants {
        model: Quickshell.screens
        Launcher {}
    }

    Variants {
        model: Quickshell.screens
        NotificationPopups {}
    }

    Variants {
        model: Quickshell.screens
        Osd {}
    }

    Variants {
        model: Quickshell.screens
        PowerMenu {}
    }

    Variants {
        model: Quickshell.screens
        WallpaperPicker {}
    }

    Variants {
        model: Quickshell.screens
        ClipboardPanel {}
    }

    Variants {
        model: Quickshell.screens
        SettingsWindow {}
    }

    Variants {
        model: Quickshell.screens
        AiPanel {}
    }

    Variants {
        model: Quickshell.screens
        AiReserve {}
    }

    Variants {
        model: Quickshell.screens
        ModelWindow {}
    }

    Variants {
        model: Quickshell.screens
        SessionOverlay {}
    }

    Variants {
        model: Quickshell.screens
        WelcomeOverlay {}
    }

    Connections {
        target: Hub
        function onCommand(name, arg) {
            console.log("hub:", name, arg);
            if (name === "toggle") { if (arg === "ai") Ai.toggle(); else Ui.toggle(arg); }
            else if (name === "ai") { if (arg === "screen") Ai.askScreen(); else Ai.askSelection(); }
            else if (name === "dock") Ui.dockActivate(Number(arg));
            else if (name === "badge") Badges.update(arg);
            else if (name === "volume") Audio.key(arg);
            else if (name === "media") Media.key(arg);
            else if (name === "clipboard") Ui.clipboardAt(arg);
            else if (name === "dialog") Session.dialogFrom(Number(arg));
        }
    }

    Connections {
        target: GameMode
        function onSleepingChanged() { console.log("gamemode sleeping:", GameMode.sleeping); }
    }

    IpcHandler {
        target: "shell"
        function ping(): string { return "pong " + Tasks.windows.count + " windows, active=" + Tasks.activeAppId + " sleeping=" + GameMode.sleeping; }
        function toggle(name: string): void { Ui.toggle(name); }
        function favjson(): string { return JSON.stringify(Config.settings.favourites); }
        function audio(): string {
            const f = n => `${n.id}:${n.name}|${n.description}|sink=${n.isSink}|stream=${n.isStream}|vol=${n.audio?.volume}`;
            return "default=" + Audio.label(Audio.sink) + " vol=" + Audio.volume.toFixed(2) + " mic=" + Audio.label(Audio.source) + "\nSINKS " + Audio.sinks.map(f).join("\n") + "\nSOURCES " + Audio.sources.map(f).join("\n") + "\nSTREAMS " + Audio.streams.map(n => Audio.streamLabel(n) + " " + f(n)).join("\n");
        }
        function results(): string { return JSON.stringify(Search.results.slice(0, 3).map(r => ({ k: r.kind, n: r.name, i: r.icon }))); }
        function search(text: string): void { Ui.launcherQuery = text; Ui.show("launcher"); }
        function open(): string { return Ui.open; }
        function gamemode(mode: string): string {
            GameMode.force = mode === "on" || mode === "off" ? mode : "";
            return "sleeping=" + GameMode.sleeping + " detected=" + GameMode.detected + " force=" + GameMode.force;
        }
        function stats(): string { return `cpu ${Stats.cpu.toFixed(0)}% ${Stats.cpuTemp.toFixed(0)}C gpu ${Stats.gpu}% ${Stats.gpuTemp}C ram ${Stats.ramUsedGb.toFixed(1)}/${Stats.ramTotalGb.toFixed(0)}G`; }
        function media(): string { return `${Media.present} ${Media.playing} ${Media.title} | ${Media.artist} | ${Media.position.toFixed(0)}/${Media.length.toFixed(0)} | ${Media.art.slice(0, 60)}`; }
    }
}
