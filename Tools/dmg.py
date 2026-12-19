# Run with dmgbuild from the project root after building the app and background.
format = "UDZO"
files = ["build/ImageCombobulator.app"]
symlinks = {"Applications": "/Applications"}
background = "build/Installer.png"
window_rect = ((160, 140), (660, 410))
icon_locations = {"ImageCombobulator.app": (162, 174), "Applications": (498, 174)}
icon_size = 100
text_size = 13
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
