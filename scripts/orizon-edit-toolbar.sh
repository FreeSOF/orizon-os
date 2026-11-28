#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════
#  orizon-edit-toolbar — the Edit Mode toolbar of Plasma 5.27 has "Add Widgets" only. This puts an "Add Panel" button next
#  to it (the desktop's right-click menu has neither of the two any more). The button is a copy of "Add Widgets" that runs
#  /usr/local/bin/orizon-add-panel. Idempotent; run again after every upgrade of plasma-desktop (the apt hook does it).
# ═══════════════════════════════════════════════════════════════════════════
[ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
SELF="$(readlink -f "$0")"
FILE="${ORIZON_TOOLBOX_FILE:-$(find /usr/share/plasma -path '*desktoptoolbox*' -name ToolBoxContent.qml 2>/dev/null | head -1)}"
[ -f "$FILE" ] || { echo "orizon-edit-toolbar: ToolBoxContent.qml not found (is plasma-desktop installed?)" >&2; exit 0; }

# the command of the button
if [ -f "$(dirname "$SELF")/orizon-add-panel.sh" ]; then
    install -m 755 "$(dirname "$SELF")/orizon-add-panel.sh" /usr/local/bin/orizon-add-panel
fi

# start from the stock file every time (an upgrade of the package brings a new stock file)
if grep -q 'orizonAddPanel' "$FILE"; then
    [ -f "$FILE.orizon-orig" ] && cp -f "$FILE.orizon-orig" "$FILE"
else
    cp -f "$FILE" "$FILE.orizon-orig"
fi
grep -q 'orizonAddPanel' "$FILE" && exit 0

python3 - "$FILE" << 'PYEOF'
import re, sys
path = sys.argv[1]
src = open(path, encoding="utf-8").read()
m = re.search(r'''(?:[Pp]lasmoid\.)?(?:internalAction|action)\(\s*["']add widgets["']\s*\)''', src)
if not m:
    print("orizon-edit-toolbar: the Add Widgets button was not found: nothing changed"); sys.exit(0)
lines = src.split("\n")
pos = 0
li = 0
for i, ln in enumerate(lines):
    if pos + len(ln) + 1 > m.start():
        li = i; break
    pos += len(ln) + 1
def indent(s): return len(s) - len(s.lstrip(" \t"))
base = indent(lines[li])
start = None
for j in range(li, -1, -1):
    t = lines[j].strip()
    if indent(lines[j]) < base and re.match(r'^[A-Za-z_][\w.]*\s*\{\s*$', t) and not t.startswith(("function", "on")):
        start = j; break
if start is None:
    print("orizon-edit-toolbar: the element of the button was not found: nothing changed"); sys.exit(0)
# the end of the element: the braces are counted from its first line
depth = 0; end = None
for k in range(start, len(lines)):
    code = re.sub(r'"(?:\\.|[^"\\])*"', '""', lines[k])
    code = re.sub(r"'(?:\\.|[^'\\])*'", "''", code)
    code = code.split("//")[0]
    depth += code.count("{") - code.count("}")
    if depth == 0:
        end = k; break
if end is None:
    print("orizon-edit-toolbar: the end of the button was not found: nothing changed"); sys.exit(0)
block = "\n".join(lines[start:end + 1])
# the copy: another action, other ids (an id must be unique in a file)
clone = re.sub(r'''(?:[Pp]lasmoid\.)?(?:internalAction|action)\(\s*["']add widgets["']\s*\)''', "orizonAddPanel", block)
for idname in set(re.findall(r'\bid:\s*(\w+)', block)):
    clone = re.sub(r'\b%s\b' % re.escape(idname), idname + "OrizonPanel", clone)
ind = " " * indent(lines[start])
helper = f'''{ind}OrizonCore.DataSource {{
{ind}    id: orizonPanelExec
{ind}    engine: "executable"
{ind}    onNewData: disconnectSource(sourceName)
{ind}}}
{ind}QtObject {{
{ind}    id: orizonAddPanel
{ind}    readonly property string text: Qt.locale().name.indexOf("ru") === 0 ? "Добавить панель" : "Add Panel"
{ind}    readonly property bool visible: true
{ind}    readonly property bool enabled: true
{ind}    readonly property bool checkable: false
{ind}    readonly property bool checked: false
{ind}    function trigger() {{ orizonPanelExec.connectSource("/usr/local/bin/orizon-add-panel") }}
{ind}}}'''
new = lines[:end + 1] + [helper, clone] + lines[end + 1:]
out = "\n".join(new)
# the import of the DataSource: after the last import line
imps = [i for i, l in enumerate(new) if l.startswith("import ")]
nl = out.split("\n")
nl.insert(imps[-1] + 1 if imps else 0, "import org.kde.plasma.core 2.0 as OrizonCore")
open(path, "w", encoding="utf-8").write("\n".join(nl))
print("orizon-edit-toolbar: the Add Panel button was added to", path)
PYEOF
exit 0
