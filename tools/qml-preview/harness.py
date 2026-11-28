import sys, os, re, json, shutil, xml.etree.ElementTree as ET
os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ["QML_XHR_ALLOW_FILE_READ"] = "1"
widget = sys.argv[1]; shot = sys.argv[2]; w, h = 900, 900
overrides = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
after = sys.argv[4] if len(sys.argv) > 4 else ""
src = f"/home/claude/orizon/plasmoids/{widget}/contents"
pkg = "/tmp/qt/pkg"; shutil.rmtree(pkg, ignore_errors=True); os.makedirs(pkg)
for f in os.listdir(src + "/ui"): shutil.copy(f"{src}/ui/{f}", pkg)
shutil.copytree(src + "/icons", pkg + "/../icons", dirs_exist_ok=True)
shutil.copytree(src + "/code", pkg + "/../code", dirs_exist_ok=True)
# configuration defaults from main.xml
cfg = {}
for e in ET.parse(src + "/config/main.xml").getroot().iter("{http://www.kde.org/standards/kcfg/1.0}entry"):
    d = e.find("{http://www.kde.org/standards/kcfg/1.0}default"); t = e.get("type"); v = (d.text or "") if d is not None else ""
    cfg[e.get("name")] = (v == "true") if t == "Bool" else (int(v) if t == "Int" else v)
apps = json.load(open("/tmp/qt/apps.json"))
cfg["tiles"] = json.dumps(apps["defaults"]); cfg["tilesSeeded"] = True; cfg.update(overrides)
open("/tmp/qt/stubs/StubPlasmoid/PlasmoidStub.qml", "w").write(
    "pragma Singleton\nimport QtQuick 2.15\nQtObject { property var configuration: (" + json.dumps(cfg) + ")\n"
    " property bool expanded: true; property string globalShortcut: \"\"; property int formFactor: 1 }\n")
for f in os.listdir(pkg):
    if not f.endswith(".qml") or f == "configGeneral.qml": continue
    s = open(f"{pkg}/{f}", encoding="utf-8").read()
    s = s.replace("import org.kde.plasma.plasmoid 2.0", "import StubPlasmoid 1.0")
    s = re.sub(r"^\s*Plasmoid\.(preferredRepresentation|activationTogglesExpanded|hideOnWindowDeactivate|icon|toolTipMainText|backgroundHints|onExpandedChanged)\b.*(\n\s+\{?[^\n]*)?$", "", s, flags=re.M) if False else s
    out, skip = [], 0
    lines = s.split("\n"); i = 0
    while i < len(lines):
        l = lines[i]
        m = re.match(r"^(\s*)Plasmoid\.(\w+):\s*(.*)$", l)
        if m and m.group(2) in ("compactRepresentation", "fullRepresentation"):
            out.append(f"{m.group(1)}property Component {m.group(2)}: {m.group(3)}")
        elif m:
            if m.group(2) == "onExpandedChanged" and m.group(3).strip().startswith("{") and not m.group(3).strip().endswith("}"):
                depth = m.group(3).count("{") - m.group(3).count("}")
                while depth > 0:
                    i += 1; depth += lines[i].count("{") - lines[i].count("}")
        else:
            out.append(l)
        i += 1
    s = "\n".join(out)
    s = s.replace("Plasmoid.formFactor", "PlasmoidStub.formFactor")
    s = re.sub(r"\bplasmoid\.", "PlasmoidStub.", s); s = s.replace("target: plasmoid", "target: PlasmoidStub")
    open(f"{pkg}/{f}", "w", encoding="utf-8").write(s)
open("/tmp/qt/Main.qml", "w").write(f'''
import QtQuick 2.15
import QtQuick.Window 2.15
import QtQuick.Layouts 1.15
Window {{
    id: win; width: {w}; height: {h}; visible: true; color: "#e6e6e6"
    Loader {{ id: ld; source: "file:///tmp/qt/pkg/main.qml" }}
    Item {{ id: host; anchors.fill: parent }}
    property var full: null
    Timer {{ interval: 400; running: true; onTriggered: {{
        if (ld.status !== Loader.Ready) {{ console.log("LOAD FAILED " + ld.status); Qt.quit(); return }}
        full = ld.item.fullRepresentation.createObject(host)
        if (!full) {{ console.log("FULL REP FAILED"); Qt.quit(); return }}
        full.width = full.Layout.preferredWidth > 0 ? full.Layout.preferredWidth : {w}; full.height = full.Layout.preferredHeight > 0 ? full.Layout.preferredHeight : {h}; 
        console.log("created, implicit " + full.implicitWidth + "x" + full.implicitHeight)
        full.x = 20; full.y = 20; {after}
    }} }}
    Timer {{ interval: 1800; running: true; onTriggered: {{
        host.grabToImage(function(r) {{ r.saveToFile("{shot}"); console.log("saved"); Qt.quit() }})
    }} }}
}}
''')
from PySide6.QtCore import QUrl, QTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
app = QGuiApplication(sys.argv)
eng = QQmlApplicationEngine()
eng.addImportPath("/tmp/qt/stubs")
eng.load(QUrl.fromLocalFile("/tmp/qt/Main.qml"))
QTimer.singleShot(7000, app.quit)
app.exec()
