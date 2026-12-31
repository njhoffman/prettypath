-- busted's helper (.busted): the CLI the specs start must not read the user's own icons
-- (~/.config/prettypath/icons)
require("luv").os_setenv("XDG_CONFIG_HOME", "/nonexistent")
