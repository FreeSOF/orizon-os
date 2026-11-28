.pragma library

// Parsers for the output of nmcli / pactl / bluetoothctl / dbus-send.
// Kept free of any QML so they can be unit-tested with plain JavaScript.

// nmcli -t escapes ':' and '\' inside values with a backslash
function splitNm(line) {
    var out = [], cur = "", esc = false
    for (var i = 0; i < line.length; i++) {
        var c = line.charAt(i)
        if (esc) { cur += c; esc = false }
        else if (c === "\\") { esc = true }
        else if (c === ":") { out.push(cur); cur = "" }
        else { cur += c }
    }
    out.push(cur)
    return out
}

// nmcli -t -f TYPE,STATE,DEVICE,CONNECTION device status
function parseNmStatus(text) {
    var r = { ethernet: null, wifi: null }
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
        if (!lines[i]) continue
        var f = splitNm(lines[i])
        if (f.length < 3) continue
        var entry = { type: f[0], state: f[1], device: f[2], connection: f[3] || "" }
        if (entry.type === "ethernet" && (r.ethernet === null || entry.state === "connected")) r.ethernet = entry
        if (entry.type === "wifi" && (r.wifi === null || entry.state === "connected")) r.wifi = entry
    }
    return r
}

// nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list
function parseWifiList(text) {
    var best = {}
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
        if (!lines[i]) continue
        var f = splitNm(lines[i])
        if (f.length < 4 || f[3] === "") continue
        var n = {
            inUse: f[0] === "*",
            signal: parseInt(f[1]) || 0,
            secured: f[2] !== "" && f[2] !== "--",
            ssid: f[3]
        }
        var old = best[n.ssid]
        if (!old || n.inUse || (!old.inUse && n.signal > old.signal)) best[n.ssid] = n
    }
    var list = []
    for (var k in best) list.push(best[k])
    list.sort(function(a, b) {
        if (a.inUse !== b.inUse) return a.inUse ? -1 : 1
        return b.signal - a.signal
    })
    return list
}

// signal 0..100 -> 0..4 bars
function signalLevel(signal) {
    if (signal >= 75) return 4
    if (signal >= 55) return 3
    if (signal >= 35) return 2
    if (signal >= 15) return 1
    return 0
}

// pactl get-sink-volume + get-sink-mute (LC_ALL=C)
function parseVolume(text) {
    var m = /(\d+)%/.exec(text)
    var mute = /Mute:\s*yes/i.test(text)
    return { available: m !== null, volume: m ? parseInt(m[1]) : 0, muted: mute }
}

// volume of a pactl JSON object: percent of the first channel ("70%" -> 70)
function percentOf(vol) {
    for (var ch in vol) {
        var p = parseInt(String(vol[ch].value_percent))
        if (!isNaN(p)) return p
    }
    return 0
}

function parseJsonList(text) {
    try {
        var arr = JSON.parse(text)
        return Object.prototype.toString.call(arr) === "[object Array]" ? arr : []
    } catch (e) {
        return []
    }
}

// pactl --format=json list sinks  -> output devices
function parseSinks(text) {
    var arr = parseJsonList(text), out = []
    for (var i = 0; i < arr.length; i++) {
        var o = arr[i]
        out.push({
            index: o.index,
            name: o.name,
            description: o.description || o.name,
            volume: percentOf(o.volume),
            muted: !!o.mute
        })
    }
    return out
}

// pactl --format=json list sink-inputs  -> playing applications
function parseSinkInputs(text) {
    var arr = parseJsonList(text), out = []
    for (var i = 0; i < arr.length; i++) {
        var o = arr[i], pr = o.properties || {}
        var name = pr["application.name"] || pr["application.process.binary"]   // streams without an application (system events) are skipped
        if (!name) continue
        out.push({
            index: o.index,
            name: name,
            media: pr["media.name"] && pr["media.name"] !== name ? pr["media.name"] : "",
            icon: pr["application.icon_name"] || pr["application.process.binary"] || "",
            volume: percentOf(o.volume),
            muted: !!o.mute
        })
    }
    return out
}

// pactl --format=json list sources  -> microphones (monitors of outputs are skipped)
function parseSources(text) {
    var arr = parseJsonList(text), out = []
    for (var i = 0; i < arr.length; i++) {
        var o = arr[i]
        if (!o.name || /\.monitor$/.test(o.name)) continue
        out.push({
            index: o.index,
            name: o.name,
            description: o.description || o.name,
            volume: percentOf(o.volume),
            muted: !!o.mute
        })
    }
    return out
}

// ── pactl list sinks / sink-inputs / sources — plain text (LC_ALL=C) ─────────
// The text format is the same in every PulseAudio / PipeWire version, unlike
// --format=json (missing in old pactl, and not always valid JSON).

