# tools

`start-common/` and `start-src/` are the sources of the three **ORIZON Start** widgets
(`plasmoids/com.orizon.startmenu` = Windows 10, `…startmenu11` = Windows 11, `…startmenu11mini` = Windows 11 compact).
They share `Core.qml` (application list, pinned tiles with folders, recent items, folders, power, launching),
`StartButton.qml`, the glyph icons and `apps.py`. After changing a source file run:

    python3 tools/start-src/build.py

which rewrites the three widget folders in `plasmoids/`.
