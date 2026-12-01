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
    property bool activeFullscreen: false
    // Last focused window; our own popouts take focus, so window actions use this.
    property var lastActive: null
    property bool lastMaximized: false
    property bool lastKeepAbove: false

    function refreshActive() {
        const idx = windowsModel.activeTask;
        if (!idx || !idx.valid) {
            // Our own popouts take focus but aren't windows: keep showing the app underneath.
            if (Ui.open !== "") return;
            activeAppId = ""; activeAppName = ""; activeTitle = ""; activeFullscreen = false;
            return;
        }
        activeAppId = windowsModel.data(idx, TM.AbstractTasksModel.AppId) || "";
        lastActive = idx;
        lastMaximized = !!windowsModel.data(idx, TM.AbstractTasksModel.IsMaximized);
        lastKeepAbove = !!windowsModel.data(idx, TM.AbstractTasksModel.IsKeepAbove);
        activeAppName = windowsModel.data(idx, TM.AbstractTasksModel.AppName) || "";
        activeTitle = windowsModel.data(idx, Qt.DisplayRole) || "";
        activeFullscreen = !!windowsModel.data(idx, TM.AbstractTasksModel.IsFullScreen);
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
        function onOpenChanged() { if (Ui.open === "") root.refreshActive(); }
    }

    Component.onCompleted: refreshActive()
}
