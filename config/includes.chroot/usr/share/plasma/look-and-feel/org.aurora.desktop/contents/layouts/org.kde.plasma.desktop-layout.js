// Aurora OS default Plasma layout: one bottom taskbar with the Start button
// and pinned apps centred between two flexible spacers, system tray, clock
// and "show desktop" on the right. Used by Plasma for brand-new profiles and
// by `plasma-apply-lookandfeel --resetLayout`.

var WALLPAPER = "file:///usr/share/wallpapers/Aurora/";

var PINNED = [
    "applications:aurora-search.desktop",
    "applications:aurora-taskview.desktop",
    "applications:org.kde.dolphin.desktop",
    "applications:firefox-esr.desktop",
    "applications:systemsettings.desktop",
    "applications:org.kde.konsole.desktop"
];

var START_PINS = [
    "applications:firefox-esr.desktop",
    "applications:org.kde.dolphin.desktop",
    "applications:systemsettings.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:org.kde.kate.desktop",
    "applications:libreoffice-writer.desktop",
    "applications:libreoffice-calc.desktop",
    "applications:libreoffice-impress.desktop",
    "applications:vlc.desktop",
    "applications:org.kde.gwenview.desktop",
    "applications:org.kde.kcalc.desktop",
    "applications:org.kde.discover.desktop",
    "applications:org.kde.okular.desktop",
    "applications:org.kde.ark.desktop",
    "applications:org.kde.plasma-systemmonitor.desktop",
    "applications:org.kde.spectacle.desktop"
];

// Desktop wallpaper on every screen
var ds = desktops();
for (var i = 0; i < ds.length; ++i) {
    ds[i].wallpaperPlugin = "org.kde.image";
    ds[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    ds[i].writeConfig("Image", WALLPAPER);
}

// Remove any existing panels so the layout is reproducible
var old = panels();
for (var j = 0; j < old.length; ++j) {
    old[j].remove();
}

var panel = new Panel;
panel.location = "bottom";
panel.height = 2 * Math.ceil(gridUnit * 2.4 / 2);   // ~48 px at 100 % scale
try { panel.floating = false; } catch (e) {}
try { panel.hiding = "none"; } catch (e) {}

panel.addWidget("org.kde.plasma.panelspacer");

var kickoff = panel.addWidget("org.kde.plasma.kickoff");
kickoff.currentConfigGroup = ["General"];
kickoff.writeConfig("icon", "aurora-start");
kickoff.writeConfig("favoritesDisplay", 0);          // pinned apps as a grid
kickoff.writeConfig("applicationsDisplay", 1);       // "All apps" as a list
kickoff.writeConfig("showActionButtonCaptions", false);
kickoff.writeConfig("switchCategoryOnHover", true);
kickoff.writeConfig("systemFavorites", "lock-screen,logout,suspend,reboot,shutdown");
kickoff.writeConfig("favorites", START_PINS);
kickoff.writeConfig("favoritesPortedToKAstats", false);

var tasks = panel.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", PINNED);
tasks.writeConfig("showOnlyCurrentDesktop", false);
tasks.writeConfig("indicateAudioStreams", true);
tasks.writeConfig("iconSpacing", 1);

panel.addWidget("org.kde.plasma.panelspacer");

panel.addWidget("org.kde.plasma.systemtray");

var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateDisplayFormat", 2);           // date below the time
clock.writeConfig("dateFormat", "shortDate");

panel.addWidget("org.kde.plasma.showdesktop");
