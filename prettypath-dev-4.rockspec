package = "prettypath"
version = "dev-4"
rockspec_format = "3.0"
source = {
	url = "git+https://github.com/njhoffman/prettypath",
	-- `make rockspec` writes the release rockspec from this one: the version and its tag
}
description = {
	summary = "Highly configurable path decorator with devicons",
	detailed = [[
   prettypath, CLI program to pipe filepaths through for decoration,
   including devicon output similar to nvim-web-devicons.  Also allows
   optional file scanning for additional tags (like size, date of last access, etc)
   ]],
	homepage = "https://github.com/njhoffman/prettypath",
	license = "MIT",
}
dependencies = {
	-- 5.1 or LuaJIT: what the suite runs under
	"lua >= 5.1, < 5.2",
	"luv >= 1.44.2-0",
}
test_dependencies = {
	"busted >= 2.0.0",
}
test = {
	type = "busted",
}
build = {
	type = "none",
	install = {
		bin = {
			["prettypath"] = "bin/prettypath.lua",
		},
		lua = {
			["prettypath"] = "prettypath.lua",
			["prettypath.cli"] = "prettypath/cli.lua",
			["prettypath.color"] = "prettypath/color.lua",
			["prettypath.devicons"] = "prettypath/devicons.lua",
			["prettypath.format"] = "prettypath/format.lua",
			["prettypath.iconmap"] = "prettypath/iconmap.lua",
			["prettypath.inspect"] = "prettypath/inspect.lua",
			["prettypath.lscolors"] = "prettypath/lscolors.lua",
			["prettypath.opts"] = "prettypath/opts.lua",
			["prettypath.override"] = "prettypath/override.lua",
			["prettypath.switches"] = "prettypath/switches.lua",
			["prettypath.utils"] = "prettypath/utils.lua",
			["prettypath.webicons"] = "prettypath/webicons.lua",
		},
	},
}
