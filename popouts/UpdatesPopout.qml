import QtQuick
import qs.services
import qs.updater

// System updates card (content in updater/).
Popout {
    name: "updates"
    cardWidth: 440
    UpdatesView { shown: Ui.open === "updates" }
}
