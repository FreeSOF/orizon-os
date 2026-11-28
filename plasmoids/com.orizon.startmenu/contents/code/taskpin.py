#!/usr/bin/env python3
"""Pins / unpins an application on the taskbar of the running Plasma (the "Pin to taskbar" of the start menu).

    taskpin.py list                 prints the desktop files that are pinned (one per line)
    taskpin.py add  <file.desktop>
    taskpin.py remove <file.desktop>

It does what a person does in the taskbar's settings, through Plasma's own scripting (evaluateScript): the launchers
of every "Icons-only Task Manager" / "Task Manager" widget of every panel are changed and reloaded at once.
"""
import json, os, shutil, subprocess, sys

JS = r"""
var act = %(act)s, id = %(id)s, out = [];
function base(s) { s = String(s); var i = Math.max(s.lastIndexOf('/'), s.lastIndexOf(':')); return s.substring(i + 1); }
var ps = panels();
for (var i = 0; i < ps.length; i++) {
    var ws = ps[i].widgets();
    for (var j = 0; j < ws.length; j++) {
        var w = ws[j];
        if (w.type !== 'org.kde.plasma.icontasks' && w.type !== 'org.kde.plasma.taskmanager') continue;
        w.currentConfigGroup = ['General'];
        var cur = w.readConfig('launchers', []), l = [];
        if (typeof cur === 'string') l = cur.length ? cur.split(',') : [];
        else for (var k = 0; k < cur.length; k++) l.push(String(cur[k]));
        var has = false;
        for (var m = 0; m < l.length; m++) if (base(l[m]) === id) has = true;
        if (act === 'add' && !has) { l.push('applications:' + id); w.writeConfig('launchers', l); w.reloadConfig(); }
        if (act === 'remove' && has) {
            var n = [];
            for (var q = 0; q < l.length; q++) if (base(l[q]) !== id) n.push(l[q]);
            w.writeConfig('launchers', n); w.reloadConfig();
        }
        for (var r = 0; r < l.length; r++) out.push(base(l[r]));
    }
}
out.join('\n');
"""

def run_script(act, ident):
    js = JS % {"act": json.dumps(act), "id": json.dumps(ident)}
    for tool in ("qdbus", "qdbus-qt5"):
        if shutil.which(tool):
            r = subprocess.run([tool, "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.evaluateScript", js],
                               capture_output=True, text=True)
            if r.returncode == 0:
                return r.stdout
    if shutil.which("busctl"):
        r = subprocess.run(["busctl", "--user", "call", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell",
                            "evaluateScript", "s", js], capture_output=True, text=True)
        if r.returncode == 0:
            out = r.stdout.strip()
            if out.startswith("s "):
                try:
                    return json.loads(out[2:])
                except ValueError:
                    return out[2:].strip('"')
            return out
    return ""

def main():
    if len(sys.argv) < 2:
        return
    act = sys.argv[1]
    ident = os.path.basename(sys.argv[2]) if len(sys.argv) > 2 else ""
    out = run_script(act, ident)
    if act == "list":
        print(json.dumps(sorted(set(x for x in out.split("\n") if x.strip()))))

main()