// split "Sink #47\n\tState: ...\nSink #48 ..." into blocks, one per object
function pactlBlocks(text, header) {
    var re = new RegExp("^" + header + " #(\\d+)", "gm"), starts = [], m
    while ((m = re.exec(text)) !== null) starts.push({ pos: m.index, index: parseInt(m[1]) })
    var out = []
    for (var i = 0; i < starts.length; i++) {
        var end = i + 1 < starts.length ? starts[i + 1].pos : text.length
        out.push({ index: starts[i].index, body: text.substring(starts[i].pos, end) })
    }
    return out
}
function pactlField(body, key) {
    var m = new RegExp("^[ \\t]*" + key + ":[ \\t]*(.*)$", "m").exec(body)
    return m ? m[1].trim() : ""
}
function pactlVolume(body) {
    // "Volume: front-left: 45875 /  70% / -9.29 dB, ..."  (not "Base Volume:")
    var m = /^[ \t]*Volume:.*?(\d+)%/m.exec(body)
    return m ? parseInt(m[1]) : 0
}
function pactlProp(body, key) {
    var m = new RegExp("^[ \\t]*" + key.replace(/\./g, "\\.") + " = \"(.*)\"$", "m").exec(body)
    return m ? m[1] : ""
}

function parseSinksText(text) {
    var out = [], blocks = pactlBlocks(text, "Sink")
    for (var i = 0; i < blocks.length; i++) {
        var b = blocks[i].body, name = pactlField(b, "Name")
        if (!name) continue
        out.push({
            index: blocks[i].index,
            name: name,
            description: pactlField(b, "Description") || name,
            volume: pactlVolume(b),
            muted: /^[ \t]*Mute:\s*yes/mi.test(b)
        })
    }
    return out
}

function parseSinkInputsText(text) {
    var out = [], blocks = pactlBlocks(text, "Sink Input")
    for (var i = 0; i < blocks.length; i++) {
        var b = blocks[i].body
        var name = pactlProp(b, "application.name") || pactlProp(b, "application.process.binary")
        if (!name) continue                         // system sounds without an application are skipped
        var media = pactlProp(b, "media.name")
        out.push({
            index: blocks[i].index,
            name: name,
            media: media && media !== name ? media : "",
            icon: pactlProp(b, "application.icon_name") || pactlProp(b, "application.process.binary"),
            volume: pactlVolume(b),
            muted: /^[ \t]*Mute:\s*yes/mi.test(b)
        })
    }
    return out
}

function parseSourcesText(text) {
    var out = [], blocks = pactlBlocks(text, "Source")
    for (var i = 0; i < blocks.length; i++) {
        var b = blocks[i].body, name = pactlField(b, "Name")
        if (!name || /\.monitor$/.test(name) || /^[ \t]*Monitor of Sink:\s*[^n\s]/m.test(b)) continue
        out.push({
            index: blocks[i].index,
            name: name,
            description: pactlField(b, "Description") || name,
            volume: pactlVolume(b),
            muted: /^[ \t]*Mute:\s*yes/mi.test(b)
        })
    }
    return out
}

// upower -i <battery device>
function parseUpower(text) {
    var r = { available: false, percentage: 0, state: "", timeToEmpty: "", timeToFull: "" }
    var m = /percentage:\s*(\d+)/i.exec(text)
    if (!m) return r
    r.available = true
    r.percentage = parseInt(m[1])
    var st = /state:\s*([a-z-]+)/i.exec(text)
    r.state = st ? st[1] : ""
    var te = /time to empty:\s*(.+)/i.exec(text)
    var tf = /time to full:\s*(.+)/i.exec(text)
    r.timeToEmpty = te ? te[1].trim() : ""
    r.timeToFull = tf ? tf[1].trim() : ""
    return r
}

// bluetoothctl show / devices Connected / devices Paired, separated by "---" lines
function parseBluetooth(text) {
    var parts = text.split(/^---$/m)
    var show = parts[0] || ""
    var r = { available: false, powered: false, connected: [], paired: [] }
    if (/Controller\s+[0-9A-F:]{17}/i.test(show)) {
        r.available = true
        r.powered = /Powered:\s*yes/i.test(show)
    }
    function devices(t) {
        var list = [], re = /^Device\s+([0-9A-F:]{17})\s+(.*)$/gim, m
        while ((m = re.exec(t || "")) !== null) list.push({ mac: m[1], name: m[2].trim() })
        return list
    }
    r.connected = devices(parts[1])
    r.paired = devices(parts[2])
    var isConn = {}
    for (var i = 0; i < r.connected.length; i++) isConn[r.connected[i].mac] = true
    for (var j = 0; j < r.paired.length; j++) r.paired[j].connected = !!isConn[r.paired[j].mac]
    return r
}

