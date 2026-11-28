import QtQuick 2.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore

// The brains of every ORIZON Start widget: the application list, pinned tiles (with folders),
// recent applications and files, folders of the left column / bottom bar, power actions, launching.
Item {
    id: core

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0
    readonly property var cfg: plasmoid.configuration
    function t(rus, eng) { return ru ? rus : eng }
    function sh(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    PlasmaCore.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        property var callbacks: ({})
        onNewData: {
            var cb = callbacks[sourceName]
            delete callbacks[sourceName]
            disconnectSource(sourceName)
            if (cb) cb(data["stdout"] || "", data["stderr"] || "", data["exit code"])
        }
        function run(cmd, cb) { if (cb) callbacks[cmd] = cb; connectSource(cmd) }
    }
    function run(cmd, cb) { exec.run(cmd, cb) }

    // ── applications ───────────────────────────────────────
    readonly property string helperPath: decodeURIComponent(Qt.resolvedUrl("../code/apps.py").toString().replace(/^file:\/\//, ""))
    property var allApps: []
    property var byId: ({})
    property var folderDefs: []
    property var recentFiles: []
    property string userName: ""
    property bool loaded: false
    property string query: ""
    ListModel { id: listModel }
    readonly property alias model: listModel
    property var letterFirst: ({})                  // group title -> index of its first row (the letter grid jumps there)
    property var groupTitles: []

    signal reloaded()

    function load() {
        exec.run("python3 " + sh(helperPath), function(out) {
            try {
                var d = JSON.parse(out), map = {}
                for (var i = 0; i < d.apps.length; i++) map[d.apps[i].id] = d.apps[i]
                allApps = d.apps
                byId = map
                folderDefs = d.folders
                userName = d.user || ""
                recentFiles = d.recentFiles || []
                if (!cfg.tilesSeeded) {              // the first start: a few common applications as tiles
                    cfg.tiles = JSON.stringify(d.defaults)
                    cfg.tilesSeeded = true
                }
                loaded = true
                rebuild()
                reloaded()
            } catch (e) {
                console.warn("ORIZON Start: could not read the application list", e)
            }
        })
    }

    // apps that match the typed words
    function matching(q) {
        q = q.trim().toLowerCase()
        var out = []
        for (var i = 0; i < allApps.length; i++) {
            var a = allApps[i]
            if (q.length === 0 || (a.name + " " + a.generic + " " + a.comment + " " + a.keywords.join(" ")).toLowerCase().indexOf(q) >= 0) out.push(a)
        }
        if (q.length > 0) out.sort(function(x, y) {
            var xs = x.name.toLowerCase().indexOf(q) === 0 ? 0 : 1, ys = y.name.toLowerCase().indexOf(q) === 0 ? 0 : 1
            return xs !== ys ? xs - ys : (x.name.toLowerCase() < y.name.toLowerCase() ? -1 : 1)
        })
        return out
    }
    // [{title, apps}] — by letter (A-Z) or by category, as chosen
    function grouped(mode) {
        var list = allApps.slice(), groups = [], idx = {}
        if (mode === 1) list.sort(function(x, y) { return x.catOrder !== y.catOrder ? x.catOrder - y.catOrder : (x.name.toLowerCase() < y.name.toLowerCase() ? -1 : 1) })
        for (var i = 0; i < list.length; i++) {
            var title = mode === 1 ? list[i].catName : list[i].letter
            if (idx[title] === undefined) { idx[title] = groups.length; groups.push({ title: title, apps: [] }) }
            groups[idx[title]].apps.push(list[i])
        }
        return groups
    }
    // the flat model with section titles (Windows 10 list, the compact Windows 11 list)
    function rebuild() {
        listModel.clear()
        var first = {}, titles = []
        if (query.trim().length > 0) {
            var m = matching(query)
            for (var i = 0; i < m.length; i++)
                listModel.append({ id: m[i].id, name: m[i].name, icon: m[i].icon, group: t("Результаты", "Results") })
        } else {
            var g = grouped(cfg.viewMode)
            for (var gi = 0; gi < g.length; gi++) {
                first[g[gi].title] = listModel.count
                titles.push(g[gi].title)
                for (var k = 0; k < g[gi].apps.length; k++)
                    listModel.append({ id: g[gi].apps[k].id, name: g[gi].apps[k].name, icon: g[gi].apps[k].icon, group: g[gi].title })
            }
        }
        letterFirst = first
        groupTitles = titles
    }
    onQueryChanged: rebuild()
    Connections { target: core.cfg; function onViewModeChanged() { core.rebuild() } }

    // ── launching ──────────────────────────────────────────
    function recentRaw() {
        var l = []
        try { l = JSON.parse(cfg.recentApps) } catch (e) { l = [] }
        return Object.prototype.toString.call(l) === "[object Array]" ? l : []
    }
    // the newest launched applications: [{app, time}]
    readonly property var recentApps: {
        var raw = recentRaw(), out = []
        for (var i = 0; i < raw.length; i++) {
            var id = typeof raw[i] === "string" ? raw[i] : raw[i].id
            if (byId[id]) out.push({ app: byId[id], time: typeof raw[i] === "string" ? 0 : raw[i].t })
        }
        return out
    }
    function launchApp(id) {
        var a = byId[id]
        if (!a) return
        var r = recentRaw().filter(function(x) { return (typeof x === "string" ? x : x.id) !== id })
        r.unshift({ id: id, t: Math.floor(Date.now() / 1000) })
        cfg.recentApps = JSON.stringify(r.slice(0, 10))
        // launch.py reads the .desktop file and starts the program itself (and tries the other launchers when it fails):
        // "kioclient5 exec" alone returned without starting many applications
        exec.run("python3 " + sh(launchHelperPath) + " " + sh(a.path) + " " + sh(a.id))
        plasmoid.expanded = false
    }
    // orizon-open asks KDE for the default application (kioclient5), then tries the other ways one by one
    function openCmd(target) {
        var p = sh(target)
        return "if command -v orizon-open >/dev/null 2>&1; then orizon-open " + p + "; else xdg-open " + p + "; fi"
    }
    function openFolder(path) { exec.run(openCmd(path)); plasmoid.expanded = false }
    function openFile(path) { exec.run(openCmd(path)); plasmoid.expanded = false }
    function openSettings() { exec.run("systemsettings5 || systemsettings"); plasmoid.expanded = false }
    function ago(ts) {
        if (!ts) return ""
        var d = Math.floor(Date.now() / 1000) - ts
        if (d < 90) return t("только что", "just now")
        if (d < 3600) return Math.round(d / 60) + t(" мин назад", " min ago")
        if (d < 86400) return Math.round(d / 3600) + t(" ч назад", " h ago")
        if (d < 172800) return t("вчера", "yesterday")
        return Math.round(d / 86400) + t(" дн назад", " days ago")
    }

    // ── pinned tiles: groups, each with tiles placed on a grid (apps and folders of apps) ──
    // stored as JSON: [{"name": "Group", "items": [{"id": "a.desktop", "col": 0, "row": 0},
    //                                              {"folder": "Name", "ids": ["a.desktop", "b.desktop"], "col": 1, "row": 0},
    //                                              {"id": "c.desktop", "col": 2, "row": 0, "size": "wide", "image": "/path/photo.jpg"}]}]
    // size: tiny (a quarter of a tile, 0.5x0.5; places are multiples of 0.5) | (small = the usual tile) | wide 2x1 | large 2x2;  image: a picture instead of the icon
    // (the older flat list in `tiles` is turned into one group the first time)
    // Windows 10 menu: the number of tile columns grows with the width of the menu (the menu binds this); the other menus keep 4
    property int tileCols: 4
    function parseList(text) {
        var l = []
        try { l = JSON.parse(text) } catch (e) { l = [] }
        return Object.prototype.toString.call(l) === "[object Array]" ? l : []
    }
    function groupsRaw() {
        var g = parseList(cfg.tileGroups)
        if (g.length > 0) return g
        var legacy = parseList(cfg.tiles), items = []
        for (var i = 0; i < legacy.length; i++) {
            var pos = { col: i % tileCols, row: Math.floor(i / tileCols) }
            if (typeof legacy[i] === "string") items.push({ id: legacy[i], col: pos.col, row: pos.row })
            else if (legacy[i] && legacy[i].ids) items.push({ folder: legacy[i].folder, ids: legacy[i].ids, col: pos.col, row: pos.row })
        }
        return items.length > 0 ? [{ name: t("Закреплённые", "Pinned"), items: items }] : []
    }
    function saveGroups(g) { cfg.tileGroups = JSON.stringify(g) }
    // the menu got narrower: tiles that no longer fit in the columns move to the next free cells (reading order)
    function reflowGroups() {
        var gs = groupsRaw(), changed = false
        if (gs.length === 0) return
        for (var g = 0; g < gs.length; g++) {
            var items = gs[g].items.slice().sort(function(a, b) { return a.row !== b.row ? a.row - b.row : a.col - b.col })
            var placed = [], over = []
            for (var i = 0; i < items.length; i++) {
                if (items[i].col + sizeOf(items[i]).w > tileCols) over.push(items[i]); else placed.push(items[i])
            }
            if (over.length === 0) continue
            for (var k = 0; k < over.length; k++) {
                var d = sizeOf(over[k])
                var c = freeCell(placed, 0, over[k].row, -1, d.w, d.h)
                over[k].col = c.col
                over[k].row = c.row
                placed.push(over[k])
            }
            gs[g].items = placed
            changed = true
        }
        if (changed) saveGroups(gs)
    }
    // what the menu draws: [{index, name, items: [{g, i, type: "app"|"folder", id, app, name, apps, col, row, size, cw, ch}]}]
    readonly property var tileGroups: {
        var raw = groupsRaw(), out = []
        for (var g = 0; g < raw.length; g++) {
            var items = []
            for (var i = 0; i < raw[g].items.length; i++) {
                var it = raw[g].items[i]
                if (it.ids) {
                    var apps = []
                    for (var j = 0; j < it.ids.length; j++) if (byId[it.ids[j]]) apps.push(byId[it.ids[j]])
                    if (apps.length > 0) items.push({ g: g, i: i, type: "folder", name: it.folder || t("Папка", "Folder"), apps: apps, col: it.col, row: it.row, size: "small", cw: 1, ch: 1, image: "" })
                } else if (byId[it.id]) {
                    var d = sizeOf(it)
                    items.push({ g: g, i: i, type: "app", id: it.id, app: byId[it.id], col: it.col, row: it.row, size: it.size || "small", cw: d.w, ch: d.h, image: it.image || "" })
                }
            }
            out.push({ index: g, name: raw[g].name || t("Группа", "Group"), items: items })
        }
        return out
    }
    // the plain list of pinned apps (folders opened up) — the Windows 11 widgets show no groups
    readonly property var tileList: {
        var out = []
        for (var g = 0; g < tileGroups.length; g++) {
            var items = tileGroups[g].items.slice().sort(function(a, b) { return a.row !== b.row ? a.row - b.row : a.col - b.col })
            for (var i = 0; i < items.length; i++) {
                if (items[i].type === "app") out.push(items[i].app)
                else for (var j = 0; j < items[i].apps.length; j++) out.push(items[i].apps[j])
            }
        }
        return out
    }
    // the size of a tile in cells: tiny 0.5x0.5 (a quarter), small 1x1 (the usual one, default), wide 2x1, large 2x2; a folder is always small
    function sizeOf(it) {
        if (!it || it.ids) return { w: 1, h: 1 }
        if (it.size === "tiny") return { w: 0.5, h: 0.5 }
        return it.size === "wide" ? { w: 2, h: 1 } : (it.size === "large" ? { w: 2, h: 2 } : { w: 1, h: 1 })
    }
    // which tile covers the cell (col, row)? (-1 = none)
    function occupied(items, col, row, skip) {
        for (var i = 0; i < items.length; i++) {
            if (i === skip) continue
            var d = sizeOf(items[i])
            if (col >= items[i].col && col < items[i].col + d.w && row >= items[i].row && row < items[i].row + d.h) return i
        }
        return -1
    }
    // does a tile of w x h cells fit at (col, row)? (every half cell is looked at: a tiny tile is half a cell)
    function fits(items, col, row, w, h, skip) {
        if (col < 0 || row < 0 || col + w > tileCols) return false
        for (var y = 0; y < h; y += 0.5) for (var x = 0; x < w; x += 0.5) if (occupied(items, col + x, row + y, skip) >= 0) return false
        return true
    }
    // the first place for a tile of w x h cells at or after (col, row), reading left to right, top to bottom
    function freeCell(items, col, row, skip, w, h) {
        w = w || 1
        h = h || 1
        var st = (w < 1 || h < 1) ? 0.5 : 1                          // tiny tiles sit on a half-cell grid
        var c = Math.floor(Math.max(0, Math.min(tileCols - w, col)) / st) * st
        var r = Math.floor(Math.max(0, row) / st) * st
        for (var k = 0; k < 4000; k++) {
            if (fits(items, c, r, w, h, skip)) return { col: c, row: r }
            c += st
            if (c + w > tileCols) { c = 0; r += st }
        }
        return { col: 0, row: 0 }
    }
    // an empty group goes away (the last one stays, so that the old flat list does not come back)
    function cleanGroups(gs) {
        for (var k = gs.length - 1; k >= 0 && gs.length > 1; k--) if (gs[k].items.length === 0) gs.splice(k, 1)
    }
    // ── the taskbar: pin / unpin an application there (helper: ../code/taskpin.py talks to the running Plasma) ──
    readonly property string launchHelperPath: helperPath.replace(/apps\.py$/, "launch.py")
    readonly property string taskHelperPath: helperPath.replace(/apps\.py$/, "taskpin.py")
    property var taskPins: []                          // desktop files that are on the taskbar now
    function fileOf(app) { return app && app.path ? app.path.split("/").pop() : "" }
    function refreshTaskPins() {
        exec.run("python3 " + sh(taskHelperPath) + " list", function(out) {
            try { taskPins = JSON.parse(out) } catch (e) {}
        })
    }
    function isTaskPinned(app) { return taskPins.indexOf(fileOf(app)) >= 0 }
    function toggleTaskPin(app) {
        var f = fileOf(app), add = taskPins.indexOf(f) < 0
        taskPins = add ? taskPins.concat([f]) : taskPins.filter(function(x) { return x !== f })
        exec.run("python3 " + sh(taskHelperPath) + (add ? " add " : " remove ") + sh(f))
    }
    function addToDesktop(app) {
        if (!app || !app.path) return
        exec.run("D=\"$(xdg-user-dir DESKTOP 2>/dev/null || echo \"$HOME/Desktop\")\"; mkdir -p \"$D\"; cp " + sh(app.path) +
                 " \"$D/\" && chmod +x \"$D/$(basename " + sh(app.path) + ")\"")
    }

    // where the last right click was (scene coordinates): the context menu opens there
    property point mouseHint: Qt.point(0, 0)
    function noteMouse(p) { mouseHint = p }

    // the items of the context menu of an application (the start menus show them with CtxMenu)
    function appMenuItems(app) {
        if (!app) return []
        var pinned = isPinned(app.id), onBar = isTaskPinned(app)
        return [
            { text: t("Открыть", "Open"), glyph: "ctx-play", run: function () { launchApp(app.id) } },
            { sep: true },
            { text: pinned ? t("Открепить от начального экрана", "Unpin from Start") : t("Закрепить на начальном экране", "Pin to Start"),
              glyph: pinned ? "ctx-unpin" : "ctx-pin",
              run: function () { if (pinned) unpin(app.id); else pin(app.id) } },
            { text: onBar ? t("Открепить от панели задач", "Unpin from taskbar") : t("Закрепить на панели задач", "Pin to taskbar"),
              glyph: onBar ? "ctx-taskbar-unpin" : "ctx-taskbar-pin",
              run: function () { toggleTaskPin(app) } },
            { sep: true },
            { text: t("Добавить на рабочий стол", "Add to desktop"), glyph: "ctx-desktop-add", run: function () { addToDesktop(app) } }
        ]
    }

    function isPinned(id) {
        var g = groupsRaw()
        for (var a = 0; a < g.length; a++) for (var b = 0; b < g[a].items.length; b++) {
            var it = g[a].items[b]
            if (it.id === id || (it.ids && it.ids.indexOf(id) >= 0)) return true
        }
        return false
    }
    function pin(id) {
        if (isPinned(id)) return
        var g = groupsRaw()
        if (g.length === 0) g.push({ name: t("Закреплённые", "Pinned"), items: [] })
        var c = freeCell(g[0].items, 0, 0, -1)
        g[0].items.push({ id: id, col: c.col, row: c.row })
        saveGroups(g)
    }
    function unpin(id) {
        var g = groupsRaw()
        for (var a = 0; a < g.length; a++) {
            var out = []
            for (var b = 0; b < g[a].items.length; b++) {
                var it = g[a].items[b]
                if (it.id === id) { forgetImageFile(it.image); continue }
                if (it.ids) {
                    var ids = it.ids.filter(function(x) { return x !== id })
                    if (ids.length === 0) continue
                    out.push(ids.length === 1 ? { id: ids[0], col: it.col, row: it.row } : { folder: it.folder, ids: ids, col: it.col, row: it.row })
                } else out.push(it)
            }
            g[a].items = out
        }
        cleanGroups(g)
        saveGroups(g)
    }
    // a tile was dropped on the cell (col, row) of group `toG`; a taken cell moves the tile to the next free place
    function moveTile(g, i, toG, col, row) {
        var gs = groupsRaw()
        if (!gs[g] || !gs[toG] || !gs[g].items[i]) return
        var item = gs[g].items[i], d = sizeOf(item)
        gs[g].items.splice(i, 1)
        var c = freeCell(gs[toG].items, col, Math.max(0, row), -1, d.w, d.h)
        item.col = c.col
        item.row = c.row
        gs[toG].items.push(item)
        cleanGroups(gs)
        saveGroups(gs)
    }
    // a tile was dragged far below the last group: it starts a new group; returns the index of the new group
    function moveToNewGroup(g, i) {
        var gs = groupsRaw()
        if (!gs[g] || !gs[g].items[i]) return -1
        var item = gs[g].items[i]
        gs[g].items.splice(i, 1)
        item.col = 0
        item.row = 0
        var ng = { name: t("Новая группа", "New group"), items: [item] }
        gs.push(ng)
        cleanGroups(gs)
        saveGroups(gs)
        return gs.indexOf(ng)
    }
    // the size of a tile: "small" | "wide" | "large"; it moves to the next place where it fits
    function resizeTile(g, i, size) {
        var gs = groupsRaw()
        var item = gs[g] && gs[g].items[i]
        if (!item || item.ids) return
        if (size !== "wide" && size !== "large" && size !== "tiny") size = "small"
        var d = sizeOf({ size: size })
        var others = gs[g].items.filter(function(x) { return x !== item })
        var c = freeCell(others, item.col, item.row, -1, d.w, d.h)
        item.col = c.col
        item.row = c.row
        if (size === "small") delete item.size
        else item.size = size
        saveGroups(gs)
    }
    // drop a tile onto another: both go into one folder (Windows 10)
    function mergeTiles(g, i, toG, j) {
        var gs = groupsRaw()
        if (!gs[g] || !gs[toG]) return
        var src = gs[g].items[i], dst = gs[toG].items[j]
        if (!src || !dst || src === dst || src.ids) return          // folders are not nested
        if (src.size || src.image || (dst.size && !dst.ids) || (dst.image && !dst.ids)) return   // only usual tiles without a picture go into a folder
        if (dst.ids) dst.ids.push(src.id)
        else gs[toG].items[j] = { folder: t("Папка", "Folder"), ids: [dst.id, src.id], col: dst.col, row: dst.row }
        gs[g].items = gs[g].items.filter(function(x) { return x !== src })
        cleanGroups(gs)
        saveGroups(gs)
    }
    // ── a picture instead of the icon and the background of a tile ──
    function fileUrl(p) { return "file://" + String(p).split("/").map(encodeURIComponent).join("/") }
    function forgetImageFile(path) {                  // only the copies made here are deleted
        if (path && String(path).indexOf("/orizon/tile-images/") >= 0) run("rm -f -- " + sh(path))
    }
    function setTileImage(id, path) {
        var gs = groupsRaw()
        for (var a = 0; a < gs.length; a++) for (var b = 0; b < gs[a].items.length; b++) {
            var it = gs[a].items[b]
            if (it.id !== id) continue
            if (it.image && it.image !== path) forgetImageFile(it.image)
            if (path) it.image = path
            else delete it.image
            saveGroups(gs)
            return
        }
    }
    // ask for a picture, keep a copy of it (so the tile still has it if the original goes away), put it on the tile
    function pickTileImage(id) {
        var title = t("Выберите фото для плитки", "Choose a picture for the tile")
        var pick = 'if command -v kdialog >/dev/null 2>&1; then kdialog --getopenfilename "$HOME" "*.png *.jpg *.jpeg *.webp *.bmp *.gif *.svg|' + t("Изображения", "Images") + '" --title ' + sh(title)
                 + '; else zenity --file-selection --title ' + sh(title) + '; fi 2>/dev/null'
        run(pick, function(out) {
            var src = out.split("\n")[0].trim()
            if (src.length === 0) return
            var cp = 'd="$HOME/.local/share/orizon/tile-images"; mkdir -p "$d" && n=$(basename ' + sh(src) + ') && f="$d/$(date +%s%N)-$(printf %s "$n" | tr -c "A-Za-z0-9._-" _)" && cp -- ' + sh(src) + ' "$f" && printf %s "$f"'
            run(cp, function(path) { if (path.length > 0) setTileImage(id, path.trim()) })
        })
    }
    function takeOutOfFolder(g, i, id) {
        var gs = groupsRaw()
        var f = gs[g] && gs[g].items[i]
        if (!f || !f.ids) return
        var ids = f.ids.filter(function(x) { return x !== id })
        var items = gs[g].items
        if (ids.length <= 1) items.splice(i, 1, ids.length === 1 ? { id: ids[0], col: f.col, row: f.row } : undefined)
        else f.ids = ids
        items = items.filter(function(x) { return x !== undefined })
        var c = freeCell(items, f.col, f.row, -1)
        items.push({ id: id, col: c.col, row: c.row })
        gs[g].items = items
        saveGroups(gs)
    }
    function renameFolder(g, i, name) {
        var gs = groupsRaw()
        if (!gs[g] || !gs[g].items[i] || !gs[g].items[i].ids) return
        gs[g].items[i].folder = name.length > 0 ? name : t("Папка", "Folder")
        saveGroups(gs)
    }
    function removeFolder(g, i) {                    // the apps come out as separate tiles
        var gs = groupsRaw()
        var f = gs[g] && gs[g].items[i]
        if (!f || !f.ids) return
        var items = gs[g].items.filter(function(x) { return x !== f })
        for (var k = 0; k < f.ids.length; k++) {
            var c = freeCell(items, f.col, f.row, -1)
            items.push({ id: f.ids[k], col: c.col, row: c.row })
        }
        gs[g].items = items
        saveGroups(gs)
    }
    // ── Windows 11: the pinned apps are ONE list, row by row; they can be moved and dropped on each other ──
    function rowFirst(a, b) { return a.row !== b.row ? a.row - b.row : a.col - b.col }
    function visibleItem(x) {
        if (x.ids) { for (var k = 0; k < x.ids.length; k++) if (byId[x.ids[k]]) return true; return false }
        return !!byId[x.id]
    }
    readonly property var tileEntries: tileGroups.length > 0 ? tileGroups[0].items.slice().sort(rowFirst) : []
    // put the tile (raw index i of group g) at the position `toVisible` of the list and renumber the cells in a row
    function reorderLinear(g, i, toVisible) {
        var gs = groupsRaw()
        if (!gs[g] || !gs[g].items[i]) return
        var items = gs[g].items.slice().sort(rowFirst), item = gs[g].items[i]
        var rest = items.filter(function(x) { return x !== item && visibleItem(x) })
        var at = Math.max(0, Math.min(rest.length, toVisible))
        var before = at < rest.length ? rest[at] : null
        items.splice(items.indexOf(item), 1)
        items.splice(before ? items.indexOf(before) : items.length, 0, item)
        for (var k = 0; k < items.length; k++) { items[k].col = k % tileCols; items[k].row = Math.floor(k / tileCols) }
        gs[g].items = items
        saveGroups(gs)
    }
    // the same, after a folder was made or opened up: keep the list in a row
    function packLinear(g) {
        var gs = groupsRaw()
        if (!gs[g]) return
        var items = gs[g].items.slice().sort(rowFirst)
        for (var k = 0; k < items.length; k++) { items[k].col = k % tileCols; items[k].row = Math.floor(k / tileCols) }
        gs[g].items = items
        saveGroups(gs)
    }

    function addGroup(name) {
        var gs = groupsRaw()
        gs.push({ name: name || t("Новая группа", "New group"), items: [] })
        saveGroups(gs)
    }
    function renameGroup(g, name) {
        var gs = groupsRaw()
        if (!gs[g]) return
        gs[g].name = name.length > 0 ? name : t("Группа", "Group")
        saveGroups(gs)
    }
    function removeGroup(g) {                        // its tiles move to the first free cells of the previous group
        var gs = groupsRaw()
        if (!gs[g]) return
        var gone = gs.splice(g, 1)[0]
        if (gs.length > 0) {
            var to = gs[Math.max(0, g - 1)]
            for (var k = 0; k < gone.items.length; k++) {
                var dz = sizeOf(gone.items[k])
                var c = freeCell(to.items, 0, 0, -1, dz.w, dz.h)
                gone.items[k].col = c.col
                gone.items[k].row = c.row
                to.items.push(gone.items[k])
            }
        }
        saveGroups(gs)
    }

    // ── folders of the left column / bottom bar ────────────
    readonly property var railItems: {
        var out = [], ids = cfg.folders.length > 0 ? cfg.folders.split(",") : []
        var glyphs = { home: "home", documents: "doc", downloads: "download", music: "music", pictures: "image", videos: "video", desktop: "desktop" }
        for (var i = 0; i < ids.length; i++) {
            if (ids[i] === "settings") { out.push({ kind: "settings", name: t("Параметры", "Settings"), glyph: "settings", path: "" }); continue }
            for (var j = 0; j < folderDefs.length; j++)
                if (folderDefs[j].id === ids[i]) out.push({ kind: "folder", name: folderDefs[j].name, glyph: glyphs[ids[i]] || "folder", path: folderDefs[j].path })
        }
        var custom = []
        try { custom = JSON.parse(cfg.customFolders) } catch (e) { custom = [] }
        for (var k = 0; k < custom.length; k++) out.push({ kind: "folder", name: custom[k].name, glyph: "folder", path: custom[k].path })
        return out
    }

    // ── power ──────────────────────────────────────────────
    readonly property string ksm: "qdbus org.kde.ksmserver /KSMServer org.kde.KSMServerInterface.logout 0 "
    readonly property var powerDefs: [
        { id: "lock",      glyph: "lock",    themeIcon: "system-lock-screen",   ru: "Заблокировать",     en: "Lock",      cmd: "loginctl lock-session || qdbus org.freedesktop.ScreenSaver /ScreenSaver Lock" },
        { id: "sleep",     glyph: "sleep",   themeIcon: "system-suspend",       ru: "Спящий режим",      en: "Sleep",     cmd: "systemctl suspend" },
        { id: "hibernate", glyph: "sleep",   themeIcon: "system-suspend-hibernate", ru: "Гибернация",        en: "Hibernate", cmd: "systemctl hibernate" },
        { id: "shutdown",  glyph: "power",   themeIcon: "system-shutdown",      ru: "Завершение работы", en: "Shut down", cmd: ksm + "2 1 || systemctl poweroff" },
        { id: "restart",   glyph: "restart", themeIcon: "system-reboot",        ru: "Перезагрузка",      en: "Restart",   cmd: ksm + "1 1 || systemctl reboot" },
        { id: "logout",    glyph: "logout",  themeIcon: "system-log-out",       ru: "Выйти из системы",  en: "Sign out",  cmd: ksm + "0 1" }
    ]
    readonly property var powerItems: {
        var ids = cfg.power.length > 0 ? cfg.power.split(",") : [], out = []
        for (var i = 0; i < powerDefs.length; i++) if (ids.indexOf(powerDefs[i].id) >= 0) out.push(powerDefs[i])
        return out
    }
    function doPower(cmd) { plasmoid.expanded = false; exec.run(cmd) }

    // ── background: an own colour and transparency (an option), else the theme's ──
    readonly property bool customBg: cfg.customBg
    readonly property color bgBase: cfg.bgColor.length > 0 ? Qt.darker(cfg.bgColor, 1.0) : PlasmaCore.Theme.backgroundColor
    readonly property color bgFill: Qt.rgba(bgBase.r, bgBase.g, bgBase.b, Math.max(0.1, Math.min(1.0, cfg.bgOpacity / 100)))

    // ── the Windows key ────────────────────────────────────
    // Plasma opens the first "Application Launcher" widget that has a global shortcut when the Meta key is pressed
    Component.onCompleted: {
        load()
        try {
            if (String(plasmoid.globalShortcut) === "") plasmoid.globalShortcut = "Alt+F1"
        } catch (e) {
            console.warn("ORIZON Start: could not set the global shortcut:", e)
        }
    }
    Plasmoid.onExpandedChanged: {
        if (plasmoid.expanded) load()
        else query = ""
    }
}
