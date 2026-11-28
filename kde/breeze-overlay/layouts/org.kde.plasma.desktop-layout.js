var plasma = getApiVersion(1);

var layout = plasma.desktopById("org.kde.desktopcontainment");

// ORIZON wallpaper: applying a theme together with "Desktop and window layout" puts OUR wallpaper on every desktop
try {
    var orizonDesktops = desktops();
    for (var d = 0; d < orizonDesktops.length; d++) {
        orizonDesktops[d].wallpaperPlugin = "org.kde.image";
        orizonDesktops[d].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
        orizonDesktops[d].writeConfig("Image", "file:///usr/share/backgrounds/orizon/orizon-default.png");
    }
} catch (e) { }

// ORIZON panel — built once for the primary screen and once for every
// additional monitor, so each screen gets the same taskbar by default.
function orizonPanel(screenIndex) {
    var panel = new Panel;
    if (screenIndex > 0) {
        panel.screen = screenIndex;
    }
    panel.height = 44;
    panel.location = "bottom";
    panel.alignment = "center";
    panel.hiding = "none";
    panel.floating = 1;


    // Start menu: ORIZON Start, in the style of Windows 10 (the Windows key opens it)
    var orizonStart = panel.addWidget("com.orizon.startmenu");
    orizonStart.globalShortcut = "Alt+F1";      // with a shortcut set, the Windows key opens the menu

    // ORIZON search: next to Start, like in Windows
    var orizonSearch = panel.addWidget("com.orizon.search");
    orizonSearch.globalShortcut = "Meta+S";      // Win+S opens the ORIZON search window

    // Task manager
    var tasks = panel.addWidget("org.kde.plasma.icontasks");
    tasks.currentConfigGroup = ["Configuration", "General"];
    tasks.writeConfig("showOnlyCurrentDesktop", true);
    tasks.writeConfig("groupingStrategy", 1);

    panel.addWidget("org.kde.plasma.marginsseparator");

    // ORIZON weather (right side, just before the system tray)
    panel.addWidget("com.orizon.weather");

    // ORIZON app tray: chevron + popup with background applications, pin to panel and back
    panel.addWidget("com.orizon.apptray");

    // ORIZON system icons: language, Bluetooth, network, sound (left of the clock, like Windows)
    panel.addWidget("com.orizon.language");   // input language: its own widget, before the system tray
    panel.addWidget("com.orizon.tray");

    // ORIZON clock (two-line, calendar flyout)
    panel.addWidget("com.orizon.clock");

    // ORIZON notifications: the bell, right after the clock (like Windows)
    panel.addWidget("com.orizon.notifications");

    // ORIZON Show Desktop strip (far edge)
    panel.addWidget("com.orizon.showdesktop");
}

// Main panel (primary screen)
orizonPanel(0);

// Same panel on every other connected monitor
if (typeof screenCount !== "undefined") {
    for (var s = 1; s < screenCount; s++) {
        orizonPanel(s);
    }
}
