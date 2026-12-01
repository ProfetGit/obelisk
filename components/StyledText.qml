import QtQuick
import qs.theme

Text {
    color: Theme.color.text
    font.family: Theme.font.family
    font.pixelSize: Theme.font.md
    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    Behavior on color { CAnim {} }
}