// dbus-send reply of org.kde.KeyboardLayouts.getLayoutsList
function parseLayouts(out) {
    var strs = [], re = /string "([^"]*)"/g, m
    while ((m = re.exec(out)) !== null) strs.push(m[1])
    var list = []
    for (var i = 0; i + 2 < strs.length; i += 3) {
        list.push({ code: strs[i], variant: strs[i + 1], display: strs[i + 2] })
    }
    return list
}

function parseLayoutIndex(out) {
    var m = /uint32 (\d+)/.exec(out)
    return m ? parseInt(m[1]) : -1
}

// ── USB / removable drives ─────────────────────────────────
// Input: `lsblk -J -b -o NAME,PATH,TRAN,RM,SIZE,TYPE,FSTYPE,LABEL,MODEL,VENDOR,MOUNTPOINT`, a line "---",
// then one line per USB device from sysfs:  manufacturer|product|vid:pid|deviceClass
function usbTruthy(v) { return v === true || v === 1 || v === "1" || v === "true" }

function humanSize(bytes) {
    var n = Number(bytes)
    if (!isFinite(n) || n <= 0) return ""
    var units = ["B", "KB", "MB", "GB", "TB"], i = 0
    while (n >= 1000 && i < units.length - 1) { n /= 1000; i++ }
    return (n >= 100 || i === 0 ? Math.round(n) : Math.round(n * 10) / 10) + " " + units[i]
}

// mount points that mean "this is the running system": never offer to unmount or eject these
function usbIsSystemMount(mp) {
    return mp === "/" || /^\/(boot|home|usr|var|etc|opt|snap)(\/|$)/.test(mp) || mp === "[SWAP]"
}

function usbMount(node) {
    var mp = node.mountpoint
    if (mp === undefined || mp === null) {
        mp = node.mountpoints && node.mountpoints.length ? node.mountpoints.filter(function(x) { return x })[0] : ""
    }
    return mp || ""
}

function usbVolume(node, fallbackName) {
    var mp = usbMount(node)
    return {
        path: node.path || ("/dev/" + node.name),
        label: node.label || "",
        name: node.label || fallbackName || node.name,
        fstype: node.fstype || "",
        size: humanSize(node.size),
        mountpoint: mp,
        mounted: mp.length > 0,
        system: mp.length > 0 && usbIsSystemMount(mp)
    }
}

function parseUsb(out) {
    var parts = String(out).split(/^---$/m)
    var disks = [], others = []
    var json = null
    try { json = JSON.parse(parts[0] || "{}") } catch (e) { json = null }
    var devs = (json && json.blockdevices) ? json.blockdevices : []
    for (var i = 0; i < devs.length; i++) {
        var d = devs[i]
        if (d.type !== "disk") continue
        if (!(d.tran === "usb" || usbTruthy(d.rm))) continue
        var vols = []
        var kids = d.children || []
        for (var k = 0; k < kids.length; k++) {
            var c = kids[k]
            if (c.type !== "part" && c.type !== "crypt" && c.type !== "lvm") continue
            var v = usbVolume(c)
            if (v.fstype.length > 0 || v.mounted) vols.push(v)
        }
        if (kids.length === 0 && ((d.fstype && d.fstype.length > 0) || usbMount(d).length > 0)) {
            vols.push(usbVolume(d))          // a filesystem straight on the disk, no partition table
        }
        var title = ((d.vendor || "").trim() + " " + (d.model || "").trim()).trim()
        if (title.length === 0) title = d.name
        var system = false
        for (var j = 0; j < vols.length; j++) if (vols[j].system) system = true
        disks.push({
            path: d.path || ("/dev/" + d.name),
            name: d.name,
            title: title,
            model: (d.model || "").trim(),
            size: humanSize(d.size),
            transport: d.tran || "",
            volumes: vols,
            mounted: vols.some(function(x) { return x.mounted }),
            system: system
        })
    }
    var lines = (parts[1] || "").split("\n")
    for (var n = 0; n < lines.length; n++) {
        var f = lines[n].split("|")
        if (f.length < 4) continue
        var vendor = f[0].trim(), product = f[1].trim(), id = f[2].trim(), cls = f[3].trim()
        if (product.length === 0 || cls === "09") continue          // hubs are not interesting
        var isDisk = false                                           // already shown as a drive above
        for (var q = 0; q < disks.length; q++) if (disks[q].model.length > 0 && disks[q].model === product) isDisk = true
        if (isDisk) continue
        others.push({ name: product, vendor: vendor, id: id })
    }
    return { disks: disks, others: others }
}

// single-quote a string for /bin/sh
function sh(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'"
}
