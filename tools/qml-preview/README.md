# qml-preview

A headless way to look at the ORIZON Start menus without Plasma: the Plasma modules are replaced by tiny stubs
(`stubs/`), the real QML of a widget is loaded, and a screenshot is saved.

    pip install PySide6-Essentials
    python3 harness.py com.orizon.startmenu11mini /tmp/shot.png '{"allStyle":1}' 'full.allApps = true'

Arguments: widget folder name, output png, optional JSON with settings to override, optional JS run after the
menu is created (`full` is the menu). The harness reads `/tmp/qt/apps.json` (a copy is kept here as `apps.json`;
copy it there first) and writes its temporary files to `/tmp/qt`. It is not part of the installed system.
