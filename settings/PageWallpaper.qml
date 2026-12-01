import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

ColumnLayout {
    spacing: 22
    readonly property string src: Wallpaper.sourceFor(Wallpaper.primary)
    readonly property bool generated: src.startsWith("flow:")

    readonly property var preset: Wallpaper.preset(src)
    readonly property string thumb: generated ? "" : (Wallpaper.items.find(i => i.path === src)?.thumb
        ?? (Config.settings.wallpaperRecent || []).find(r => r.path === src)?.thumb ?? "")

    // Big preview of what's on the main screen now; click it to change.
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(width * 9 / 32)
        radius: Theme.radius.lg
        color: preset ? preset.base : Theme.color.surface2
        clip: true
        border.width: 1
        border.color: Theme.color.border
        ShaderEffect {
            visible: generated
            anchors.fill: parent
            property real time: 120
            property real mode: preset?.mode ?? 0
            property real seed: 3.7
            property size res: Qt.size(width, height)
            property color colA: preset?.a ?? "#7d8494"
            property color colB: preset?.b ?? "#2a2d36"
            property color base: preset?.base ?? "#0b0b0e"
            fragmentShader: generated ? Qt.resolvedUrl("../wallpaper/shaders/flow.frag.qsb") : ""
        }
        Image {
            visible: !generated
            anchors.fill: parent
            source: !generated ? "file://" + (thumb || src) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 1024
        }
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 64
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.6) }
            }
        }
        StyledText {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 16
            text: Wallpaper.nameOf(src) + "  ·  " + (generated ? "Generated scene" : (Wallpaper.folderOf(src) || "Picture"))
            font.weight: Font.Medium
        }
        Chip {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 12
            label: "Change wallpaper…"
            icon: "image"
            onClicked: Ui.show("wallpaper")
        }
        MouseArea {
            anchors.fill: parent
            z: -1
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.show("wallpaper")
        }
    }

    Group {
        title: "Wallpaper"
        SettingRow {
            title: "How it fills the screen"
            sub: ({ fill: "Fill — covers the screen, edges may be cut", fit: "Fit — whole picture, soft blurred sides",
                    stretch: "Stretch — squeezed to the screen", center: "Center — actual size", tile: "Tile — repeated" })[Config.settings.wallpaperFit] ?? ""
            below: true
            Row {
                spacing: 6
                Repeater {
                    model: [["fill", "Fill"], ["fit", "Fit"], ["stretch", "Stretch"], ["center", "Center"], ["tile", "Tile"]]
                    delegate: Chip {
                        required property var modelData
                        label: modelData[1]
                        on: Config.settings.wallpaperFit === modelData[0]
                        onClicked: SettingsUi.set("wallpaperFit", modelData[0])
                    }
                }
            }
        }
    }

    Group {
        title: "Moving wallpapers"
        note: "Applies to generated scenes, GIFs and videos. They pause by themselves while windows cover the desktop or a game is full screen."
        SettingRow {
            title: "Let wallpapers move"
            sub: "Off keeps a still frame (saves a little power)"
            Switch {
                checked: Config.settings.wallpaperMotion
                onToggled: c => SettingsUi.set("wallpaperMotion", c)
            }
        }
        SettingRow {
            title: "Smoothness"
            sub: "Higher looks smoother and uses more of the graphics card"
            enabled: Config.settings.wallpaperMotion
            opacity: enabled ? 1 : 0.45
            Row {
                spacing: 6
                Repeater {
                    model: [[30, "30"], [60, "60"], [120, "120"], [0, "Max"]]
                    delegate: Chip {
                        required property var modelData
                        label: modelData[1]
                        on: Config.settings.wallpaperFps === modelData[0]
                        onClicked: SettingsUi.set("wallpaperFps", modelData[0])
                    }
                }
            }
        }
    }

    Group {
        title: "Slideshow"
        SettingRow {
            title: "Change the wallpaper by itself"
            sub: Config.settings.wallpaperSlideshow > 0
                ? "From “" + (Config.settings.wallpaperSlideshowFolder || "your wallpaper folder") + "”. Pick the folder in the wallpaper picker."
                : "Off"
            below: true
            Row {
                spacing: 6
                Repeater {
                    model: [[0, "Off"], [5, "5 min"], [15, "15 min"], [30, "30 min"], [60, "Hourly"], [1440, "Daily"]]
                    delegate: Chip {
                        required property var modelData
                        label: modelData[1]
                        on: Config.settings.wallpaperSlideshow === modelData[0]
                        onClicked: {
                            if (modelData[0] === 0) Config.settings.wallpaperSlideshow = 0;
                            else Wallpaper.startSlideshow(modelData[0], Config.settings.wallpaperSlideshowFolder || Wallpaper.folderOf(src));
                            SettingsUi.saved();
                        }
                    }
                }
            }
        }
    }

    ResetRow { pageKey: "wallpaper" }
}
