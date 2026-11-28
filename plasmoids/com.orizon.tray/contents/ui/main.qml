import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3
import "parse.js" as Parse

// ORIZON System Tray — network, sound, Bluetooth and battery in one group,
// like the Windows taskbar. Each item has its own flyout; everything is configurable.
// Data comes from the standard tools: nmcli (NetworkManager), pactl (PulseAudio /
// PipeWire), bluetoothctl (BlueZ) and KDE's keyboard daemon over D-Bus.
Item {
    id: root

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0
    readonly property var cfg: plasmoid.configuration

    // ── shared state ───────────────────────────────────────
    property string tab: ""                       // which flyout page is open

    // network
    property var netEth: null
    property var netWifi: null
    property var wifiList: []
    property var savedWifi: []
    property var wifiRadio: null                  // true / false / null (unknown)
    property string netBusy: ""
    property string netMessage: ""
    // sound
    property bool volAvailable: false
    property int volume: 0
    property bool muted: false
    property var sinks: []                        // output devices  {index, name, description, volume, muted}
    property var apps: []                         // playing applications {index, name, media, icon, volume, muted}
    property var sources: []                      // microphones
    property string defaultSink: ""
    property string mixerSnapshot: ""
    property bool mixerLoaded: false              // the first answer from pactl has arrived
    property string mixerError: ""               // what pactl said when the device list came back empty
    property int pendingVolume: -1
    property bool mixerDragging: false            // a slider is being dragged: don't overwrite it from polls
    property var pendingMixer: ({})
    // battery
    property bool batAvailable: false
    property int batPercent: 0
    property string batState: ""
    property string batTimeEmpty: ""
    property string batTimeFull: ""
    // quick share (the orizon-quickshared service over D-Bus)
    property bool qsAvailable: false
    property var qs: ({ visible: true, discovering: false, devices: [], transfers: [], history: [], download_dir: "" })
    property string qsSnapshot: ""
    property var qsPending: []                    // files waiting for a recipient (full paths)
    property string qsMessage: ""
    // usb / removable drives
    property var usbDisks: []                     // [{path, title, size, volumes: [...], mounted, system}]
    property var usbOthers: []                    // other USB devices [{name, vendor, id}]
    property string usbSnapshot: ""
    property string usbBusy: ""                   // path of the drive / volume being worked on
    property string usbMessage: ""
    // bluetooth
    property bool btAvailable: false
    property bool btPowered: false
    property var btPaired: []
    property var btConnected: []
    property string btBusy: ""

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    Plasmoid.icon: "preferences-system-network"
    Plasmoid.toolTipMainText: ru ? "Системный лоток" : "System tray"

    // ── helpers ────────────────────────────────────────────
    function t(rus, eng) { return ru ? rus : eng }

    PlasmaCore.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        property var callbacks: ({})
        onNewData: {
            var cb = callbacks[sourceName]
            delete callbacks[sourceName]
            if (cb) cb(data["stdout"] || "", data["stderr"] || "", data["exit code"])
            disconnectSource(sourceName)
        }
        function run(cmd, cb) {
            if (cb) callbacks[cmd] = cb
            connectSource(cmd)
        }
    }
    function sh(s) { return Parse.sh(s) }
    function openKcm(name) { exec.run("kcmshell5 " + name); plasmoid.expanded = false }

    function toggleTab(name) {
        if (plasmoid.expanded && tab === name) {
            plasmoid.expanded = false
            return
        }
        tab = name
        plasmoid.expanded = true
        refreshTab(name)
    }
    function refreshTab(name) {
        if (name === "network") {
            exec.run("nmcli device wifi rescan 2>/dev/null")
            pollNet()
        } else if (name === "volume") {
            pollVolume()
            pollMixer()
        } else if (name === "bluetooth") {
            pollBluetooth()
        } else if (name === "quickshare") {
            qsMessage = ""
            adMessage = ""
            if (shareMode === "airdrop") adStart()
            else { qsStartDiscovery(); pollQs() }
        } else if (name === "usb") {
            usbMessage = ""
            pollUsb()
        } else if (name === "battery") {
            pollBattery()
        }
    }
    Connections {
        target: plasmoid
        function onExpandedChanged() {
            if (!plasmoid.expanded) {
                root.netMessage = ""
                root.usbMessage = ""
                root.qsMessage = ""
                root.adMessage = ""
                root.qsPending = []
                root.qsStopDiscovery()
                root.adStop()
            }
        }
    }

    // ── network (nmcli) ────────────────────────────────────
    readonly property string cmdNet:
        "LC_ALL=C nmcli -t -f TYPE,STATE,DEVICE,CONNECTION device status; echo ---; " +
        "LC_ALL=C nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list --rescan no 2>/dev/null; echo ---; " +
        "LC_ALL=C nmcli radio wifi 2>/dev/null; echo ---; " +
        "LC_ALL=C nmcli -t -f NAME,TYPE connection show 2>/dev/null"
    function pollNet() {
        exec.run(cmdNet, function(out) {
            var parts = out.split(/^---$/m)
            var st = Parse.parseNmStatus(parts[0] || "")
            netEth = st.ethernet
            netWifi = st.wifi
            wifiList = Parse.parseWifiList(parts[1] || "")
            var radio = (parts[2] || "").trim()
            wifiRadio = radio === "enabled" ? true : (radio === "disabled" ? false : null)
            var saved = [], lines = (parts[3] || "").split("\n")
            for (var i = 0; i < lines.length; i++) {
                var f = Parse.splitNm(lines[i])
                if (f.length >= 2 && f[1] === "802-11-wireless") saved.push(f[0])
            }
            savedWifi = saved
        })
    }
    function netIconName() {
        if (netEth && netEth.state === "connected") return "network-ethernet"
        if (netWifi && netWifi.state === "connected") {
            var sig = 60
            for (var i = 0; i < wifiList.length; i++) if (wifiList[i].inUse) { sig = wifiList[i].signal; break }
            return "network-wifi-" + Parse.signalLevel(sig)
        }
        if (wifiRadio === false) return "network-off"
        if (netWifi && /connecting|prepare|config|need-auth|ip-config|ip-check|secondaries/.test(netWifi.state)) return "network-wifi-0"
        return "network-disconnected"
    }
    function netTitle() {
        if (netEth && netEth.state === "connected") return t("Проводное подключение", "Wired connection") + " — " + netEth.connection
        if (netWifi && netWifi.state === "connected") return "Wi-Fi — " + netWifi.connection
        if (wifiRadio === false) return t("Wi-Fi выключен", "Wi-Fi is off")
        return t("Нет подключения", "Not connected")
    }
    function setWifi(on) {
        exec.run("nmcli radio wifi " + (on ? "on" : "off"), function() { pollNet() })
        wifiRadio = on
    }
    function connectWifi(ssid, password) {
        netBusy = ssid
        netMessage = ""
        var cmd
        if (password.length > 0)
            cmd = "nmcli device wifi connect " + sh(ssid) + " password " + sh(password)
        else if (savedWifi.indexOf(ssid) >= 0)
            cmd = "nmcli connection up id " + sh(ssid)
        else
            cmd = "nmcli device wifi connect " + sh(ssid)
        exec.run("timeout 40 " + cmd, function(out, err, code) {
            netBusy = ""
            if (code !== 0) netMessage = t("Не удалось подключиться к «", "Could not connect to “") + ssid + t("»", "”")
            pollNet()
        })
    }
    function disconnectWifi() {
        if (!netWifi || !netWifi.connection) return
        exec.run("nmcli connection down id " + sh(netWifi.connection), function() { pollNet() })
    }

    // ── sound (pactl) ──────────────────────────────────────
    readonly property string cmdVol: "LC_ALL=C pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null; LC_ALL=C pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null"
    function pollVolume() {
        exec.run(cmdVol, function(out) {
            var v = Parse.parseVolume(out)
            volAvailable = v.available
            if (pendingVolume < 0 && !mixerDragging) volume = v.volume
            muted = v.muted
        })
    }
    // Mixer data (only polled while the sound flyout is open)
    // Two independent ways to read the same data, so one failing never leaves the mixer empty:
    //   parts 0-3: the plain-text `pactl list` (forced to English, so the labels are known)
    //   parts 4-6: `pactl --format=json list` (no labels at all, so it is language-proof)
    //   part 7:    the default output device from `pactl info` (old pactl has no get-default-sink)
    // The text lists keep stderr (2>&1) so that an error message can be shown instead of an empty page.
    readonly property string cmdMixer:
        "export LC_ALL=C LANG=C LANGUAGE=C; " +
        "pactl list sinks 2>&1; echo '@@@'; " +
        "pactl list sink-inputs 2>&1; echo '@@@'; " +
        "pactl list sources 2>&1; echo '@@@'; " +
        "pactl get-default-sink 2>&1; echo '@@@'; " +
        "pactl --format=json list sinks 2>/dev/null; echo '@@@'; " +
        "pactl --format=json list sink-inputs 2>/dev/null; echo '@@@'; " +
        "pactl --format=json list sources 2>/dev/null; echo '@@@'; " +
        "pactl info 2>/dev/null | sed -n 's/^Default Sink: *//p'"
    function firstLine(text) {
        var lines = String(text).split("\n")
        for (var i = 0; i < lines.length; i++) if (lines[i].trim().length > 0) return lines[i].trim()
        return ""
    }
    function pollMixer() {
        exec.run(cmdMixer, function(out) {
            if (mixerDragging) return
            // only touch the model when something really changed — otherwise the rows are
            // rebuilt on every poll
            if (out === mixerSnapshot) return
            mixerSnapshot = out
            var p = out.split(/^@@@$/m)
            var s = Parse.parseSinksText(p[0] || "")
            var a = Parse.parseSinkInputsText(p[1] || "")
            var m = Parse.parseSourcesText(p[2] || "")
            if (s.length === 0) s = Parse.parseSinks(p[4] || "")
            if (a.length === 0) a = Parse.parseSinkInputs(p[5] || "")
            if (m.length === 0) m = Parse.parseSources(p[6] || "")
            sinks = s
            apps = a
            sources = m
            var d = firstLine(p[3])
            if (d.length === 0 || /\s/.test(d)) d = firstLine(p[7])        // an error message has spaces, a device name does not
            defaultSink = d
            mixerError = s.length === 0 ? firstLine(p[0]) : ""
            mixerLoaded = true
        })
    }
    // volume / mute of any device or application:  kind = "sink" | "app" | "source"
    function mixerTarget(kind, id) {
        return kind === "app" ? ("set-sink-input-%1 " + id) : ("set-" + kind + "-%1 " + sh(id))
    }
    function setMixerVolume(kind, id, v) {
        var cmd = "pactl " + mixerTarget(kind, id).replace("%1", "volume") + " " + Math.max(0, Math.min(100, Math.round(v))) + "%"
        var p = pendingMixer
        p[kind + ":" + id] = cmd
        pendingMixer = p
        mixTimer.restart()
    }
    function toggleMixerMute(kind, id) {
        exec.run("pactl " + mixerTarget(kind, id).replace("%1", "mute") + " toggle", function() {
            mixerSnapshot = ""
            pollMixer()
            pollVolume()
        })
    }
    Timer {
        id: mixTimer
        interval: 120
        onTriggered: {
            var p = root.pendingMixer
            root.pendingMixer = ({})
            for (var k in p) exec.run(p[k])
        }
    }
    function queueVolume(v) {
        volume = Math.max(0, Math.min(100, Math.round(v)))
        pendingVolume = volume
        volTimer.restart()
    }
    Timer {
        id: volTimer
        interval: 120
        onTriggered: {
            var v = root.pendingVolume
            root.pendingVolume = -1
            if (v >= 0) exec.run("pactl set-sink-volume @DEFAULT_SINK@ " + v + "%")
        }
    }
    function toggleMute() {
        muted = !muted
        exec.run("pactl set-sink-mute @DEFAULT_SINK@ toggle", function() { pollVolume() })
    }
    function setDefaultSink(name) {
        defaultSink = name
        exec.run("pactl set-default-sink " + sh(name), function() { mixerSnapshot = ""; pollVolume(); pollMixer() })
    }
    function volIconName() {
        if (muted || volume === 0) return "volume-muted"
        if (volume < 34) return "volume-low"
        if (volume < 67) return "volume-medium"
        return "volume-high"
    }

    // ── Quick Share (orizon-quickshared, D-Bus) ───────────
    // The service runs in the background (autostart / D-Bus activation): it receives files, asks for consent
    // with a notification, and sends files to phones that are nearby. The tray is its window.
    readonly property string qsCall:
        "busctl --user --json=short call org.orizon.QuickShare /org/orizon/QuickShare org.orizon.QuickShare1 "
    function pollQs() {
        exec.run(qsCall + "GetState", function(out) {
            var ok = false
            try {
                var st = JSON.parse(JSON.parse(out).data[0])
                ok = true
                var snap = JSON.stringify(st)
                if (snap !== qsSnapshot) { qsSnapshot = snap; qs = st }
            } catch (e) {}
            qsAvailable = ok
        })
    }
    function qsStartDiscovery() { exec.run(qsCall + "StartDiscovery") }
    function qsStopDiscovery()  { exec.run(qsCall + "StopDiscovery") }
    function qsStartService() {
        exec.run("setsid -f orizon-quickshared >/dev/null 2>&1 < /dev/null", function() { qsStartTimer.restart() })
    }
    Timer { id: qsStartTimer; interval: 1500; onTriggered: { root.pollQs(); root.qsStartDiscovery() } }
    function qsSetVisible(v) {
        exec.run(qsCall + "SetVisible b " + (v ? "true" : "false"), function() { pollQs() })
    }
    function qsAnswer(method, id) {
        exec.run(qsCall + method + " s " + sh(id), function() { pollQs() })
    }
    function qsFileName(path) { return String(path).split("/").pop() }
    function qsAddFiles(paths) {
        var list = qsPending.slice()
        for (var i = 0; i < paths.length; i++) if (paths[i].length > 0 && list.indexOf(paths[i]) < 0) list.push(paths[i])
        qsPending = list
    }
    // files dropped on the icon or on the page: file:// links -> paths
    function qsDropped(urls) {
        var paths = []
        for (var i = 0; i < urls.length; i++) {
            var u = String(urls[i])
            if (u.indexOf("file://") === 0) paths.push(decodeURIComponent(u.substring(7)))
        }
        if (paths.length === 0) return
        qsAddFiles(paths)
        if (!plasmoid.expanded || tab !== "quickshare") {
            tab = "quickshare"
            plasmoid.expanded = true
            refreshTab("quickshare")
        }
    }
    function qsPick() {
        exec.run("kdialog --getopenfilename \"$HOME\" --multiple --separate-output --title " + sh(t("Выберите файлы", "Choose files")),
                 function(out) { qsAddFiles(String(out).split("\n").filter(function(x) { return x.length > 0 })) })
    }
    function qsSend(deviceId) {
        var files = qsPending
        if (files.length === 0) return
        var args = [deviceId, String(files.length)].concat(files)
        qsMessage = ""
        exec.run(qsCall + "SendFiles sas " + args.map(sh).join(" "), function(out, err, code) {
            if (code !== 0) qsMessage = t("Не удалось отправить: ", "Could not send: ") + String(err).split("\n")[0]
            else qsPending = []
            pollQs()
        })
    }
    function qsStateText(state) {
        switch (state) {
        case "WaitingForUserConsent": return t("Ждёт подтверждения", "Waiting for consent")
        case "ReceivingFiles": return t("Получение…", "Receiving…")
        case "SendingFiles": return t("Отправка…", "Sending…")
        case "Finished": return t("Готово", "Done")
        case "Rejected": return t("Отклонено", "Declined")
        case "Cancelled": return t("Отменено", "Cancelled")
        case "Disconnected": return t("Соединение разорвано", "Disconnected")
        default: return t("Подключение…", "Connecting…")
        }
    }
    function qsOpenDownloads() {
        exec.run(openFolderCmd(sh(qs.download_dir)))
        plasmoid.expanded = false
    }

    // ── AirDrop (orizon-airdrop) ───────────────────────────
    // The same window sends to iPhones and Macs. AirDrop speaks AWDL, a special Wi-Fi mode, so the page first asks
    // what this computer can do (the helper prints JSON) and tells exactly what is missing.
    readonly property string shareMode: (cfg.shareMode === "airdrop" || cfg.shareMode === "localsend") ? "airdrop" : "quickshare"
    property var ad: ({ installed: false, owl_installed: false, awdl: false, available: false, reason: "not-installed", receiving: false,
                        adapters: [], free_adapters: [], download_dir: "" })
    property var adDevices: []
    property bool adScanning: false
    property bool adSending: false
    property bool adBusy: false                     // installing / switching the adapter
    property bool adWanted: false                   // the window is open on the AirDrop page: keep looking
    property string adMessage: ""
    function setShareMode(mode) {
        if (mode === shareMode) return
        cfg.shareMode = mode
        adMessage = ""
        qsMessage = ""
        if (mode === "airdrop") { qsStopDiscovery(); adStart() }
        else { adStop(); qsStartDiscovery(); pollQs() }
    }
    function adPoll() {
        exec.run("orizon-airdrop status", function(out) {
            try { ad = JSON.parse(out) }
            catch (e) { ad = { installed: false, owl_installed: false, awdl: false, available: false, reason: "not-installed", receiving: false, adapters: [], free_adapters: [], download_dir: "" } }
            if (adWanted && ad.available && !adScanning) adScan()
        })
    }
    function adScan() {
        if (adScanning || !ad.available) return
        adScanning = true
        exec.run("orizon-airdrop scan 6", function(out) {
            adScanning = false
            try { var d = JSON.parse(out).devices; if (JSON.stringify(d) !== JSON.stringify(adDevices)) adDevices = d } catch (e) {}
            if (adWanted) adScanTimer.restart()
        })
    }
    function adStart() { adWanted = true; adPoll(); adScanTimer.restart() }
    function adStop() { adWanted = false; adScanTimer.stop(); adDevices = [] }
    Timer { id: adScanTimer; interval: 700; onTriggered: { if (root.adWanted) root.adScan() } }
    Timer { interval: 3000; running: root.adWanted && !root.ad.available && !root.adBusy; repeat: true; onTriggered: root.adPoll() }
    function adSend(id) {
        var files = qsPending
        if (files.length === 0 || adSending) return
        adSending = true
        adMessage = t("Отправка… на устройстве Apple нажмите «Принять».", "Sending… accept it on the Apple device.")
        exec.run("orizon-airdrop send " + sh(id) + " " + files.map(sh).join(" "), function(out) {
            adSending = false
            try {
                var r = JSON.parse(out)
                if (r.ok) { adMessage = t("Отправлено.", "Sent."); qsPending = [] }
                else {
                    var bad = r.results && r.results.length > 0 ? r.results.filter(function(x) { return !x.ok })[0] : null
                    adMessage = bad && bad.message === "declined" ? t("Получатель отклонил передачу.", "The receiver declined.")
                              : t("Не удалось отправить.", "Could not send.")
                }
            } catch (e) { adMessage = t("Не удалось отправить.", "Could not send.") }
        })
    }
    function adSetReceive(on) { exec.run("orizon-airdrop receive " + (on ? "start" : "stop"), function() { adPoll() }) }
    // switching on AWDL: the adapter is taken over by it (it carries no normal network meanwhile)
    function adEnable(iface) {
        adBusy = true
        adMessage = t("Включаю AirDrop на адаптере ", "Switching AirDrop on for ") + iface + "…"
        exec.run("orizon-asroot orizon-owl start " + sh(iface) + " 2>&1", function(out, err, code) {
            adBusy = false
            adMessage = code === 0 ? t("AirDrop включён.", "AirDrop is on.") : t("Не получилось включить: ", "Could not switch on: ") + String(out).trim().split("\n").pop()
            adPoll()
        })
    }
    function adDisable() {
        adBusy = true
        exec.run("orizon-asroot orizon-owl stop 2>&1", function() { adBusy = false; adMessage = t("AirDrop выключен, адаптер свободен.", "AirDrop is off, the adapter is free."); adPoll() })
    }
    function adInstall() {
        adBusy = true
        adMessage = t("Устанавливаю… это займёт несколько минут. Подтвердите пароль в окне.", "Installing… this takes a few minutes. Confirm the password in the dialog.")
        exec.run("orizon-asroot orizon-airdrop-setup 2>&1", function(out, err, code) {
            adBusy = false
            adMessage = code === 0 ? t("Готово.", "Done.") : t("Установка не удалась: ", "Installation failed: ") + String(out).trim().split("\n").pop()
            adPoll()
        })
    }
    function adOpenDownloads() {
        exec.run(openFolderCmd(sh(ad.download_dir || "$HOME")))
        plasmoid.expanded = false
    }

    // ── usb / removable drives (lsblk, udisksctl, sysfs) ───
    readonly property string cmdUsb:
        "LC_ALL=C lsblk -J -b -o NAME,PATH,TRAN,RM,SIZE,TYPE,FSTYPE,LABEL,MODEL,VENDOR,MOUNTPOINT 2>/dev/null; echo '---'; " +
        "for d in /sys/bus/usb/devices/[0-9]*-[0-9.]*; do [ -f \"$d/product\" ] || continue; " +
        "printf '%s|%s|%s:%s|%s\\n' \"$(cat $d/manufacturer 2>/dev/null)\" \"$(cat $d/product 2>/dev/null)\" " +
        "\"$(cat $d/idVendor 2>/dev/null)\" \"$(cat $d/idProduct 2>/dev/null)\" \"$(cat $d/bDeviceClass 2>/dev/null)\"; done"
    function pollUsb() {
        exec.run(cmdUsb, function(out) {
            var u = Parse.parseUsb(out)
            var snap = JSON.stringify(u)
            if (snap === usbSnapshot) return          // nothing changed: don't rebuild the list under the mouse
            usbSnapshot = snap
            usbDisks = u.disks
            usbOthers = u.others
        })
    }
    function usbError(out) {
        if (/DeviceBusy|target is busy/i.test(out))
            return t("Устройство занято. Закройте файлы и программы, которые его используют.", "The device is busy. Close the files and programs that use it.")
        if (/NotAuthorized|not authorized/i.test(out))
            return t("Недостаточно прав для этой операции.", "Not authorized to do that.")
        var line = String(out).split("\n")[0].trim()
        return line.length > 0 ? line : t("Не удалось выполнить операцию.", "The operation failed.")
    }
    function usbRun(cmd, busyKey, okText) {
        usbBusy = busyKey
        usbMessage = ""
        exec.run("( " + cmd + " ) 2>&1", function(out, err, code) {
            usbBusy = ""
            usbMessage = code !== 0 ? usbError(out) : okText
            pollUsb()
        })
    }
    function usbMount(v) { usbRun("udisksctl mount -b " + sh(v.path), v.path, "") }
    function usbUnmount(v) { usbRun("udisksctl unmount -b " + sh(v.path), v.path, "") }
    function usbEject(d) {
        var cmd = ""
        for (var i = 0; i < d.volumes.length; i++) {
            if (d.volumes[i].mounted) cmd += "udisksctl unmount -b " + sh(d.volumes[i].path) + " || exit 1; "
        }
        cmd += "sync; udisksctl power-off -b " + sh(d.path)
        usbRun(cmd, d.path, t("Устройство можно безопасно отключить.", "It is safe to unplug the device now."))
    }
    // Folders open in the DEFAULT file manager (orizon-explorer asks the system which one it is;
    // without it, xdg-open does the same). `target` is a ready shell word: a quoted path or "$d".
    function openFolderCmd(target) {
        return "if command -v orizon-open >/dev/null 2>&1; then orizon-open " + target +
               "; elif command -v orizon-explorer >/dev/null 2>&1; then orizon-explorer " + target +
               "; else xdg-open " + target + "; fi"
    }
    function usbOpen(v) {
        exec.run(openFolderCmd(sh(v.mountpoint)))
        plasmoid.expanded = false
    }
    function openDevices() {
        // where removable drives are mounted: /media/<user>, or /run/media/<user>, or the home folder
        exec.run("d=/media/\"$USER\"; [ -d \"$d\" ] || d=/run/media/\"$USER\"; [ -d \"$d\" ] || d=\"$HOME\"; " +
                 openFolderCmd("\"$d\""))
        plasmoid.expanded = false
    }

    // ── bluetooth (bluetoothctl) ───────────────────────────
    readonly property string cmdBt:
        "LC_ALL=C timeout 4 bluetoothctl show 2>&1; echo ---; " +
        "LC_ALL=C timeout 4 bluetoothctl devices Connected 2>/dev/null; echo ---; " +
        "LC_ALL=C timeout 4 bluetoothctl devices Paired 2>/dev/null"
    function pollBluetooth() {
        exec.run(cmdBt, function(out) {
            var b = Parse.parseBluetooth(out)
            btAvailable = b.available
            btPowered = b.powered
            btConnected = b.connected
            btPaired = b.paired
        })
    }
    function setBtPower(on) {
        btPowered = on
        exec.run((on ? "rfkill unblock bluetooth; " : "") + "bluetoothctl power " + (on ? "on" : "off"), function() { pollBluetooth() })
    }
    function toggleBtDevice(dev) {
        btBusy = dev.mac
        exec.run("timeout 25 bluetoothctl " + (dev.connected ? "disconnect " : "connect ") + dev.mac, function() {
            btBusy = ""
            pollBluetooth()
        })
    }
    function btIconName() {
        if (!btPowered) return "bluetooth-off"
        return btConnected.length > 0 ? "bluetooth-connected" : "bluetooth"
    }

    // ── battery (upower) ───────────────────────────────────
    readonly property string cmdBat: "LC_ALL=C bat=$(upower -e 2>/dev/null | grep -m1 -i battery); [ -n \"$bat\" ] && upower -i \"$bat\""
    function pollBattery() {
        exec.run(cmdBat, function(out) {
            var b = Parse.parseUpower(out)
            batAvailable = b.available
            batPercent = b.percentage
            batState = b.state
            batTimeEmpty = b.timeToEmpty
            batTimeFull = b.timeToFull
        })
    }
    function batIconName() {
        if (batState === "charging" || batState === "pending-charge") return "battery-charging"
        if (batPercent <= 10) return "battery-0"
        if (batPercent <= 30) return "battery-1"
        if (batPercent <= 55) return "battery-2"
        if (batPercent <= 80) return "battery-3"
        return "battery-4"
    }
    function batStateText() {
        switch (batState) {
        case "charging":         return t("Заряжается", "Charging")
        case "discharging":      return t("Работает от батареи", "On battery")
        case "fully-charged":    return t("Полностью заряжена", "Fully charged")
        case "pending-charge":   return t("Ожидает зарядки", "Waiting to charge")
        case "pending-discharge":return t("Ожидает разрядки", "Waiting to discharge")
        case "empty":            return t("Разряжена", "Empty")
        }
        return ""
    }
    function batDetail() {
        if (batState === "discharging" && batTimeEmpty.length > 0) return t("Осталось: ", "Time left: ") + batTimeEmpty
        if (batState === "charging" && batTimeFull.length > 0) return t("До полной зарядки: ", "Until full: ") + batTimeFull
        return ""
    }

    // ── polling ────────────────────────────────────────────
    Component.onCompleted: {
        pollVolume(); pollNet(); pollBluetooth(); pollBattery(); pollUsb(); pollQs()
    }
    Timer { interval: 1500; running: cfg.showVolume;    repeat: true; onTriggered: root.pollVolume() }
    Timer { interval: 4000; running: cfg.showNetwork;   repeat: true; onTriggered: root.pollNet() }
    Timer { interval: 30000; running: cfg.showBattery; repeat: true; onTriggered: root.pollBattery() }
    Timer {                                 // live mixer while its flyout is open
        interval: 1500
        running: plasmoid.expanded && root.tab === "volume"
        repeat: true
        onTriggered: root.pollMixer()
    }
    Timer { interval: 4000; running: cfg.showBluetooth; repeat: true; onTriggered: root.pollBluetooth() }
    Timer { interval: 3000; running: cfg.showUsb; repeat: true; onTriggered: root.pollUsb() }
    Timer { interval: plasmoid.expanded && root.tab === "quickshare" ? 1000 : 5000; running: cfg.showQuickShare; repeat: true; onTriggered: root.pollQs() }

    // ── taskbar representation ─────────────────────────────
    Plasmoid.compactRepresentation: Item {

        // The Plasma shell draws a frame (a "tab" with a coloured line) round an opened widget. ORIZON does not want it:
        // the shell exposes it as `expandedFeedback` of the applet, so it is hidden from here.
        Item {
            id: noShellFrame
            visible: false
            function hide() {
                var p = noShellFrame.parent ? noShellFrame.parent.parent : null
                while (p) {
                    if (p.expandedFeedback) { p.expandedFeedback.opacity = 0; p.expandedFeedback.visible = false; return }
                    p = p.parent
                }
            }
            Connections { target: noShellFrame.parent; function onParentChanged() { noShellFrame.hide() } }
            Timer { interval: 300; running: true; repeat: true; property int n: 0; onTriggered: { noShellFrame.hide(); if (++n > 10) stop() } }
            Component.onCompleted: hide()
        }
        id: compact

        // panel thickness: height on a horizontal panel, width on a vertical one
        readonly property real thick: root.vertical ? width : height
        readonly property int iconPx: cfg.iconSize > 0 ? cfg.iconSize : (thick < 36 ? Math.max(14, Math.round(thick * 0.45)) : 18)
        readonly property bool usbVisible: cfg.showUsb && (root.usbDisks.length > 0 || !cfg.autoHideUsb)
        readonly property bool btVisible: cfg.showBluetooth && (root.btAvailable || !cfg.autoHideBluetooth)

        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical
        Layout.minimumWidth: root.vertical ? 0 : row.implicitWidth + 4
        Layout.preferredWidth: root.vertical ? -1 : row.implicitWidth + 4
        Layout.minimumHeight: root.vertical ? row.implicitHeight + 8 : 0
        Layout.preferredHeight: root.vertical ? row.implicitHeight + 8 : -1

        // a row on a horizontal panel, a column on a vertical one
        GridLayout {
            id: row
            anchors.centerIn: parent
            flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
            rows: root.vertical ? 99 : 1
            columns: root.vertical ? 1 : 99
            rowSpacing: cfg.itemSpacing
            columnSpacing: cfg.itemSpacing

            TrayButton {                                   // Quick Share: drop a file on the icon to send it
                visible: cfg.showQuickShare
                thick: compact.thick
                vertical: root.vertical
                acceptsDrops: true
                active: plasmoid.expanded && root.tab === "quickshare"
                onClicked: root.toggleTab("quickshare")
                onFilesDropped: root.qsDropped(urls)
                Glyph {
                    width: compact.iconPx
                    height: compact.iconPx
                    name: "quickshare"
                    opacity: root.qsAvailable ? 1.0 : 0.5
                }
            }

            TrayButton {                                   // usb / removable drives
                visible: compact.usbVisible
                thick: compact.thick
                vertical: root.vertical
                active: plasmoid.expanded && root.tab === "usb"
                onClicked: root.toggleTab("usb")
                Glyph {
                    width: compact.iconPx
                    height: compact.iconPx
                    name: "usb"
                }
            }

            TrayButton {                                   // bluetooth
                visible: compact.btVisible
                thick: compact.thick
                vertical: root.vertical
                active: plasmoid.expanded && root.tab === "bluetooth"
                onClicked: root.toggleTab("bluetooth")
                onMiddleClicked: root.setBtPower(!root.btPowered)
                Glyph {
                    width: compact.iconPx
                    height: compact.iconPx
                    name: root.btIconName()
                }
            }

            TrayButton {                                   // network
                visible: cfg.showNetwork
                thick: compact.thick
                vertical: root.vertical
                active: plasmoid.expanded && root.tab === "network"
                onClicked: root.toggleTab("network")
                Glyph {
                    width: compact.iconPx
                    height: compact.iconPx
                    name: root.netIconName()
                }
            }

            TrayButton {                                   // sound
                visible: cfg.showVolume
                thick: compact.thick
                vertical: root.vertical
                active: plasmoid.expanded && root.tab === "volume"
                onClicked: root.toggleTab("volume")
                onMiddleClicked: root.toggleMute()
                onScrolled: root.queueVolume(root.volume + direction * 5)
                Glyph {
                    width: compact.iconPx
                    height: compact.iconPx
                    name: root.volIconName()
                }
            }

            TrayButton {                                   // battery (only when the computer has one)
                visible: cfg.showBattery && root.batAvailable
                thick: compact.thick
                vertical: root.vertical
                active: plasmoid.expanded && root.tab === "battery"
                onClicked: root.toggleTab("battery")
                Glyph {
                    width: compact.iconPx
                    height: compact.iconPx
                    name: root.batIconName()
                }
            }
        }
    }

    // ── flyout ─────────────────────────────────────────────
    Plasmoid.fullRepresentation: Item {
        id: flyout

        readonly property var page: root.tab === "network" ? netPage
                                  : (root.tab === "volume" ? volPage
                                  : (root.tab === "bluetooth" ? btPage
                                  : (root.tab === "usb" ? usbPage
                                  : (root.tab === "quickshare" ? qsPage
                                  : batPage))))
        readonly property real margin: PlasmaCore.Units.largeSpacing
        readonly property real wantW: PlasmaCore.Units.gridUnit * 20
        readonly property real wantH: Math.min(PlasmaCore.Units.gridUnit * 30, page.implicitHeight + margin * 2)

        Layout.minimumWidth: wantW
        Layout.preferredWidth: wantW
        Layout.minimumHeight: wantH
        Layout.preferredHeight: wantH

        NetworkPage {
            id: netPage
            tray: root
            visible: root.tab === "network"
            anchors.fill: parent
            anchors.margins: flyout.margin
        }
        VolumePage {
            id: volPage
            tray: root
            visible: root.tab === "volume"
            anchors.fill: parent
            anchors.margins: flyout.margin
        }
        BluetoothPage {
            id: btPage
            tray: root
            visible: root.tab === "bluetooth"
            anchors.fill: parent
            anchors.margins: flyout.margin
        }
        QuickSharePage {
            id: qsPage
            tray: root
            visible: root.tab === "quickshare"
            anchors.fill: parent
            anchors.margins: flyout.margin
        }
        UsbPage {
            id: usbPage
            tray: root
            visible: root.tab === "usb"
            anchors.fill: parent
            anchors.margins: flyout.margin
        }
        BatteryPage {
            id: batPage
            tray: root
            visible: root.tab === "battery"
            anchors.fill: parent
            anchors.margins: flyout.margin
        }
    }
}
