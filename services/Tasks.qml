pragma Singleton
import QtQuick
import Quickshell
import org.kde.taskmanager as TM

Singleton {
    id: root

    readonly property alias windows: windowsModel
    readonly property alias desktops: desktopInfo

    property string activeAppId: ""
    property string activeAppName: ""
    property string activeTitle: ""
    property var activeIcon: null
    property bool activeFullscreen: false
    // Last focused window; our own popouts take focus, so window actions use this.
    property var lastActive: null
    property bool lastMaximized: false
    property bool lastKeepAbove: false

    // A card had the keyboard and a window has it now: you clicked a window on another
    // screen, where the card can't see the click. Close it, as a click beside it does.
    property bool cardHasKeyboard: false
    Timer {
        id: leftCard
        interval: 120
        onTriggered: if (root.cardHasKeyboard && windowsModel.activeTask.valid && Ui.popoutOpen) Ui.close()
    }

    function refreshActive() {
        const idx = windowsModel.activeTask;
        if (!idx || !idx.valid) {
            // Our own popouts take focus but aren't windows: keep showing the app underneath.
            if (Ui.open !== "") { cardHasKeyboard = Ui.popoutOpen; return; }
            activeAppId = ""; activeAppName = ""; activeTitle = ""; activeIcon = null; activeFullscreen = false;
            return;
        }
        if (cardHasKeyboard) leftCard.restart();
        activeAppId = windowsModel.data(idx, TM.AbstractTasksModel.AppId) || "";
        lastActive = windowsModel.makePersistentModelIndex(idx.row);   // still the same window when others open or close
        lastMaximized = !!windowsModel.data(idx, TM.AbstractTasksModel.IsMaximized);
        lastKeepAbove = !!windowsModel.data(idx, TM.AbstractTasksModel.IsKeepAbove);
        activeAppName = windowsModel.data(idx, TM.AbstractTasksModel.AppName) || "";
        activeTitle = windowsModel.data(idx, Qt.DisplayRole) || "";
        activeIcon = windowsModel.data(idx, Qt.DecorationRole) ?? null;
        // Borderless "windowed full screen" games cover their screen exactly without the
        // full-screen flag. Maximized windows never count: once the bar hides they grow to
        // the full screen too, and would keep it hidden.
        const g = windowsModel.data(idx, TM.AbstractTasksModel.Geometry);
        const sg = windowsModel.data(idx, TM.AbstractTasksModel.ScreenGeometry);
        const covers = !lastMaximized && !!g && !!sg && g.width > 0
            && g.x === sg.x && g.y === sg.y && g.width === sg.width && g.height === sg.height;
        activeFullscreen = !!windowsModel.data(idx, TM.AbstractTasksModel.IsFullScreen) || covers;
    }

    TM.TasksModel {
        id: windowsModel
        groupMode: TM.TasksModel.GroupDisabled
        filterByScreen: false
        filterByVirtualDesktop: false
        filterByActivity: false
        onActiveTaskChanged: root.refreshActive()
        onDataChanged: root.refreshActive()
        onCountChanged: root.refreshActive()
    }

    // When a panel lets go of the keyboard, KWin only looks for the next window on the same
    // screen, and does nothing while the panel stays on screen. So hand it back ourselves.
    Timer { id: giveBack; interval: 40; onTriggered: { root.giveBackKeyboard(); settled.restart(); } }
    Timer { id: settled; interval: 300; onTriggered: root.refreshActive() }
    function giveBackKeyboard() {
        if (windowsModel.activeTask.valid || !lastActive?.valid) return;
        if (!windowsModel.data(lastActive, TM.AbstractTasksModel.IsMinimized)) windowsModel.requestActivate(lastActive);
    }

    function windowAction(what) {
        const idx = lastActive;
        if (!idx || !idx.valid) return;
        if (what === "minimize") windowsModel.requestToggleMinimized(idx);
        else if (what === "maximize") windowsModel.requestToggleMaximized(idx);
        else if (what === "above") windowsModel.requestToggleKeepAbove(idx);
        else if (what === "fullscreen") windowsModel.requestToggleFullScreen(idx);
        else if (what === "close") windowsModel.requestClose(idx);
        else if (what === "kill") {
            const pid = windowsModel.data(idx, TM.AbstractTasksModel.AppPid);
            if (pid > 0) Quickshell.execDetached(["kill", "-KILL", String(pid)]);
        }
    }

    TM.VirtualDesktopInfo { id: desktopInfo }

    Connections {
        target: Ui
        function onOpenChanged() {
            root.cardHasKeyboard = false;
            if (Ui.open !== "") giveBack.stop();
            else if (root.activeAppId && !windowsModel.activeTask.valid) giveBack.restart();
            else root.refreshActive();
        }
    }

    Component.onCompleted: refreshActive()
}
