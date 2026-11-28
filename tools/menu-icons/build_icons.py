#!/usr/bin/env python3
"""ORIZON action icons (the icons of context menus, toolbars and buttons): a minimal outline set on a 24x24 grid.

    python3 build_icons.py        -> kde/icons/ORIZON-Dark , kde/icons/ORIZON-Light

Two icon themes are made (they INHERIT ePapirus, so every other icon stays as it was): ORIZON-Dark has light strokes,
ORIZON-Light has dark strokes. Only action icons are replaced. Drawn from scratch for ORIZON (the shapes are simple
geometry), stroke 1.6, round caps and joins.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "kde", "icons")

# name -> SVG content (24x24, stroke only; "F" = a filled detail uses currentColor)
I = {}
def icon(names, body):
    for n in names.split():
        I[n] = body

icon("edit-copy edit-copy-path", '<rect x="9" y="9" width="11" height="11" rx="2.6"/><path d="M5.2 15V6.8A2.6 2.6 0 0 1 7.8 4.2H15"/>')
icon("edit-cut", '<circle cx="6.5" cy="6.5" r="2.6"/><circle cx="6.5" cy="17.5" r="2.6"/><path d="M8.4 8.3 20 19M8.4 15.7 20 5"/>')
icon("edit-paste", '<rect x="5" y="5" width="14" height="16" rx="2.6"/><rect x="9" y="2.8" width="6" height="4.4" rx="1.4"/>')
icon("edit-delete edit-delete-shred", '<path d="M4.5 7h15M9.5 7V4.8c0-.5.4-.8.8-.8h3.4c.4 0 .8.3.8.8V7M6.5 7l.8 11.6A2 2 0 0 0 9.3 20.5h5.4a2 2 0 0 0 2-1.9L17.5 7M10 11v5.5M14 11v5.5"/>')
icon("edit-rename document-edit edit-entry", '<path d="M4.5 19.5 5.2 16 16.3 4.9a2.1 2.1 0 0 1 3 3L8.2 18.8z"/><path d="M14.5 6.7l2.8 2.8"/>')
icon("edit-select-all edit-select", '<rect x="4.2" y="4.2" width="15.6" height="15.6" rx="3.4" stroke-dasharray="3.2 2.6"/>')
icon("edit-undo", '<path d="M9 5 4.5 9.5 9 14"/><path d="M5 9.5h9a5.5 5.5 0 0 1 0 11h-3"/>')
icon("edit-redo", '<path d="M15 5l4.5 4.5L15 14"/><path d="M19 9.5h-9a5.5 5.5 0 0 0 0 11h3"/>')
icon("edit-find", '<circle cx="10.5" cy="10.5" r="6.2"/><path d="M15.2 15.2 20 20"/>')
icon("edit-clear edit-clear-all edit-clear-locationbar-rtl edit-clear-locationbar-ltr", '<circle cx="12" cy="12" r="8.5"/><path d="M9 9l6 6M15 9l-6 6"/>')
icon("document-open document-open-folder", '<path d="M3.5 7.6A2.6 2.6 0 0 1 6.1 5h3.9l2 2.4h6A2.6 2.6 0 0 1 20.6 10v7.4a2.6 2.6 0 0 1-2.6 2.6H6.1a2.6 2.6 0 0 1-2.6-2.6z"/>')
icon("folder-new", '<path d="M3.5 7.6A2.6 2.6 0 0 1 6.1 5h3.9l2 2.4h6A2.6 2.6 0 0 1 20.6 10v7.4a2.6 2.6 0 0 1-2.6 2.6H6.1a2.6 2.6 0 0 1-2.6-2.6z"/><path d="M12 11.5v5M9.5 14h5"/>')
icon("document-new", '<path d="M14 3.2H7.8A2.6 2.6 0 0 0 5.2 5.8v12.4a2.6 2.6 0 0 0 2.6 2.6h8.4a2.6 2.6 0 0 0 2.6-2.6V8z"/><path d="M14 3.2V8h4.8M12 11.8v5M9.5 14.3h5"/>')
icon("document-save document-save-all", '<path d="M5 6A2.6 2.6 0 0 1 7.6 3.4H16l3.6 3.6v11.4A2.6 2.6 0 0 1 17 21H7.6A2.6 2.6 0 0 1 5 18.4z"/><path d="M8.2 3.6v4.6h6.6V3.6M8.2 20.8v-6h7.6v6"/>')
icon("document-save-as", '<path d="M5 6A2.6 2.6 0 0 1 7.6 3.4H16l3.6 3.6v6"/><path d="M5 6v12.4A2.6 2.6 0 0 0 7.6 21H11M8.2 3.6v4.6h6.6V3.6"/><path d="M14 20.5l.5-2.4 4.4-4.4a1.5 1.5 0 0 1 2.1 2.1l-4.4 4.4z"/>')
icon("document-print", '<path d="M7 9V3.8h10V9"/><rect x="3.8" y="9" width="16.4" height="8" rx="2.6"/><path d="M7 14h10v6.2H7z"/>')
icon("document-properties help-about", '<circle cx="12" cy="12" r="8.6"/><path d="M12 11v5.2M12 7.9v.1"/>')
icon("document-export document-share", '<path d="M12 15V3.8M8 7.6l4-3.8 4 3.8M5 12.5v5A2.6 2.6 0 0 0 7.6 20h8.8a2.6 2.6 0 0 0 2.6-2.6v-5"/>')
icon("document-import", '<path d="M12 3.8V15M8 11.4l4 3.8 4-3.8M5 12.5v5A2.6 2.6 0 0 0 7.6 20h8.8a2.6 2.6 0 0 0 2.6-2.6v-5"/>')
icon("document-open-recent view-history", '<circle cx="12" cy="12" r="8.6"/><path d="M12 7.2V12l3.2 2"/>')
icon("list-add", '<path d="M12 5v14M5 12h14"/>')
icon("list-remove", '<path d="M5 12h14"/>')
icon("view-refresh", '<path d="M19.5 11A7.6 7.6 0 0 0 6 7.4L4.5 9M4.5 4v5h5M4.5 13A7.6 7.6 0 0 0 18 16.6L19.5 15M19.5 20v-5h-5"/>')
icon("window-close dialog-close dialog-cancel", '<path d="M6 6l12 12M18 6 6 18"/>')
icon("dialog-ok dialog-ok-apply", '<path d="M5 12.6 9.6 17 19 7.4"/>')
icon("application-exit", '<path d="M10 20H6.6A2.6 2.6 0 0 1 4 17.4V6.6A2.6 2.6 0 0 1 6.6 4H10M15.5 8l4 4-4 4M19.5 12H9.5"/>')
icon("window-new", '<rect x="3.5" y="5" width="17" height="14" rx="2.8"/><path d="M3.5 9.5h17M12 12.6v4M10 14.6h4"/>')
icon("tab-new", '<path d="M3.8 18.4V7.2A2.6 2.6 0 0 1 6.4 4.6h3.4l1.8 2.4h6A2.6 2.6 0 0 1 20.2 9.6v8.8"/><path d="M3.8 18.4h16.4M12 10.8v4.4M9.8 13h4.4"/>')
icon("go-up", '<path d="M12 19V5M6 11l6-6 6 6"/>')
icon("go-down", '<path d="M12 5v14M6 13l6 6 6-6"/>')
icon("go-next", '<path d="M5 12h14M13 6l6 6-6 6"/>')
icon("go-previous", '<path d="M19 12H5M11 6l-6 6 6 6"/>')
icon("go-home", '<path d="M4 11.2 12 4l8 7.2M6 9.6V19a1 1 0 0 0 1 1h3.4v-5.4h3.2V20H17a1 1 0 0 0 1-1V9.6"/>')
icon("configure", '<path d="M4 7.5h8.5M17 7.5h3M4 16.5h3M11.5 16.5H20"/><circle cx="14.7" cy="7.5" r="2.2"/><circle cx="9.3" cy="16.5" r="2.2"/>')
icon("help-contents", '<circle cx="12" cy="12" r="8.6"/><path d="M9.5 9.6a2.6 2.6 0 1 1 3.7 2.3c-.8.4-1.2 1-1.2 1.9M12 16.8v.1"/>')
icon("bookmark-new bookmark-add", '<path d="M7 4.2A1.6 1.6 0 0 1 8.6 2.6h6.8A1.6 1.6 0 0 1 17 4.2V21l-5-3.8L7 21z"/>')
icon("insert-link edit-link", '<path d="M10.2 13.8a3.9 3.9 0 0 0 5.5 0l3-3a3.9 3.9 0 0 0-5.5-5.5l-1 1M13.8 10.2a3.9 3.9 0 0 0-5.5 0l-3 3a3.9 3.9 0 0 0 5.5 5.5l1-1"/>')
icon("view-fullscreen", '<path d="M4 9V6.2A2.2 2.2 0 0 1 6.2 4H9M15 4h2.8A2.2 2.2 0 0 1 20 6.2V9M20 15v2.8a2.2 2.2 0 0 1-2.2 2.2H15M9 20H6.2A2.2 2.2 0 0 1 4 17.8V15"/>')
icon("view-restore view-fullscreen-exit", '<path d="M9 4v2.8A2.2 2.2 0 0 1 6.8 9H4M20 9h-2.8A2.2 2.2 0 0 1 15 6.8V4M15 20v-2.8a2.2 2.2 0 0 1 2.2-2.2H20M4 15h2.8A2.2 2.2 0 0 1 9 17.2V20"/>')
icon("utilities-terminal utilities-terminal-symbolic dialog-scripts", '<rect x="3.5" y="4.5" width="17" height="15" rx="3"/><path d="M7.6 9.8l3 2.7-3 2.7M12.8 15.4h3.6"/>')
icon("view-sort view-sort-ascending view-sort-descending", '<path d="M4.5 7h6M4.5 12h10M4.5 17h14"/>')
icon("view-list-icons view-choose view-grid", '<rect x="4" y="4" width="6.6" height="6.6" rx="1.8"/><rect x="13.4" y="4" width="6.6" height="6.6" rx="1.8"/><rect x="4" y="13.4" width="6.6" height="6.6" rx="1.8"/><rect x="13.4" y="13.4" width="6.6" height="6.6" rx="1.8"/>')
icon("view-list-details view-list-text view-list-tree", '<path d="M9.5 6.5H20M9.5 12H20M9.5 17.5H20M4.5 6.5h.1M4.5 12h.1M4.5 17.5h.1"/>')
icon("view-visible view-preview", '<path d="M2.8 12S6 5.8 12 5.8 21.2 12 21.2 12 18 18.2 12 18.2 2.8 12 2.8 12z"/><circle cx="12" cy="12" r="2.9"/>')
icon("view-hidden", '<path d="M10.2 5.9A9.4 9.4 0 0 1 12 5.8C18 5.8 21.2 12 21.2 12a15 15 0 0 1-2.3 3M6.5 7.6A15 15 0 0 0 2.8 12S6 18.2 12 18.2a9.4 9.4 0 0 0 3.7-.8M9.9 9.9a2.9 2.9 0 0 0 4.2 4.2M4 4l16 16"/>')
icon("media-playback-start", '<path d="M8 5.2v13.6L19 12z"/>')
icon("media-playback-pause", '<path d="M8.5 5.5v13M15.5 5.5v13"/>')
icon("media-playback-stop", '<rect x="6.2" y="6.2" width="11.6" height="11.6" rx="2.4"/>')
icon("preferences-desktop-wallpaper", '<rect x="3.5" y="5" width="17" height="14" rx="2.8"/><circle cx="9" cy="10" r="1.5"/><path d="M4 17l5-4.6 3.6 3 3-2.6 4.4 3.6"/>')
icon("preferences-desktop-display video-display preferences-desktop-display-symbolic", '<rect x="3.5" y="9" width="12" height="9" rx="2"/><path d="M8 9V6.6A2.6 2.6 0 0 1 10.6 4H18.4A2.6 2.6 0 0 1 21 6.6V12.4A2.6 2.6 0 0 1 18.4 15H15.5M9.5 21h5M9.5 18v3"/>')
icon("lock", '<rect x="5" y="10.6" width="14" height="9.6" rx="2.6"/><path d="M8.2 10.6V8a3.8 3.8 0 0 1 7.6 0v2.6"/>')
icon("unlock lock-open", '<rect x="5" y="10.6" width="14" height="9.6" rx="2.6"/><path d="M8.2 10.6V8a3.8 3.8 0 0 1 7.2-1.7"/>')
icon("archive-insert", '<path d="M4 7.6h16V18a2.4 2.4 0 0 1-2.4 2.4H6.4A2.4 2.4 0 0 1 4 18zM5.4 7.6l1.2-2.9A1.6 1.6 0 0 1 8.1 3.8h7.8a1.6 1.6 0 0 1 1.5.9l1.2 2.9"/><path d="M12 11.4v5.2M9.8 14.6l2.2 2 2.2-2"/>')
icon("archive-extract", '<path d="M4 7.6h16V18a2.4 2.4 0 0 1-2.4 2.4H6.4A2.4 2.4 0 0 1 4 18zM5.4 7.6l1.2-2.9A1.6 1.6 0 0 1 8.1 3.8h7.8a1.6 1.6 0 0 1 1.5.9l1.2 2.9"/><path d="M12 16.6v-5.2M9.8 13.4l2.2-2 2.2 2"/>')
icon("mail-send", '<path d="M20.4 4 3.6 10.4l6.6 2.6 2.6 6.6zM10.2 13l4.4-4.4"/>')
icon("download document-download", '<path d="M12 4v11M8 11.4l4 3.8 4-3.8M5 19.5h14"/>')
icon("show-menu", '<path d="M4.5 7h15M4.5 12h15M4.5 17h15"/>')
icon("widget-alternatives", '<rect x="4" y="4" width="7.2" height="7.2" rx="2"/><rect x="12.8" y="4" width="7.2" height="7.2" rx="2"/><rect x="4" y="12.8" width="7.2" height="7.2" rx="2"/><path d="M16.4 13.4v6M13.4 16.4h6"/>')
icon("window-minimize", '<path d="M6 17.5h12"/>')
icon("window-maximize", '<rect x="5.5" y="5.5" width="13" height="13" rx="2.4"/>')
icon("zoom-in", '<circle cx="10.5" cy="10.5" r="6.2"/><path d="M15.2 15.2 20 20M10.5 7.9v5.2M7.9 10.5h5.2"/>')
icon("zoom-out", '<circle cx="10.5" cy="10.5" r="6.2"/><path d="M15.2 15.2 20 20M7.9 10.5h5.2"/>')
icon("object-rotate-left", '<path d="M4.5 11A7.6 7.6 0 1 1 7 17.7M4.5 5.5V11H10"/>')
icon("object-rotate-right", '<path d="M19.5 11A7.6 7.6 0 1 0 17 17.7M19.5 5.5V11H14"/>')


# icons that exist only for the start menu context menus (also written to tools/start-common/icons)
icon("orizon-pin", '<path d="M12 16.5V21M8.2 4.5h7.6M9.6 4.5v5.2L6.8 14.5h10.4l-2.8-4.8V4.5"/>')
icon("orizon-unpin", '<path d="M12 16.5V21M8.2 4.5h7.6M9.6 4.5v5.2L6.8 14.5h10.4l-2.8-4.8V4.5M4 4l16 16"/>')
icon("orizon-taskbar-pin", '<rect x="3.5" y="5" width="17" height="14" rx="2.8"/><path d="M3.5 15h17M12 8v4.2M9.9 10.1h4.2"/>')
icon("orizon-taskbar-unpin", '<rect x="3.5" y="5" width="17" height="14" rx="2.8"/><path d="M3.5 15h17M9.9 10.1h4.2"/>')
icon("orizon-desktop-add", '<rect x="3.2" y="4.5" width="17.6" height="12" rx="2.6"/><path d="M9 20.2h6M12 16.6v3.6M12 7.4v5.2M9.4 10h5.2"/>')
icon("orizon-resize", '<path d="M14 4h6v6M10 20H4v-6M20 4l-7 7M4 20l7-7"/>')
icon("orizon-check", '<path d="M5 12.6 9.6 17 19 7.4"/>')
icon("orizon-chevron-right", '<path d="M9.5 6l6 6-6 6"/>')
icon("orizon-image", '<rect x="3.5" y="5" width="17" height="14" rx="2.8"/><circle cx="9" cy="10" r="1.5"/><path d="M4 17l5-4.6 3.6 3 3-2.6 4.4 3.6"/>')
icon("orizon-folder-open", '<path d="M3.5 7.6A2.6 2.6 0 0 1 6.1 5h3.9l2 2.4h6A2.6 2.6 0 0 1 20.6 10v7.4a2.6 2.6 0 0 1-2.6 2.6H6.1a2.6 2.6 0 0 1-2.6-2.6z"/>')
icon("orizon-play", '<path d="M8 5.2v13.6L19 12z"/>')
icon("orizon-edit", '<path d="M4.5 19.5 5.2 16 16.3 4.9a2.1 2.1 0 0 1 3 3L8.2 18.8z"/><path d="M14.5 6.7l2.8 2.8"/>')
icon("orizon-trash", '<path d="M4.5 7h15M9.5 7V4.8c0-.5.4-.8.8-.8h3.4c.4 0 .8.3.8.8V7M6.5 7l.8 11.6A2 2 0 0 0 9.3 20.5h5.4a2 2 0 0 0 2-1.9L17.5 7M10 11v5.5M14 11v5.5"/>')
icon("orizon-unfolder", '<path d="M4 7.6h16V18a2.4 2.4 0 0 1-2.4 2.4H6.4A2.4 2.4 0 0 1 4 18zM5.4 7.6l1.2-2.9A1.6 1.6 0 0 1 8.1 3.8h7.8a1.6 1.6 0 0 1 1.5.9l1.2 2.9"/><path d="M12 16.6v-5.2M9.8 13.4l2.2-2 2.2 2"/>')
icon("orizon-grid", '<rect x="4" y="4" width="6.6" height="6.6" rx="1.8"/><rect x="13.4" y="4" width="6.6" height="6.6" rx="1.8"/><rect x="4" y="13.4" width="6.6" height="6.6" rx="1.8"/><rect x="13.4" y="13.4" width="6.6" height="6.6" rx="1.8"/>')
icon("orizon-list", '<path d="M9.5 6.5H20M9.5 12H20M9.5 17.5H20M4.5 6.5h.1M4.5 12h.1M4.5 17.5h.1"/>')
icon("orizon-categories", '<rect x="4" y="4" width="16" height="6" rx="2"/><rect x="4" y="14" width="16" height="6" rx="2"/>')

def svg(color, body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" '
            'stroke="%s" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">%s</svg>\n' % (color, body))

THEMES = {
    "ORIZON-Dark":  ("#e6edf3", "ePapirus-Dark,Papirus-Dark,breeze-dark,hicolor"),
    "ORIZON-Light": ("#1f2328", "ePapirus,Papirus,breeze,hicolor"),
}

if __name__ == "__main__":
    # glyphs of the start menu context menus (painted in the theme's text colour by Kirigami.Icon isMask)
    gdir = os.path.join(HERE, "..", "start-common", "icons")
    for n, body in I.items():
        if n.startswith("orizon-"):
            open(os.path.join(gdir, "ctx-" + n[len("orizon-"):] + ".svg"), "w", encoding="utf-8").write(svg("#000000", body))
    for name, (color, inherits) in THEMES.items():
        d = os.path.join(OUT, name, "actions")
        os.makedirs(d, exist_ok=True)
        for f in os.listdir(d):
            os.remove(os.path.join(d, f))
        for n, body in sorted(I.items()):
            open(os.path.join(d, n + ".svg"), "w", encoding="utf-8").write(svg(color, body))
        open(os.path.join(OUT, name, "index.theme"), "w", encoding="utf-8").write(
            "[Icon Theme]\nName=%s\nComment=ORIZON action icons on top of ePapirus (menus, toolbars, buttons)\n"
            "Inherits=%s\nDirectories=actions,places\n\n[actions]\nSize=24\nMinSize=8\nMaxSize=512\nType=Scalable\nContext=Actions\n\n[places]\nSize=64\nMinSize=8\nMaxSize=512\nType=Scalable\nContext=Places\n"
            % (name.replace("-", " "), inherits))
        print(name, len(I), "icons")
