-- The switches of the command line: what prettypath/cli.lua describes them with (help, man page, completions)
-- and prettypath/opts.lua checks arguments against.
--
-- name: long switch; short: short alias; arg: the value placeholder (nil: a flag without a value); values:
-- fixed choices to complete, value_summaries their one-line descriptions; default: shown last in the help;
-- complete: "dir", "format" or "colors", what the completions offer for the value; topic: the help topic its
-- values preview; desc: the help text (wrapped to the width)
--stylua: ignore
return {
	{ name = "help", short = "h", desc = "Show this help, or a command's with prettypath COMMAND --help" },
	{ name = "version", short = "v", desc = "Print prettypath X.Y.Z and exit" },
	{ name = "format", arg = "FORMAT", complete = "format", topic = "format",
		default = "%path% %icon% %dir%%name%",
		desc = "The output format: tokens such as %icon% and %name% in any text (prettypath help format)" },
	{ name = "stat_file", arg = "MODE", values = { "auto", "true", "false" }, default = "auto", topic = "stat_file",
		value_summaries = {
			auto = "Stat only when the format has a size, mode, owner, target or time token",
			["true"] = "Stat every path: dims missing files, finds directories without a /",
			["false"] = "Never stat: metadata tokens print -",
		},
		desc = "Stat each file: auto only when the format has a size, mode, owner, target or time token; true "
			.. "always, which also dims missing files and gives directories the folder icon without a trailing /" },
	{ name = "output_stats", arg = "BOOL", values = { "true", "false" }, default = "false", topic = "output_stats",
		value_summaries = {
			["true"] = "Print the report to stderr when done",
			["false"] = "No report",
		},
		desc = "Print counts of missing paths and paths without an icon, and the time per path, to stderr when "
			.. "done; bare, it means true" },
	{ name = "base", arg = "DIR", complete = "dir",
		desc = "Show directories under DIR relative to it in %dir% (%path% stays as given); a relative DIR is "
			.. "taken from the working directory" },
	{ name = "dirs", desc = "Treat every path as a directory, for lists without a trailing / (zoxide's)" },
	{ name = "field", arg = "N",
		desc = "Decorate only field N of each line (1 is the first, -1 the last) and pass the other fields "
			.. "through; a line without field N is printed unchanged" },
	{ name = "delimiter", arg = "D", default = "tab",
		desc = "The field separator for --field, taken literally; \\t as typed is a tab" },
	{ name = "line-buffered",
		desc = "Flush after every record; without it, the rows of what has been read so far go out together" },
	{ name = "time_format", arg = "FORMAT", default = "%x %X, the locale's date and time",
		desc = "The strftime format of %access%, %mod% and %create%; %F %R gives 2026-11-10 17:45" },
	{ name = "null", short = "0",
		desc = "Records are separated by NUL, in and out (fd -0, find -print0, fzf --read0), for names with "
			.. "newlines" },
	{ name = "color", arg = "MODE", values = { "always", "never", "auto", "256" }, topic = "color",
		default = "always, or never with NO_COLOR",
		value_summaries = {
			always = "Color every line, into a pipe too",
			never = "No color escapes; icons are still printed",
			auto = "Color only when stdout is a terminal",
			["256"] = "xterm-256 colors, for terminals without truecolor",
		},
		desc = "Color the output: always, never, auto (only when stdout is a terminal) or 256 (xterm-256 colors "
			.. "for terminals without truecolor); icons are printed either way" },
	{ name = "colors", arg = "SPEC", complete = "colors", topic = "colors",
		desc = "Change colors: NAME:#RRGGBB or NAME:none, comma-separated (name:#a9b665,dir:none), over "
			.. "$PRETTYPATH_COLORS; names: dir, name, icon, folder, missing, score, date, size; name:ls takes the "
			.. "name's color from LS_COLORS" },
	{ name = "theme", arg = "THEME", values = { "dark", "light" }, default = "dark, or $PRETTYPATH_THEME", topic = "theme",
		value_summaries = {
			dark = "Colors for a dark background",
			light = "Darker text and icon colors, for a light background",
		},
		desc = "The terminal's background the colors are for; --colors wins over it" },
}
