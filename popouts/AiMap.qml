import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// An interactive map: drag to move, scroll or double-click to zoom, click a pin or
// a place name. Tiles come straight from the map servers; the daemon only looks up
// where the named places are.
ClippingRectangle {
    id: root
    property var payload: ({})
    readonly property var spec: Array.isArray(payload) ? { places: payload } : (payload ?? {})
    readonly property var wanted: (spec.places ?? []).filter(p => p && typeof p === "object")
    readonly property string rkey: "map:" + wanted.map(p => String(p.name || p.query || "")).join("|")
    readonly property var found: Ai.rich[rkey] ?? null
    readonly property var places: {
        const l = found ? found.places : wanted.map(p => ({ name: String(p.name || p.query || ""), lat: typeof p.lat === "number" ? p.lat : null, lon: typeof p.lon === "number" ? p.lon : null, ok: typeof p.lat === "number" && typeof p.lon === "number" }));
        return l.filter(p => p.ok);
    }
    readonly property bool unresolved: found !== null && places.length === 0

    // ---- view: centre as 0..1 of the whole world, zoom as a real number ----
    property real cx: 0.5
    property real cy: 0.4
    property real zoom: 2
    property real zoomTarget: 2
    readonly property real world: 256 * Math.pow(2, zoom)
    property int selected: -1
    property int styleIndex: 0
    readonly property string esri: "https://server.arcgisonline.com/ArcGIS/rest/services/"
    readonly property var styles: [
        { name: "Dark", max: 16, url: (z, x, y) => root.esri + "Canvas/World_Dark_Gray_Base/MapServer/tile/" + z + "/" + y + "/" + x, overlay: (z, x, y) => root.esri + "Canvas/World_Dark_Gray_Reference/MapServer/tile/" + z + "/" + y + "/" + x, credit: "Esri, HERE, Garmin, © OpenStreetMap contributors" },
        { name: "Streets", max: 19, url: (z, x, y) => root.esri + "World_Street_Map/MapServer/tile/" + z + "/" + y + "/" + x, credit: "Esri, HERE, Garmin, © OpenStreetMap contributors" },
        { name: "Satellite", max: 19, url: (z, x, y) => root.esri + "World_Imagery/MapServer/tile/" + z + "/" + y + "/" + x, overlay: (z, x, y) => root.esri + "Reference/World_Boundaries_and_Places/MapServer/tile/" + z + "/" + y + "/" + x, credit: "Imagery © Esri, Maxar, Earthstar Geographics" }
    ]
    readonly property var style: styles[styleIndex]

    function lonX(lon) { return (lon + 180) / 360; }
    function latY(lat) { const r = lat * Math.PI / 180; return (1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2; }
    function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }

    property bool anchored: false
    property real anchorPx: 0
    property real anchorPy: 0
    property real anchorX: 0
    property real anchorY: 0
    onZoomChanged: {
        if (!anchored) return;
        cx = anchorX - (anchorPx - map.width / 2) / world;
        cy = clamp(anchorY - (anchorPy - map.height / 2) / world, 0.02, 0.98);
    }
    function zoomAt(mx, my, dz) {
        flyAnim.stop();
        const nz = clamp(zoomTarget + dz, 2, 18);
        if (nz === zoomTarget) return;
        zoomTarget = nz;
        anchorPx = mx; anchorPy = my;
        anchorX = cx + (mx - map.width / 2) / world;
        anchorY = cy + (my - map.height / 2) / world;
        anchored = true;
        zoomAnim.stop();
        zoomAnim.from = zoom;
        zoomAnim.to = nz;
        zoomAnim.start();
    }
    NumberAnimation { id: zoomAnim; target: root; property: "zoom"; duration: 260; easing.type: Easing.OutCubic; onStopped: root.anchored = false }

    function fly(lat, lon, z) {
        zoomAnim.stop(); anchored = false;
        flyAnim.stop();
        fx.to = lonX(lon); fy.to = latY(lat); fz.to = z;
        zoomTarget = z;
        flyAnim.start();
    }
    ParallelAnimation {
        id: flyAnim
        NumberAnimation { id: fx; target: root; property: "cx"; duration: 650; easing.type: Easing.InOutCubic }
        NumberAnimation { id: fy; target: root; property: "cy"; duration: 650; easing.type: Easing.InOutCubic }
        NumberAnimation { id: fz; target: root; property: "zoom"; duration: 650; easing.type: Easing.InOutCubic }
    }

    property string fittedFor: ""
    function fit() {
        if (map.width <= 0 || places.length === 0) return;
        zoomAnim.stop(); flyAnim.stop(); anchored = false;
        let x0 = 2, x1 = -1, y0 = 2, y1 = -1;
        for (const p of places) { const x = lonX(p.lon), y = latY(p.lat); x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
        let z = 14;
        const dx = x1 - x0, dy = y1 - y0;
        if (dx > 1e-6 || dy > 1e-6) z = Math.min(dx > 1e-6 ? Math.log2(map.width * 0.62 / (256 * dx)) : 18, dy > 1e-6 ? Math.log2(map.height * 0.55 / (256 * dy)) : 18);
        z = clamp(z, 2.5, 15);
        cx = (x0 + x1) / 2; cy = (y0 + y1) / 2; zoom = z; zoomTarget = z;
        fittedFor = JSON.stringify(places.map(p => [p.lat, p.lon]));
    }
    onPlacesChanged: { if (JSON.stringify(places.map(p => [p.lat, p.lon])) !== fittedFor) { selected = -1; fit(); } }

    function gmaps(lat, lon) { return "https://www.google.com/maps/search/?api=1&query=" + lat + "," + lon; }
    function route() {
        const pt = p => p.lat + "," + p.lon;
        let u = "https://www.google.com/maps/dir/?api=1&travelmode=driving&destination=" + pt(places[places.length - 1]);
        if (places.length > 1) u += "&origin=" + pt(places[0]);
        if (places.length > 2) u += "&waypoints=" + places.slice(1, -1).map(pt).join("%7C");
        return u;
    }
    function open(url) { Ui.close(); Qt.openUrlExternally(url); }

    width: 400
    height: map.height + bar.height
    radius: Theme.radius.lg
    color: Theme.color.surface2
    border.width: 1
    border.color: Theme.color.border

    // ---- the map ----
    Item {
        id: map
        width: root.width
        height: 300
        clip: true

        Rectangle { anchors.fill: parent; color: "#1b1b1f" }

        Item {
            id: tiles
            anchors.fill: parent
            readonly property int tz: Math.max(0, Math.min(root.style.max, Math.ceil(root.zoom - 0.25)))
            readonly property real ts: 256 * Math.pow(2, root.zoom - tz)
            readonly property real ox: root.cx * root.world - width / 2
            readonly property real oy: root.cy * root.world - height / 2
            readonly property int i0: Math.floor(ox / ts)
            readonly property int j0: Math.floor(oy / ts)
            readonly property int nx: Math.ceil(width / ts) + 2
            readonly property int ny: Math.ceil(height / ts) + 2
            readonly property int count: Math.pow(2, tz)
            Repeater {
                model: tiles.nx * tiles.ny
                Image {
                    id: tile
                    required property int index
                    readonly property int ti: tiles.i0 + (index % tiles.nx)
                    readonly property int tj: tiles.j0 + Math.floor(index / tiles.nx)
                    readonly property bool inside: tj >= 0 && tj < tiles.count
                    x: ti * tiles.ts - tiles.ox
                    y: tj * tiles.ts - tiles.oy
                    width: tiles.ts + 0.75
                    height: tiles.ts + 0.75
                    visible: inside && status === Image.Ready
                    asynchronous: true
                    cache: true
                    smooth: true
                    mipmap: true
                    source: inside ? root.style.url(tiles.tz, ((ti % tiles.count) + tiles.count) % tiles.count, tj) : ""
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Image {
                        anchors.fill: parent
                        visible: status === Image.Ready
                        asynchronous: true
                        cache: true
                        smooth: true
                        mipmap: true
                        source: tile.inside && root.style.overlay ? root.style.overlay(tiles.tz, ((tile.ti % tiles.count) + tiles.count) % tiles.count, tile.tj) : ""
                    }
                }
            }
        }

        // pins
        Repeater {
            model: root.places
            Item {
                id: pin
                required property var modelData
                required property int index
                readonly property bool on: root.selected === index
                x: (root.lonX(modelData.lon) - root.cx) * root.world + map.width / 2
                y: (root.latY(modelData.lat) - root.cy) * root.world + map.height / 2
                visible: x > -60 && x < map.width + 60 && y > -60 && y < map.height + 60
                z: on ? 10 : 1
                property real drop: 0
                Component.onCompleted: dropIn.start()
                SequentialAnimation {
                    id: dropIn
                    PauseAnimation { duration: 80 + pin.index * 70 }
                    NumberAnimation { target: pin; property: "drop"; from: 0; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
                }
                // label
                Rectangle {
                    visible: pin.on || pinMouse.containsMouse
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.top
                    anchors.bottomMargin: 38
                    width: Math.min(220, lab.implicitWidth + 22)
                    height: 28
                    radius: 14
                    color: Qt.rgba(0.08, 0.08, 0.1, 0.94)
                    border.width: 1
                    border.color: Theme.color.islandEdgeLit
                    StyledText { id: lab; anchors.centerIn: parent; width: Math.min(implicitWidth, 198); elide: Text.ElideRight; text: pin.modelData.name; textFormat: Text.PlainText; font.pixelSize: Theme.font.sm }
                }
                // stem + head
                Rectangle { x: -1; y: -14 * pin.drop; width: 2; height: 14 * pin.drop; color: Theme.color.accent; opacity: 0.9 }
                Rectangle {
                    id: head
                    width: pin.on ? 32 : 26
                    height: width
                    radius: width / 2
                    x: -width / 2
                    y: -14 * pin.drop - width * 1.0 - (1 - pin.drop) * 40
                    opacity: pin.drop
                    color: Theme.color.accent
                    border.width: 2.5
                    border.color: "white"
                    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    StyledText { anchors.centerIn: parent; text: root.places.length > 1 ? String(pin.index + 1) : ""; color: Theme.color.accentText; font.weight: Font.Bold; font.pixelSize: Theme.font.sm }
                    Icon { visible: root.places.length === 1; anchors.centerIn: parent; name: "mapPin"; size: 14; color: Theme.color.accentText }
                }
                MouseArea {
                    id: pinMouse
                    x: -18; y: -58; width: 36; height: 64
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected = pin.on ? -1 : pin.index
                }
            }
        }

        // loading / not found
        Rectangle {
            visible: root.places.length === 0
            anchors.centerIn: parent
            width: msg.implicitWidth + 28
            height: 32
            radius: 16
            color: Qt.rgba(0, 0, 0, 0.6)
            StyledText { id: msg; anchors.centerIn: parent; text: root.unresolved ? "Couldn't find that place on the map" : "Finding the place…"; font.pixelSize: Theme.font.sm }
        }

        // drag, wheel, double-click
        MouseArea {
            id: pan
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            z: -1
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real sx; property real sy; property real scx; property real scy
            onPressed: m => { sx = m.x; sy = m.y; scx = root.cx; scy = root.cy; flyAnim.stop(); root.anchored = false; }
            onPositionChanged: m => { if (!pressed) return; root.cx = scx - (m.x - sx) / root.world; root.cy = root.clamp(scy - (m.y - sy) / root.world, 0.02, 0.98); }
            onDoubleClicked: m => root.zoomAt(m.x, m.y, 1)
            onClicked: root.selected = -1
            onContainsMouseChanged: Ai.mapHover = containsMouse
            onExited: Ai.mapHover = false
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => root.zoomAt(e.x, e.y, (e.angleDelta.y || e.pixelDelta.y * 3) / 120 * 0.8)
        }

        // controls
        Column {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 6
            Repeater {
                model: [
                    { icon: "plus", tip: "Zoom in", act: () => root.zoomAt(map.width / 2, map.height / 2, 1) },
                    { icon: "minus", tip: "Zoom out", act: () => root.zoomAt(map.width / 2, map.height / 2, -1) },
                    { icon: "layers", tip: "Map style", act: () => { root.styleIndex = (root.styleIndex + 1) % root.styles.length; styleNote.restart(); } },
                    { icon: "expand", tip: "Show all places", act: () => { root.selected = -1; root.fit(); } }
                ]
                Rectangle {
                    required property var modelData
                    visible: modelData.icon !== "expand" || root.places.length > 1
                    width: 30; height: 30; radius: 15
                    color: bm.containsMouse ? Qt.rgba(0.2, 0.2, 0.24, 0.96) : Qt.rgba(0.08, 0.08, 0.1, 0.88)
                    border.width: 1
                    border.color: Theme.color.islandEdgeLit
                    Behavior on color { HoverColor { entering: bm.containsMouse } }
                    Icon { anchors.centerIn: parent; name: modelData.icon; size: 15; color: Theme.color.text }
                    MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modelData.act() }
                }
            }
        }
        Rectangle {
            id: styleToast
            anchors.right: parent.right
            anchors.rightMargin: 50
            anchors.top: parent.top
            anchors.topMargin: 56
            width: st.implicitWidth + 20; height: 26; radius: 13
            color: Qt.rgba(0.08, 0.08, 0.1, 0.9)
            opacity: 0
            StyledText { id: st; anchors.centerIn: parent; text: root.style.name; font.pixelSize: Theme.font.sm }
            SequentialAnimation { id: styleNote; NumberAnimation { target: styleToast; property: "opacity"; to: 1; duration: 120 } PauseAnimation { duration: 900 } NumberAnimation { target: styleToast; property: "opacity"; to: 0; duration: 300 } }
        }
        Rectangle {
            anchors.left: parent.left; anchors.bottom: parent.bottom
            width: cr.implicitWidth + 12; height: 17
            color: Qt.rgba(0, 0, 0, 0.5)
            topRightRadius: 6
            StyledText { id: cr; anchors.centerIn: parent; text: root.style.credit; font.pixelSize: 10; color: "#b8b8c0" }
        }
    }

    // ---- places and buttons ----
    Item {
        id: bar
        y: map.height
        width: root.width
        height: flow.height + 20
        Rectangle { width: root.width; height: 1; color: Theme.color.border }
        Flow {
            id: flow
            x: 10; y: 10
            width: root.width - 20
            spacing: 6
            Repeater {
                model: root.places.length > 1 ? root.places : []
                Chip {
                    required property var modelData
                    required property int index
                    label: (index + 1) + "  " + modelData.name
                    on: root.selected === index
                    onClicked: { root.selected = index; root.fly(modelData.lat, modelData.lon, 14); }
                }
            }
            Chip {
                visible: root.places.length > 0
                label: "Google Maps"
                icon: "open"
                onClicked: { const p = root.places[Math.max(0, root.selected)]; root.open(root.gmaps(p.lat, p.lon)); }
            }
            Chip { visible: root.places.length > 0; label: root.places.length > 1 ? "Route" : "Directions"; icon: "route"; onClicked: root.open(root.route()) }
            Chip {
                visible: root.places.length === 1
                label: "Zoom to it"
                onClicked: root.fly(root.places[0].lat, root.places[0].lon, 16)
            }
        }
    }
}
