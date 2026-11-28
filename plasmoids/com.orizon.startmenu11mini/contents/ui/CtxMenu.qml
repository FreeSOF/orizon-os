import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.plasmoid 2.0

// The ORIZON context menu of the start menus (right click). It is a Qt Quick Controls 2 Menu (the control the start
// menus always used, so clicking, hovering, submenus, closing on a click elsewhere and with Escape are Qt's own),
// but it looks like ORIZON's menus: rounded, translucent, dark or light by the Plasma theme, ORIZON's glyphs, a pill under
// the chosen row. It also closes when the start menu closes.
//   menu.show(function () { return [ { text, glyph, run: function () {...}, enabled, checked, danger, sub: [...] },
//                                    { sep: true }, { title: "Section" } ] })     at the mouse (hint)
//   menu.showBelow(builder, item)                                                 under an item
Item {
    id: cm
    width: 0                                            // no size of its own: it never covers anything
    height: 0

    property point hint: Qt.point(0, 0)                 // where the last right click was (scene coordinates, core.noteMouse)
    property var builder: null
    property var items: []
    property var topObjs: []                            // the row objects of the open menu, to refresh them in place
    property bool showGlyphs: true                      // the ORIZON glyphs in front of the rows (false: text only)
    property int forceDark: -1                          // -1 follows the Plasma theme (tests: 0 light, 1 dark)
    readonly property bool opened: root.item ? root.item.visible : false
    readonly property color bgc: PlasmaCore.Theme.backgroundColor
    readonly property bool dark: forceDark >= 0 ? forceDark === 1 : (0.299 * bgc.r + 0.587 * bgc.g + 0.114 * bgc.b) < 0.5
    readonly property color fg: dark ? "#e6edf3" : "#1f2328"
    readonly property color accent: PlasmaCore.Theme.highlightColor
    readonly property color danger: dark ? "#ff7b72" : "#cf222e"

    function show(fn) {
        try {
            var p = cm.parent.mapFromItem(null, hint.x, hint.y)
            showAt(fn, p.x, p.y)
        } catch (e) { console.warn("ORIZON CtxMenu.show failed: " + e) }
    }
    function showBelow(fn, item) {
        var p = item.mapToItem(cm.parent, 0, item.height + 4)
        showAt(fn, p.x, p.y)
    }
    function showAt(fn, x, y) {
        try {
            builder = fn
            items = fn()
            root.active = false                          // a fresh menu every time
            root.active = true
            fill(root.item, items, true)
            root.item.modal = true
            root.item.popup(cm.parent, x, y)
            console.log("ORIZON CtxMenu: opened at " + Math.round(x) + "," + Math.round(y) + " with " + items.length + " items")
        } catch (e) { console.warn("ORIZON CtxMenu.showAt failed: " + e) }
    }
    function close() { if (root.item) root.item.close() }

    // something the rows show changed while the menu is open (a taskbar pin was found): the rows are refreshed in place
    function rebuild() {
        if (!opened || !builder) return
        var fresh = builder()
        if (fresh.length !== topObjs.length) return
        items = fresh
        for (var i = 0; i < fresh.length; i++) if (topObjs[i] && topObjs[i].hasOwnProperty("entry")) topObjs[i].entry = fresh[i]
    }

    function fill(m, entries, top) {
        var objs = [], w = 0, extra = 0
        for (var k = 0; k < entries.length; k++) {
            var q = entries[k]
            if (q.sep) continue
            w = Math.max(w, fm.advanceWidth(q.title || q.text || "") + (showGlyphs && q.glyph ? 26 : 0))
            if (q.checked === true || q.sub) extra = 22
        }
        m.wantW = w + extra + 20 + 12 + 6        // the text, the mark, the padding of a row (12 + 12), of the menu (6 + 6) and a reserve
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i], o
            if (e.sep) { o = sepComp.createObject(m); m.addItem(o) }
            else if (e.sub) {
                var sm = menuComp.createObject(m, { "entry": e })
                fill(sm, e.sub, false)
                m.addMenu(sm)
                o = null
            } else { o = itemComp.createObject(m, { "entry": e }); m.addItem(o) }
            objs.push(o)
        }
        if (top) topObjs = objs
    }

    Connections {
        target: plasmoid
        function onExpandedChanged() { if (!plasmoid.expanded) cm.close() }
    }

    FontMetrics { id: fm; font.pixelSize: 13 }
    Loader { id: root; active: false; sourceComponent: menuComp }

    // ── the look ──
    Component {
        id: menuComp
        QQC2.Menu {
            id: m
            property var entry: ({})                    // for a submenu: the row that opens it
            padding: 6
            margins: 6
            property real wantW: 150
            width: Math.max(150, wantW, implicitWidth)
            delegate: itemComp
            closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
            // A press on something that takes mouse events (a tile, a button) never reaches the window's overlay, so a plain
            // popup stayed open when one clicked next to it. The top menu is modal: a click anywhere else closes it (and
            // does nothing else, like in Windows). The dim layer is invisible.
            QQC2.Overlay.modal: Rectangle { color: "transparent" }
            background: Item {
                Repeater {                              // a soft shadow
                    model: 3
                    Rectangle {
                        x: -(index + 1) * 2; y: -(index + 1) * 2 + 3
                        width: parent.width + (index + 1) * 4; height: parent.height + (index + 1) * 4
                        radius: 8 + (index + 1) * 2
                        color: "#000000"
                        opacity: cm.dark ? 0.16 - index * 0.04 : 0.09 - index * 0.025
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: cm.dark ? "#F7161B22" : "#F7FFFFFF"
                    border.width: 1
                    border.color: cm.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.12)
                    antialiasing: true
                }
            }
        }
    }

    Component {
        id: itemComp
        QQC2.MenuItem {
            id: mi
            // the row's data: set by us, or (for a submenu row that Qt makes itself) taken from the submenu
            property var entry: (mi.subMenu && mi.subMenu.entry) ? mi.subMenu.entry : ({})
            readonly property bool isTitle: !!entry.title
            text: entry.title ? entry.title : (entry.text || "")
            enabled: !isTitle && entry.enabled !== false
            implicitHeight: isTitle ? 26 : 32
            hoverEnabled: true
            leftPadding: 10
            rightPadding: 10
            topPadding: 0
            bottomPadding: 0
            onTriggered: { var r = entry.run; if (r) r() }
            background: Rectangle {
                radius: 6
                color: mi.highlighted && mi.enabled && !mi.isTitle
                       ? Qt.rgba(cm.accent.r, cm.accent.g, cm.accent.b, cm.dark ? 0.22 : 0.16) : "transparent"
            }
            contentItem: Item {
                implicitWidth: lab.implicitWidth + (cm.showGlyphs && mi.entry.glyph ? 26 : 0) + ((mi.entry.checked === true || !!mi.subMenu) ? 22 : 0)
                implicitHeight: mi.implicitHeight
                opacity: mi.enabled || mi.isTitle ? 1.0 : 0.4
                GIcon {
                    visible: cm.showGlyphs && !!mi.entry.glyph
                    x: 0; anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16
                    glyph: mi.entry.glyph ? mi.entry.glyph : ""
                    tint: mi.entry.danger ? cm.danger : cm.fg
                }
                Text {
                    id: lab
                    x: (cm.showGlyphs && mi.entry.glyph) ? 26 : (mi.isTitle ? 2 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    text: mi.text
                    font.pixelSize: mi.isTitle ? 11 : 13
                    font.bold: mi.isTitle
                    color: mi.entry.danger ? cm.danger : cm.fg
                    opacity: mi.isTitle ? 0.55 : 1.0
                }
                GIcon {                                 // the check mark of a chosen option / the arrow of a submenu
                    visible: mi.entry.checked === true || !!mi.subMenu
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16
                    glyph: mi.subMenu ? "ctx-chevron-right" : "ctx-check"
                    tint: cm.fg
                    opacity: 0.8
                }
            }
        }
    }

    Component {
        id: sepComp
        QQC2.MenuSeparator {
            topPadding: 4
            bottomPadding: 4
            contentItem: Rectangle {
                implicitHeight: 1
                color: cm.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
            }
        }
    }
}
