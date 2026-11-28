#!/bin/bash
# orizon-add-panel — "Add Panel" of the ORIZON edit mode: a new panel on a free edge of the screen (top, then left, right),
# its settings open at once. Called by the button "Add Panel" that orizon-edit-toolbar.sh puts into the edit mode toolbar.
QD="$(command -v qdbus || command -v qdbus-qt5 || command -v qdbus6)"
[ -n "$QD" ] || exit 1
"$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
    var used = {};
    var ps = panels();
    for (var i = 0; i < ps.length; i++) used[ps[i].location] = true;
    var loc = !used['top'] ? 'top' : (!used['left'] ? 'left' : (!used['right'] ? 'right' : 'bottom'));
    var p = new Panel;
    p.location = loc;
    p.height = 44;
    p.hiding = 'none';
    try { p.showConfigurationInterface(); } catch (e) { }
" >/dev/null 2>&1
