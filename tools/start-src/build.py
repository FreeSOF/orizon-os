#!/usr/bin/env python3
"""Builds the three ORIZON Start widgets from the shared sources:
   start-common/ (Core, StartButton, GIcon, glyph icons, apps.py)  +  start-src/ (the three menus, cells, settings page)."""
import json, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "plasmoids")
COMMON = os.path.join(HERE, "..", "start-common")
SRC = HERE

WIDGETS = [
    # id, main file, variant, name (en), description, extra ui files
    ("com.orizon.startmenu",       "main10.qml",     "10",     "ORIZON Start — Windows 10",
     "Start menu in the style of Windows 10: application list, tiles that can be moved and put in folders, your folders and power buttons",
     ["RailButton.qml", "PowerPopup.qml", "FolderPopup.qml"]),
    ("com.orizon.startmenu11",     "main11.qml",     "11",     "ORIZON Start — Windows 11",
     "Big Windows 11 start menu: pinned apps, recent items and all applications on one page",
     ["AppCell.qml", "ToolGlyph.qml", "PinnedGrid.qml", "AllApps.qml", "PowerPopup.qml", "FolderPopup.qml"]),
    ("com.orizon.startmenu11mini", "main11mini.qml", "11mini", "ORIZON Start — Windows 11 (compact)",
     "Compact Windows 11 start menu: big pinned icons, recommended, all apps on a second page",
     ["AppCell.qml", "ToolGlyph.qml", "PinnedGrid.qml", "AllApps.qml", "PowerPopup.qml", "FolderPopup.qml"]),
]

MAIN_XML = '''<?xml version="1.0" encoding="UTF-8"?>
<kcfg xmlns="http://www.kde.org/standards/kcfg/1.0"
      xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
      xsi:schemaLocation="http://www.kde.org/standards/kcfg/1.0 http://www.kde.org/standards/kcfg/1.0/kcfg.xsd">
    <group name="General">
        <!-- Size of the menu in percent -->
        <entry name="menuSize" type="Int"><default>100</default></entry>
        <!-- Windows 10: the size dragged with the mouse, in px; 0 = the default one -->
        <entry name="menuW" type="Int"><default>0</default></entry>
        <entry name="menuH" type="Int"><default>0</default></entry>
        <!-- An own background of the menu: colour (empty = the theme's) and transparency in percent -->
        <entry name="customBg" type="Bool"><default>false</default></entry>
        <entry name="bgColor" type="String"><default></default></entry>
        <entry name="bgOpacity" type="Int"><default>100</default></entry>
        <!-- Windows 10: colour (empty = the accent colour) and opacity of the tiles in percent -->
        <entry name="tileColor" type="String"><default></default></entry>
        <entry name="tileOpacity" type="Int"><default>35</default></entry>
        <!-- Windows 10: pinned tiles in groups, JSON [{name, items: [{id|folder+ids, col, row}]}] -->
        <entry name="tileGroups" type="String"><default>[]</default></entry>
        <!-- Size of the start button icon in px (28 by default); 0 = automatic -->
        <entry name="iconSize" type="Int"><default>28</default></entry>
        <!-- Application list (Windows 10, compact 11): 0 = all applications A-Z (the default), 1 = by categories -->
        <entry name="viewMode" type="Int"><default>0</default></entry>
        <!-- Compact Windows 11: "All apps" as a list (0) or like in the big menu (1) -->
        <!-- Compact Windows 11: true = "All apps" on the SAME page as the pinned apps (like the big menu), false = the old one: a page of its own -->
        <entry name="allOnePage" type="Bool"><default>true</default></entry>
        <entry name="allStyle" type="Int"><default>1</default></entry>
        <!-- The "All" section of the big Windows 11 menu: 0 = grid, 1 = list, 2 = categories -->
        <entry name="allView" type="Int"><default>0</default></entry>
        <!-- Folders and Settings, in this order: home documents downloads music pictures videos desktop settings -->
        <entry name="folders" type="String"><default>documents,downloads,pictures,videos,settings</default></entry>
        <!-- Extra folders chosen by the user, JSON [{name, path}] -->
        <entry name="customFolders" type="String"><default>[]</default></entry>
        <!-- Buttons of the power menu: lock sleep hibernate shutdown restart logout -->
        <entry name="power" type="String"><default>lock,sleep,shutdown,restart,logout</default></entry>
        <!-- Pinned: JSON list of desktop file ids and folders {folder, ids} -->
        <entry name="tiles" type="String"><default>[]</default></entry>
        <!-- The pinned list gets a few common applications once, at the first start -->
        <entry name="tilesSeeded" type="Bool"><default>false</default></entry>
        <!-- Windows 10: the left column shows names -->
        <entry name="railExpanded" type="Bool"><default>false</default></entry>
        <!-- Recently started applications, JSON [{id, t}] -->
        <entry name="recentApps" type="String"><default>[]</default></entry>
        <!-- Icon file of the start button; empty = the ORIZON logo -->
        <entry name="icon" type="String"><default></default></entry>
    </group>
</kcfg>
'''

