Plasma 5.27 does not ship the QML module org.kde.plasma.private.notifications to other applets (its types exist only while the
stock notifications applet itself is loaded). These are plain-QML stand-ins for the types the ORIZON notification centre uses.
What they leave out: dragging a file out of a notification, file thumbnails, the "other actions" file menu, the total of
running jobs, the global shortcut of "Do not disturb". Everything else (history, popups, buttons, replies) is unaffected.
