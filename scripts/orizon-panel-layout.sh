#!/bin/bash
# orizon-panel-layout — ONE-TIME move of an existing ORIZON taskbar to the current default order (every user, once):
#   Start (Win 10) · Search · apps · separator · weather · app tray · language · system tray · clock · notifications · Show desktop
# A taskbar that already has the ORIZON Search button is left alone. Panels that are not ORIZON ones are never touched.
M="$HOME/.config/orizon/panel-layout-v2"
[ -f "$M" ] && exit 0
for i in $(seq 1 40); do qdbus org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 && break; sleep 2; done
qdbus org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 || exit 0     # Plasma is not up: try again at the next login
sleep 8
read -r -d '' JS << 'JSEOF'
var ps = panels();
for (var i = 0; i < ps.length; i++) {
    var p = ps[i], ws = p.widgets(), orizon = false, hasSearch = false;
    for (var j = 0; j < ws.length; j++) {
        if (ws[j].type.indexOf('com.orizon.startmenu') === 0) orizon = true;
        if (ws[j].type === 'com.orizon.search') hasSearch = true;
    }
    if (!orizon || hasSearch) continue;
    var shortcut = '';
    for (var k = 0; k < ws.length; k++) if (ws[k].type === 'com.orizon.startmenu') shortcut = ws[k].globalShortcut;
    for (var r = 0; r < ws.length; r++) ws[r].remove();
    var start = p.addWidget('com.orizon.startmenu');
    start.globalShortcut = shortcut || 'Alt+F1';
    var sr = p.addWidget('com.orizon.search');
    sr.globalShortcut = 'Meta+S';
    var tasks = p.addWidget('org.kde.plasma.icontasks');
    tasks.currentConfigGroup = ['Configuration', 'General'];
    tasks.writeConfig('showOnlyCurrentDesktop', true);
    tasks.writeConfig('groupingStrategy', 1);
    p.addWidget('org.kde.plasma.marginsseparator');
    p.addWidget('com.orizon.weather');
    p.addWidget('com.orizon.apptray');
    p.addWidget('com.orizon.language');
    p.addWidget('com.orizon.tray');
    p.addWidget('com.orizon.clock');
    p.addWidget('com.orizon.notifications');
    p.addWidget('com.orizon.showdesktop');
}
JSEOF
if qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$JS" >/dev/null 2>&1; then
    mkdir -p "$(dirname "$M")"; touch "$M"
fi