def config_qml(title_ru, title_en):
    return f'''import QtQuick 2.15
import org.kde.plasma.configuration 2.0

ConfigModel {{
    ConfigCategory {{
        name: Qt.locale().name.indexOf("ru") === 0 ? "{title_ru}" : "{title_en}"
        icon: "start-here-kde"
        source: "configGeneral.qml"
    }}
}}
'''

def main():
    for wid, main_qml, variant, name, desc, extra in WIDGETS:
        d = os.path.join(ROOT, wid)
        shutil.rmtree(d, ignore_errors=True)
        for sub in ("contents/ui", "contents/code", "contents/config", "contents/icons"):
            os.makedirs(os.path.join(d, sub))
        meta = {
            "KPackageStructure": "Plasma/Applet",
            "KPlugin": {
                "Authors": [{"Name": "ORIZON"}],
                "Category": "Application Launcher",
                "Description": desc,
                "EnabledByDefault": True,
                "Icon": "start-here-kde",
                "Id": wid,
                "License": "MIT",
                "Name": name,
                "ServiceTypes": ["Plasma/Applet"],
                "Version": "2.0",
                "Website": "https://freesof.ru/orizon-os",
            },
            "X-Plasma-API": "declarativeappletscript",
            "X-Plasma-MainScript": "ui/main.qml",
            # this is what puts the widgets into "Show Alternatives…" of the start menu
            "X-Plasma-Provides": ["org.kde.plasma.launchermenu"],
        }
        open(os.path.join(d, "metadata.json"), "w", encoding="utf-8").write(json.dumps(meta, indent=4, ensure_ascii=False) + "\n")
        shutil.copy(f"{SRC}/{main_qml}", f"{d}/contents/ui/main.qml")
        for f in ("Core.qml", "StartButton.qml", "GIcon.qml", "CrispIcon.qml", "CtxMenu.qml"):
            shutil.copy(f"{COMMON}/ui/{f}", f"{d}/contents/ui/{f}")
        for f in extra:
            shutil.copy(f"{SRC}/{f}", f"{d}/contents/ui/{f}")
        cfg = open(f"{SRC}/configGeneral.qml", encoding="utf-8").read().replace("@VARIANT@", variant)
        open(f"{d}/contents/ui/configGeneral.qml", "w", encoding="utf-8").write(cfg)
        shutil.copy(f"{COMMON}/code/apps.py", f"{d}/contents/code/apps.py")
        shutil.copy(f"{COMMON}/code/taskpin.py", f"{d}/contents/code/taskpin.py")
        shutil.copy(f"{COMMON}/code/launch.py", f"{d}/contents/code/launch.py")
        for f in os.listdir(f"{COMMON}/icons"):
            shutil.copy(f"{COMMON}/icons/{f}", f"{d}/contents/icons/{f}")
        open(f"{d}/contents/config/main.xml", "w", encoding="utf-8").write(MAIN_XML)
        open(f"{d}/contents/config/config.qml", "w", encoding="utf-8").write(config_qml("Меню «Пуск»", "Start menu"))
        print("built", wid)

main()

# the search widget launches applications with the same helper
shutil.copy(f"{COMMON}/code/launch.py", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "plasmoids", "com.orizon.search", "contents", "code", "launch.py"))
