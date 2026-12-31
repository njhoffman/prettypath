-- Command-line interface spec: the switches, commands, format tokens and help topics that --help, the help
-- pages, the man page, README.md's usage block and the zsh, bash and fish completions are all built from, so
-- they cannot drift apart (help-format v1). No dependencies: bin/prettypath.lua loads it before anything else,
-- and help never reads options, the environment's colors or any file.
local M = {}

M.name = "prettypath"
M.summary = "Decorate file paths with devicons and colors"
-- bin/prettypath.lua sets it (the man page's header)
M.version = nil

M.shells = { "bash", "zsh", "fish" }
M.shell_summaries = {
	bash = "The bash script, for ~/.local/share/bash-completion/completions",
	zsh = "The zsh script, an autoloaded _prettypath for a directory in $fpath",
	fish = "The fish script, for ~/.config/fish/completions",
}

-- name: long switch; short: short alias; arg: the value placeholder (nil: a flag without a value); values:
-- fixed choices to complete, value_summaries their one-line descriptions; default: shown last in the help;
-- complete: "dir", "format" or "colors", what the completions offer for the value; topic: the help topic its
-- values preview; desc: the help text (wrapped to the width)
--stylua: ignore
M.options = {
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
		desc = "Flush after every record, so a consumer on a slow source shows rows as they come" },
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
			.. "$PRETTYPATH_COLORS; names: dir, name, missing, score, date, size" },
}

-- the names --colors takes, with what each colors and its default
--stylua: ignore
M.color_names = {
	{ "dir", "The directory part, %dir% (default: #556789)" },
	{ "name", "The file name, %name% (default: #4489bb)" },
	{ "missing", "A path that does not exist, with a stat (default: #334455)" },
	{ "score", "%score% (default: #8864fc)" },
	{ "date", "The times, %mode% and %owner% (default: #556789)" },
	{ "size", "%size% (default: #957769)" },
}

-- format tokens: name, summary, description, and an example's format and explanation; stat tokens make
-- prettypath stat each file (prettypath.utils.stat_tokens)
--stylua: ignore
M.tokens = {
	{ "path", "The path as given, a trailing / removed",
		"The path exactly as read, byte for byte, but for a trailing / and the CR of a CRLF list: the column a "
			.. "consumer keeps to know which path a row stands for.",
		"%path%\\t%icon% %name%", "A tab-separated path and display, for fzf --with-nth=2 --accept-nth=1" },
	{ "icon", "The file type's icon, colored, with its trailing space",
		"The Nerd Font icon of the file's name or extension (a folder for a directory, by its name for .git, "
			.. "src, docs and others), in its color, with a space after it.",
		"%icon%%name%", "The icon and the file name" },
	{ "dir", "The directory part, colored; ~ under $HOME, relative under --base",
		"The directory part of the path with its trailing /, in the dir color. Under $HOME it starts with ~, "
			.. "under --base it is relative to the base. Control characters print as ?.",
		"%icon% %dir%%name%", "The whole path, the directory dimmed" },
	{ "name", "The file name, colored",
		"The last part of the path, in the name color (dimmed when a stat finds it missing). Control "
			.. "characters print as ?.",
		"%icon% %name%", "Only the name, with its icon" },
	{ "ext", "The file name's extension, empty for dotfiles and directories",
		"The text after the last dot of the file name (lua for init.lua); a dotfile, a name without a dot and a "
			.. "directory have none.",
		"%ext:6% %name%", "The extension in a column, then the name" },
	{ "stem", "The file name without its extension",
		"The file name up to its last dot (init for init.lua); the whole name when it has no extension.",
		"%icon% %stem%", "Names without their extensions" },
	{ "score", "A number read from the start of the line, for ranked lists",
		"A number before the path (12.5 /path): read before an absolute path always, before a relative one when "
			.. "the format shows %score%.",
		"%score:5% %icon% %name%", "The score in a column, for a ranked list" },
	{ "size", "The file size, human-readable; - for a directory",
		"The size in the size color (4.2 KB); - for a directory.", "%size:8% %icon% %name%",
		"Sizes at the right of an 8-column field" },
	{ "mode", "Type and permissions, as ls -l shows them",
		"The file type and permission bits as ls -l prints them (-rw-r--r--, drwxr-xr-x), a "
			.. "symlink's own (lrwxrwxrwx), in the date color.",
		"%mode% %icon% %name%", "Permissions before each name" },
	{ "owner", "The owner's user name",
		"The user name of the file's owner (its number when it has no name), in the date color.",
		"%owner:-10% %icon% %name%", "Owners in a column" },
	{ "target", "A symlink's target; empty for other files",
		"Where a symlink points, as stored in the link; empty for anything but a symlink.",
		"%icon% %name% %target%", "Links with their targets" },
	{ "access", "The last access time (--time_format)",
		"The time of the last access, in --time_format (the locale's date and time by default), in the date color.",
		"%access% %icon% %name%", "When each file was last read" },
	{ "mod", "The last modification time (--time_format)",
		"The time of the last change to the contents, in --time_format, in the date color.",
		"%mod% %icon% %name%", "When each file last changed" },
	{ "create", "The creation time (--time_format)",
		"The time the file was created (its change time where the filesystem keeps no creation time), in "
			.. "--time_format, in the date color.",
		"%create% %icon% %name%", "When each file was created" },
	{ "access_ago", "The last access, relative (3h ago)",
		"How long ago the file was last read: now (under 45 seconds), 3m, 2h, 5d, 3w, 4mo or 2y ago; "
			.. "in 2d for a time in the future.",
		"%access_ago:8% %icon% %name%", "How long since each file was read" },
	{ "mod_ago", "The last modification, relative (3h ago)",
		"How long ago the contents last changed: now (under 45 seconds), 3m, 2h, 5d, 3w, 4mo or 2y ago.",
		"%mod_ago:8% %icon% %name%", "How long since each file changed" },
	{ "create_ago", "The creation time, relative (3h ago)",
		"How long ago the file was created: now (under 45 seconds), 3m, 2h, 5d, 3w, 4mo or 2y ago.",
		"%create_ago:8% %icon% %name%", "The age of each file" },
}

-- the tokens that stat each file (kept equal to prettypath.utils.stat_tokens by a spec)
M.stat_tokens = {
	size = true,
	mode = true,
	owner = true,
	target = true,
	access = true,
	mod = true,
	create = true,
	access_ago = true,
	mod_ago = true,
	create_ago = true,
}

local INPUT = " < <(fd --type f)"

-- commands: name, summary, usage, description paragraphs, arguments rows, examples, see also
--stylua: ignore
M.commands = {
	{
		name = "completion",
		summary = "Print the zsh, bash or fish completion script",
		usage = { "prettypath completion SHELL" },
		description = {
			"The script completes the commands, every switch with its description, the values of --color, "
				.. "--stat_file, --output_stats and --colors, format tokens after a % in --format, directories "
				.. "for --base, and the topics of prettypath help. make install puts the zsh and bash scripts in "
				.. "~/.local/share.",
		},
		arguments = function()
			local rows = {}
			for _, s in ipairs(M.shells) do
				rows[#rows + 1] = { s, M.shell_summaries[s] }
			end
			return rows
		end,
		examples = {
			{ "prettypath completion zsh > ~/.local/share/zsh/site-functions/_prettypath",
				"Install the zsh completion (then compinit, or a new shell)" },
			{ "prettypath completion bash > ~/.local/share/bash-completion/completions/prettypath",
				"Install the bash completion, loaded on first use" },
		},
		see_also = "prettypath manpage, prettypath help",
	},
	{
		name = "manpage",
		summary = "Print the man page (roff)",
		usage = { "prettypath manpage" },
		description = {
			"The manual page in roff, built from the same spec as the help. make install writes it to "
				.. "~/.local/share/man/man1/prettypath.1.",
		},
		examples = {
			{ "prettypath manpage > ~/.local/share/man/man1/prettypath.1", "Install the man page for man prettypath" },
			{ "prettypath manpage | man -l -", "Read it without installing it" },
		},
		see_also = "prettypath completion",
	},
	{
		name = "help",
		summary = "Show the help of a command, a format token or a topic",
		usage = { "prettypath help [COMMAND | TOPIC]" },
		description = {
			"Without an argument, the same as prettypath --help; with a command, the same as prettypath "
				.. "COMMAND --help. A topic is a format token (%size%, or size) or a switch's values. An unknown "
				.. "one exits 2.",
		},
		arguments = function()
			local rows = {}
			for _, c in ipairs(M.commands) do
				rows[#rows + 1] = { c.name, c.summary }
			end
			for _, t in ipairs(M.topics) do
				rows[#rows + 1] = { t.name, t.summary }
			end
			rows[#rows + 1] = { "%TOKEN%", "A format token: %path%, %icon%, %size%, ... (prettypath help format)" }
			return rows
		end,
		examples = {
			{ "prettypath help format", "The tokens and widths of --format" },
			{ "prettypath help %mod_ago%", "What %mod_ago% prints" },
			{ "prettypath help completion", "The same as prettypath completion --help" },
		},
		see_also = "prettypath --help",
	},
}

local function value_rows(o)
	local rows = {}
	for _, v in ipairs(o.values) do
		rows[#rows + 1] = { v, o.value_summaries[v] }
	end
	return rows
end

local function option(name)
	for _, o in ipairs(M.options) do
		if o.name == name then
			return o
		end
	end
end

-- topics other than tokens: a switch's values
--stylua: ignore
M.topics = {
	{
		name = "format",
		summary = "The --format string: tokens, widths and plain text",
		usage = { "prettypath --format=FORMAT", "prettypath --format='%TOKEN:WIDTH%'" },
		description = {
			"Each path prints through FORMAT: its tokens (prettypath --help lists them, prettypath help "
				.. "%TOKEN% shows one) are replaced, and any other text, % included, is printed as it is. The "
				.. "default is %path% %icon% %dir%%name%.",
			"A width pads a token to that many columns, its text at the right (%size:8%) or the left "
				.. "(%name:-30%); longer text is kept whole. The tokens from %size% on make prettypath stat each "
				.. "file (--stat_file=auto), and print - for a missing file or with --stat_file=false.",
		},
		examples = {
			{ "prettypath --format='%icon% %dir%%name%'" .. INPUT, "Icons and colored names, no path column" },
			{ "prettypath --format='%size:8% %mod_ago:8% %icon% %name%'" .. INPUT,
				"Sizes and ages in columns before each name" },
			{ "prettypath --format=$'%path%\\t%icon% %name%'" .. INPUT, "A path column for fzf, then the display" },
		},
		see_also = "prettypath help %TOKEN%, prettypath help stat_file",
	},
	{
		name = "color",
		summary = "The --color modes: always, never, auto and 256",
		usage = { "prettypath --color=MODE" },
		description = {
			"Whether and how prettypath colors its output. The default is always, since its output usually goes "
				.. "into a pipe (fzf --ansi); NO_COLOR makes it never, and an explicit --color wins over NO_COLOR. "
				.. "Icons are printed in every mode.",
		},
		arguments = function()
			return value_rows(option("color"))
		end,
		examples = {
			{ "prettypath --color=never --format='%icon% %name%'" .. INPUT, "Icons without color escapes" },
			{ "prettypath --color=256" .. INPUT, "xterm-256 colors, for a terminal without truecolor" },
		},
		see_also = "prettypath help colors",
	},
	{
		name = "colors",
		summary = "The --colors names and their color values",
		usage = { "prettypath --colors=NAME:#RRGGBB,NAME:none" },
		description = {
			"Changes the colors of parts of a line: NAME:#RRGGBB sets one, NAME:none prints that part plain. "
				.. "$PRETTYPATH_COLORS takes the same list (a bad one is only a warning), and --colors wins over "
				.. "it. Icons keep their own colors.",
		},
		arguments = function()
			local rows = {}
			for _, c in ipairs(M.color_names) do
				rows[#rows + 1] = { c[1], c[2] }
			end
			return rows
		end,
		examples = {
			{ "prettypath --colors=name:#a9b665,dir:none" .. INPUT, "Green names and plain directories" },
			{ "prettypath --colors=size:#d8a657 --format='%size:8% %icon% %name%'" .. INPUT, "Sizes in yellow" },
		},
		see_also = "prettypath help color",
	},
	{
		name = "stat_file",
		summary = "When prettypath stats each file: auto, true or false",
		usage = { "prettypath --stat_file=MODE" },
		description = {
			"A stat costs about three times the rest of a path's formatting, so by default prettypath stats a "
				.. "file only when the format needs it. A stat also dims missing files, gives a broken symlink "
				.. "its icon and finds directories in lists that do not end them with /.",
		},
		arguments = function()
			return value_rows(option("stat_file"))
		end,
		examples = {
			{ "prettypath --stat_file=true --format='%icon% %name%'" .. INPUT, "Dim the names of missing files" },
			{ "prettypath --stat_file=false --format='%size% %name%'" .. INPUT, "No stat: every size prints -" },
		},
		see_also = "prettypath help format",
	},
	{
		name = "output_stats",
		summary = "The report --output_stats prints to stderr",
		usage = { "prettypath --output_stats[=BOOL]" },
		description = {
			"When the input ends, prettypath prints the paths it found no icon for, then the counts of missing "
				.. "paths, of paths without an icon and of all paths, the share with an icon and the time per "
				.. "path. It goes to stderr, so the paths on stdout stay clean.",
		},
		arguments = function()
			return value_rows(option("output_stats"))
		end,
		examples = {
			{ "prettypath --output_stats" .. INPUT .. " > /dev/null", "Which files under here have no icon" },
			{ "prettypath --output_stats --format='%icon%'" .. INPUT .. " > /dev/null",
				"The same, with the time per path for a short format" },
		},
		see_also = "prettypath help format",
	},
}

--stylua: ignore
M.environment = {
	{ "NO_COLOR", "No colors, unless --color says otherwise" },
	{ "PRETTYPATH_COLORS", "Colors, as --colors takes them; --colors wins over it" },
	{ "PRETTYPATH_LUA", "The interpreter the make install launcher runs (default: luajit when installed)" },
	{ "HOME", "Paths under it show ~ in %dir%" },
	{ "CLICOLOR_FORCE", "Color the help when it goes into a pipe" },
	{ "FZF_PREVIEW_COLUMNS", "The help's width, then COLUMNS, then the terminal's (at most 100)" },
}

--stylua: ignore
M.examples = {
	{ "prettypath --format='%icon% %dir%%name%'" .. INPUT, "The files under here with icons and colored names" },
	{ "prettypath --format='%size:8% %mod_ago:8% %icon% %name%'" .. INPUT, "Sizes and ages in columns" },
	{ "prettypath --dirs --format='%icon% %dir%%name%' < <(zoxide query -l)",
		"zoxide's directories, which have no trailing /" },
	{ "prettypath --field=2 <<< $'12\\t/etc/hosts'", "Decorate the path of a tabbed line, keeping its score" },
	{ "prettypath --base=\"$PWD\" --format='%icon% %dir%%name%' < <(fd . \"$PWD\")",
		"Absolute paths shown relative to the current directory" },
}

M.description = {
	"prettypath reads paths on stdin, one per line (NUL-separated with -0), and prints each through the format: "
		.. "an icon, a dimmed directory and a colored name, ready for fzf --ansi. Each input line gives exactly one "
		.. "output line; a line that cannot be formatted is printed unchanged. Paths go on stdin, never on the "
		.. "command line.",
	"--version prints prettypath X.Y.Z (semantic versioning); callers compare it to check for a feature. A bad "
		.. "switch or value exits 2 before any input is read.",
}

-- ---------------------------------------------------------------------------------------------------------
-- Help pages

local function find(list, name)
	for _, item in ipairs(list) do
		if item.name == name then
			return item
		end
	end
end

M.command = function(name)
	return find(M.commands, name)
end

-- a token by its name, with or without the %s
local function token(name)
	local bare = name:match("^%%([%w_]+)%%$") or name
	for _, t in ipairs(M.tokens) do
		if t[1] == bare then
			return t
		end
	end
end

M.token = token

local function switch_left(o)
	return (o.short and ("-" .. o.short .. ", ") or "") .. "--" .. o.name .. (o.arg and ("=" .. o.arg) or "")
end

M.switch_left = switch_left

-- the parenthesized end of a switch's entry: allowed values and the default
local function switch_tail(o)
	if o.values then
		return "(" .. table.concat(o.values, ", ") .. (o.default and ("; default: " .. o.default) or "") .. ")"
	elseif o.default then
		return "(default: " .. o.default .. ")"
	end
end

M.switch_tail = switch_tail

local function token_rows()
	local rows = {}
	for _, t in ipairs(M.tokens) do
		rows[#rows + 1] = { "%" .. t[1] .. "%", t[2] }
	end
	return rows
end

-- pages are tables: title, summary, sections ({ heading, lines | paragraphs | rows (+ after) | examples }),
-- footer
local function main_page()
	local switches = {}
	for _, o in ipairs(M.options) do
		switches[#switches + 1] = { switch_left(o), o.desc, switch_tail(o) }
	end
	local commands = {}
	for _, c in ipairs(M.commands) do
		commands[#commands + 1] = { c.name, c.summary }
	end
	return {
		title = M.name,
		summary = M.summary,
		sections = {
			{ "Usage", lines = { "prettypath [switches]", "prettypath COMMAND [ARGUMENT]" } },
			{ "Description", paragraphs = M.description },
			{ "Commands", rows = commands },
			{
				"Format tokens",
				rows = token_rows(),
				after = {
					"A width pads a token: %size:8% at the right, %name:-30% at the left. The tokens from %size% on "
						.. "stat each file. prettypath help %TOKEN% for one, prettypath help format for the rest.",
				},
			},
			{ "Switches", rows = switches },
			{ "Environment", rows = M.environment, literal = true },
			{ "Examples", examples = M.examples },
		},
		footer = "Run prettypath COMMAND --help, or prettypath help TOPIC, for details.",
	}
end

local function command_page(c)
	local sections = {
		{ "Usage", lines = c.usage },
		{ "Description", paragraphs = c.description },
	}
	if c.arguments then
		sections[#sections + 1] = { "Arguments", rows = c.arguments() }
	end
	sections[#sections + 1] = { "Examples", examples = c.examples }
	if c.see_also then
		sections[#sections + 1] = { "See also", paragraphs = { c.see_also } }
	end
	return { title = M.name .. " " .. c.name, summary = c.summary, sections = sections }
end

local function token_page(t)
	local name = "%" .. t[1] .. "%"
	local text = t[3]
		.. " A width pads it: %"
		.. t[1]
		.. ":12% at the right of 12 columns, %"
		.. t[1]
		.. ":-12% at the left."
	if M.stat_tokens[t[1]] then
		text = text
			.. " It makes prettypath stat each file (--stat_file=auto); a missing file, or --stat_file=false, "
			.. "prints -."
	end
	return {
		title = M.name .. " " .. name,
		summary = t[2],
		sections = {
			{ "Usage", lines = { "prettypath --format='" .. name .. "'", "prettypath --format='%" .. t[1] .. ":WIDTH%'" } },
			{ "Description", paragraphs = { text } },
			{
				"Examples",
				examples = {
					{ "prettypath --format='" .. t[4] .. "'" .. INPUT, t[5] },
					{ "prettypath help format", "The other tokens, widths and plain text" },
				},
			},
			{ "See also", paragraphs = { "prettypath help format, prettypath --help (Format tokens)" } },
		},
	}
end

-- the page for a command, topic or token name (nil for the main page), or nil when there is none
function M.page(name)
	if name == nil or name == "" then
		return main_page()
	end
	local c = find(M.commands, name)
	if c then
		return command_page(c)
	end
	local t = find(M.topics, name)
	if t then
		return command_page(t)
	end
	local tok = token(name)
	if tok then
		return token_page(tok)
	end
end

-- ---------------------------------------------------------------------------------------------------------
-- Rendering

local SGR = {
	bold = { "\27[1m", "\27[22m" },
	accent = { "\27[38;2;85;187;221m", "\27[39m" },
	dim = { "\27[2m", "\27[22m" },
}

local function paint(text, style, color)
	if not color or style == nil or text == "" then
		return text
	end
	return SGR[style][1] .. text .. SGR[style][2]
end

-- a left cell: placeholders (UPPERCASE words) dim, the rest in the accent color; a literal one (environment
-- variables) all accent
local function paint_left(text, color, literal)
	if not color or literal then
		return paint(text, "accent", color)
	end
	local out, pos = {}, 1
	while true do
		local s, e = text:find("%f[%w]%u[%u_]*%f[^%w_]", pos)
		if s == nil then
			break
		end
		out[#out + 1] = paint(text:sub(pos, s - 1), "accent", true)
		out[#out + 1] = paint(text:sub(s, e), "dim", true)
		pos = e + 1
	end
	out[#out + 1] = paint(text:sub(pos), "accent", true)
	return table.concat(out)
end

local function add_words(into, text, style)
	for w in text:gmatch("%S+") do
		into[#into + 1] = { w, style }
	end
	return into
end

-- words into lines of at most width columns (a longer word gets a line of its own)
local function wrap(words, width)
	local lines, line, len = {}, {}, 0
	for _, w in ipairs(words) do
		local n = #w[1]
		if len > 0 and len + 1 + n > width then
			lines[#lines + 1] = line
			line, len = {}, 0
		end
		line[#line + 1] = w
		len = len + (len > 0 and 1 or 0) + n
	end
	if #line > 0 then
		lines[#lines + 1] = line
	end
	return lines
end

-- a wrapped line's words, each run of one style painted once
local function join(line, color)
	local out, run, style = {}, {}, nil
	local function flush()
		if #run > 0 then
			out[#out + 1] = paint(table.concat(run, " "), style, color)
		end
		run = {}
	end
	for _, w in ipairs(line) do
		if w[2] ~= style then
			flush()
			style = w[2]
		end
		run[#run + 1] = w[1]
	end
	flush()
	return table.concat(out, " ")
end

local function render(page, width, color)
	local out = {}
	local function add(s)
		out[#out + 1] = s
	end
	local function paragraph(text, indent)
		for _, l in ipairs(wrap(add_words({}, text), width - indent)) do
			add(string.rep(" ", indent) .. join(l, color))
		end
	end
	add(paint(page.title, "bold", color) .. " - " .. page.summary)
	for _, sec in ipairs(page.sections) do
		add("")
		add(paint(sec[1] .. ":", "bold", color))
		for _, l in ipairs(sec.lines or {}) do
			add("  " .. l)
		end
		for i, p in ipairs(sec.paragraphs or {}) do
			if i > 1 then
				add("")
			end
			paragraph(p, 2)
		end
		if sec.rows then
			local col = 0
			for _, r in ipairs(sec.rows) do
				col = math.max(col, #r[1])
			end
			col = col + 2
			for _, r in ipairs(sec.rows) do
				local words = add_words({}, r[2])
				if r[3] then
					add_words(words, r[3], "dim")
				end
				for i, l in ipairs(wrap(words, math.max(width - 2 - col, 20))) do
					local left = i == 1 and r[1] or ""
					add("  " .. paint_left(left, color, sec.literal) .. string.rep(" ", col - #left) .. join(l, color))
				end
			end
			for _, p in ipairs(sec.after or {}) do
				paragraph(p, 2)
			end
		end
		for _, ex in ipairs(sec.examples or {}) do
			add("  " .. paint(ex[1], "accent", color))
			paragraph(ex[2], 6)
		end
	end
	if page.footer then
		add("")
		paragraph(page.footer, 0)
	end
	return table.concat(out, "\n") .. "\n"
end

-- the help's width and color from the environment: FZF_PREVIEW_COLUMNS, COLUMNS, the terminal's, at most
-- 100 (80 when none is known); color when stdout is a terminal or CLICOLOR_FORCE=1, never with NO_COLOR.
-- getenv, is_tty and tty_width are for the specs.
function M.terminal(getenv, is_tty, tty_width)
	getenv = getenv or os.getenv
	if is_tty == nil then
		local ok, uv = pcall(require, "luv")
		is_tty = ok and uv.guess_handle(1) == "tty"
	end
	local width
	for _, v in ipairs({ "FZF_PREVIEW_COLUMNS", "COLUMNS" }) do
		local n = tonumber(getenv(v) or "")
		if n and n > 0 then
			width = math.floor(n)
			break
		end
	end
	if width == nil and is_tty then
		if tty_width == nil then
			local p = io.popen("stty size < /dev/tty 2> /dev/null")
			if p then
				tty_width = tonumber((p:read("*a") or ""):match("%d+%s+(%d+)"))
				p:close()
			end
		end
		width = tty_width
	end
	width = math.min(width or 80, 100)
	local no_color = getenv("NO_COLOR")
	local color
	if no_color ~= nil and no_color ~= "" then
		color = false
	else
		color = getenv("CLICOLOR_FORCE") == "1" or is_tty == true
	end
	return width, color
end

-- the help text of a command, topic or token (nil: the main help), or nil and an error. o.width and o.color
-- default to M.terminal()'s.
function M.help(name, o)
	o = o or {}
	local page = M.page(name)
	if page == nil then
		return nil, "unknown command or topic '" .. tostring(name) .. "' (see prettypath help)"
	end
	local width, color = o.width, o.color
	if width == nil or color == nil then
		local w, c = M.terminal()
		width = width or w
		if color == nil then
			color = c
		end
	end
	return render(page, width, color)
end

-- ---------------------------------------------------------------------------------------------------------
-- Man page

local function roff(text)
	text = text:gsub("\\", "\\e"):gsub("%-", "\\-")
	return (text:gsub("^([.'])", "\\&%1"))
end

local function man_rows(out, rows)
	for _, r in ipairs(rows) do
		out[#out + 1] = ".TP"
		out[#out + 1] = "\\fB" .. roff(r[1]) .. "\\fR"
		out[#out + 1] = roff(r[2] .. (r[3] and (" " .. r[3]) or ""))
	end
end

local function man_examples(out, examples)
	for _, ex in ipairs(examples) do
		out[#out + 1] = ".TP"
		out[#out + 1] = "\\fB" .. roff(ex[1]) .. "\\fR"
		out[#out + 1] = roff(ex[2])
	end
end

-- a command's or topic's page under its .SS heading
local function man_subpage(out, page)
	for _, sec in ipairs(page.sections) do
		if sec.lines then
			out[#out + 1] = ".PP"
			out[#out + 1] = ".nf"
			for _, l in ipairs(sec.lines) do
				out[#out + 1] = roff(l)
			end
			out[#out + 1] = ".fi"
		else
			out[#out + 1] = ".PP"
			out[#out + 1] = "\\fI" .. roff(sec[1]) .. ":\\fR"
		end
		for _, p in ipairs(sec.paragraphs or {}) do
			out[#out + 1] = ".PP"
			out[#out + 1] = roff(p)
		end
		if sec.rows then
			man_rows(out, sec.rows)
		end
		if sec.examples then
			man_examples(out, sec.examples)
		end
	end
end

function M.manpage()
	local main = main_page()
	local out = {
		('.TH PRETTYPATH 1 "" "prettypath %s" "User Commands"'):format(M.version or ""),
		".SH NAME",
		"prettypath \\- " .. roff(M.summary),
		".SH SYNOPSIS",
		".nf",
	}
	for _, l in ipairs(main.sections[1].lines) do
		out[#out + 1] = roff(l)
	end
	for _, c in ipairs(M.commands) do
		out[#out + 1] = roff(c.usage[1])
	end
	out[#out + 1] = ".fi"
	out[#out + 1] = ".SH DESCRIPTION"
	for i, p in ipairs(M.description) do
		if i > 1 then
			out[#out + 1] = ".PP"
		end
		out[#out + 1] = roff(p)
	end
	out[#out + 1] = ".SH COMMANDS"
	for _, c in ipairs(M.commands) do
		out[#out + 1] = ".SS " .. c.name
		out[#out + 1] = roff(c.summary) .. "."
		man_subpage(out, command_page(c))
	end
	out[#out + 1] = ".SH FORMAT TOKENS"
	man_rows(out, token_rows())
	out[#out + 1] = ".PP"
	out[#out + 1] = roff(main.sections[4].after[1])
	out[#out + 1] = ".SH OPTIONS"
	local switches = {}
	for _, o in ipairs(M.options) do
		switches[#switches + 1] = { switch_left(o), o.desc, switch_tail(o) }
	end
	man_rows(out, switches)
	out[#out + 1] = ".SH TOPICS"
	out[#out + 1] = roff("prettypath help TOPIC shows each of these; prettypath help %TOKEN% a format token.")
	for _, t in ipairs(M.topics) do
		out[#out + 1] = ".SS " .. roff(t.name)
		out[#out + 1] = roff(t.summary) .. "."
		man_subpage(out, command_page(t))
	end
	out[#out + 1] = ".SH ENVIRONMENT"
	man_rows(out, M.environment)
	out[#out + 1] = ".SH EXAMPLES"
	man_examples(out, M.examples)
	out[#out + 1] = ".SH SEE ALSO"
	out[#out + 1] = "\\fBfzf\\fR(1), \\fBfd\\fR(1)"
	return table.concat(out, "\n") .. "\n"
end

-- ---------------------------------------------------------------------------------------------------------
-- Completions

local function words(list)
	return table.concat(list, " ")
end

-- every word prettypath help takes, with its summary: commands, topics, tokens
local function help_topics()
	local t = {}
	for _, c in ipairs(M.commands) do
		t[#t + 1] = { c.name, c.summary }
	end
	for _, tp in ipairs(M.topics) do
		t[#t + 1] = { tp.name, tp.summary }
	end
	for _, tok in ipairs(M.tokens) do
		t[#t + 1] = { "%" .. tok[1] .. "%", tok[2] }
	end
	return t
end

M.help_topics = help_topics

local function bash()
	local flags, valued, cases = {}, {}, {}
	for _, o in ipairs(M.options) do
		if o.short then
			flags[#flags + 1] = "-" .. o.short
		end
		if o.arg then
			valued[#valued + 1] = "--" .. o.name .. "="
			if o.values then
				cases[#cases + 1] = ("    --%s) COMPREPLY=($(compgen -W '%s' -- \"$cur\")) ;;"):format(o.name, words(o.values))
			elseif o.complete == "dir" then
				cases[#cases + 1] = ('    --%s) COMPREPLY=($(compgen -d -- "$cur")) ;;'):format(o.name)
			elseif o.complete == "format" or o.complete == "colors" then
				cases[#cases + 1] = ('    --%s) _prettypath_%s "$cur" ;;'):format(o.name, o.complete)
			else
				cases[#cases + 1] = ("    --%s) COMPREPLY=() ;;"):format(o.name)
			end
		else
			flags[#flags + 1] = "--" .. o.name
		end
	end
	local commands, topics = {}, {}
	for _, c in ipairs(M.commands) do
		commands[#commands + 1] = c.name
	end
	for _, t in ipairs(help_topics()) do
		topics[#topics + 1] = t[1]
	end
	local tokens, colors = {}, {}
	for _, t in ipairs(M.tokens) do
		tokens[#tokens + 1] = "%" .. t[1] .. "%"
	end
	for _, c in ipairs(M.color_names) do
		colors[#colors + 1] = c[1]
	end
	return ([==[
# bash completion for prettypath, generated by prettypath completion bash from prettypath/cli.lua

# --format: a token after an unclosed %% (the text before it is kept), else a new one at the end
_prettypath_format() {
  local cur=${1#[\'\"]} pre marks t
  pre=$cur marks=${cur//[^%%]/}
  ((${#marks} %% 2)) && pre=${cur%%\%%*}
  for t in %s; do
    [[ $pre$t == "$cur"* ]] && COMPREPLY+=("$pre$t")
  done
  compopt -o nospace 2> /dev/null
}

# --colors: NAME:#RRGGBB items, a name after the last comma, or none as its color
_prettypath_colors() {
  local cur=${1#[\'\"]} pre="" c
  [[ $cur == *,* ]] && pre=${cur%%,*},
  if [[ $2 == value && -z $pre ]]; then
    [[ none == "$cur"* ]] && COMPREPLY=(none)
  elif [[ ${cur#"$pre"} == *:* ]]; then
    pre=${cur%%:*}:
    [[ ${pre}none == "$cur"* ]] && COMPREPLY=("${pre}none")
  else
    for c in %s; do
      [[ $pre$c == "$cur"* ]] && COMPREPLY+=("$pre$c:")
    done
  fi
  compopt -o nospace 2> /dev/null
}

_prettypath() {
  local cur=${COMP_WORDS[COMP_CWORD]} opt=""
  case ${COMP_WORDS[1]} in
    completion)
      ((COMP_CWORD == 2)) && COMPREPLY=($(compgen -W '%s --help' -- "$cur"))
      return ;;
    help)
      ((COMP_CWORD == 2)) && COMPREPLY=($(compgen -W '%s --help' -- "$cur"))
      return ;;
    manpage)
      ((COMP_CWORD == 2)) && COMPREPLY=($(compgen -W '--help' -- "$cur"))
      return ;;
  esac
  # bash splits "--color=au" into "--color" "=" "au" (= is in COMP_WORDBREAKS); find the option
  if [[ $cur == = ]]; then
    opt=${COMP_WORDS[COMP_CWORD-1]} cur=""
  elif ((COMP_CWORD > 1)) && [[ ${COMP_WORDS[COMP_CWORD-1]} == = ]]; then
    opt=${COMP_WORDS[COMP_CWORD-2]}
  elif [[ $cur == --*=* ]]; then
    opt=${cur%%%%=*} cur=${cur#*=}
  fi
  # and "--colors=dir:none,name" at each ":" too
  local i=$COMP_CWORD
  [[ $cur == : ]] && ((i += 1)) && cur=""
  while ((i > 4)) && [[ ${COMP_WORDS[i-1]} == : ]]; do ((i -= 2)); done
  if [[ -z $opt && $i -ne $COMP_CWORD && ${COMP_WORDS[i-1]} == = && ${COMP_WORDS[i-2]} == --colors ]]; then
    _prettypath_colors "$cur" value
    return
  fi
  if [[ -n $opt ]]; then
    case $opt in
%s
    esac
    return
  fi
  COMPREPLY=($(compgen -W '%s %s' -- "$cur"))
  ((COMP_CWORD == 1)) && COMPREPLY+=($(compgen -W '%s' -- "$cur"))
  # no space after an option that takes a value
  [[ ${#COMPREPLY[@]} -eq 1 && ${COMPREPLY[0]} == *= ]] && compopt -o nospace 2> /dev/null
  return 0
}
complete -F _prettypath prettypath
]==]):format(
		words(tokens),
		words(colors),
		words(M.shells),
		words(topics),
		table.concat(cases, "\n"),
		words(flags),
		words(valued),
		words(commands)
	)
end

-- text inside a single-quoted zsh word
local function zq(s)
	return (s:gsub("'", "'\\''"))
end

-- a _describe item 'NAME:DESCRIPTION' (a colon in the name escaped)
local function zitem(name, desc)
	return "'" .. zq((name:gsub(":", "\\:"))) .. ":" .. zq(desc) .. "'"
end

-- an _arguments description in [...]: brackets and colons escaped
local function zbracket(s)
	return zq((s:gsub("([%[%]:\\])", "\\%1")))
end

local function zarray(name, items, indent)
	indent = indent or "  "
	local out = { indent .. "local -a " .. name .. "=(" }
	for _, it in ipairs(items) do
		out[#out + 1] = indent .. "  " .. zitem(it[1], it[2])
	end
	out[#out + 1] = indent .. ")"
	return table.concat(out, "\n")
end

-- ((value\:"description" ...)) for _arguments
local function zvalues(o)
	local items = {}
	for _, v in ipairs(o.values) do
		local d = (o.value_summaries[v] or ""):gsub('([\\"])', "\\%1"):gsub(":", "\\:")
		items[#items + 1] = v .. '\\:"' .. zq(d) .. '"'
	end
	return "((" .. words(items) .. "))"
end

local function zsh()
	local specs = {}
	for _, o in ipairs(M.options) do
		local desc = zbracket(o.desc)
		if o.arg then
			local action
			if o.values then
				action = zvalues(o)
			elseif o.complete == "dir" then
				action = "_files -/"
			elseif o.complete == "format" then
				action = "_prettypath_tokens"
			elseif o.complete == "colors" then
				action = "_prettypath_colors"
			else
				action = " "
			end
			specs[#specs + 1] = ("    '--%s=[%s]:%s:%s'"):format(o.name, desc, o.arg:lower(), action)
		elseif o.short then
			-- help and version end the command ("(- *)": nothing else after them); other short aliases
			-- (-0) only exclude their own long form
			local excl = (o.name == "help" or o.name == "version") and "(- *)" or ("(-%s --%s)"):format(o.short, o.name)
			specs[#specs + 1] = ("    '%s'{-%s,--%s}'[%s]'"):format(excl, o.short, o.name, desc)
		else
			specs[#specs + 1] = ("    '--%s[%s]'"):format(o.name, desc)
		end
	end
	local commands, shells, tokens, colors, topics = {}, {}, {}, {}, {}
	for _, c in ipairs(M.commands) do
		commands[#commands + 1] = { c.name, c.summary }
	end
	for _, s in ipairs(M.shells) do
		shells[#shells + 1] = { s, M.shell_summaries[s] }
	end
	for _, t in ipairs(M.tokens) do
		tokens[#tokens + 1] = { "%" .. t[1] .. "%", t[2] }
	end
	for _, c in ipairs(M.color_names) do
		colors[#colors + 1] = { c[1], c[2] }
	end
	for _, t in ipairs(M.topics) do
		topics[#topics + 1] = { t.name, t.summary }
	end
	local help_switch = "'(- *)'{-h,--help}'[Show this command'\\''s help]'"
	return ([==[
#compdef prettypath
# zsh completion for prettypath, generated by prettypath completion zsh from prettypath/cli.lua. Commands,
# switches, help topics, format tokens, shells and color names each come in a group (tag) of their own.

# the commands, in the commands group
_prettypath_commands() {
%s
  _describe -t commands command commands
}

# --format: a token after an unclosed %% (the text before it is kept), else a new one at the end
_prettypath_tokens() {
%s
  local pre=$PREFIX
  if (( ${#${PREFIX//[^%%]/}} %% 2 )); then
    pre=${PREFIX%%\%%*}
  fi
  compset -P "${(b)pre}"
  _describe -t tokens 'format token' tokens -S ''
}

# --colors: NAME:#RRGGBB items, a name after the last comma, or none as its color
_prettypath_colors() {
%s
  local -a nocolor=('none:No color for this part')
  compset -P '*,'
  if compset -P '*:'; then
    _describe -t colors color nocolor
    return
  fi
  _describe -t color-names 'color name' names -S ':'
}

# prettypath help: commands, topics and format tokens, each in its group
_prettypath_help_topics() {
%s
%s
  _prettypath_commands
  _describe -t topics topic topics
  _describe -t tokens 'format token' tokens
}

_prettypath() {
  case ${words[2]} in
    completion|help|manpage)
      local cmd=${words[2]}
      shift words
      (( CURRENT-- ))
      case $cmd in
        completion)
%s
          _arguments -s %s '1:shell:{_describe -t shells shell shells}' ;;
        help) _arguments -s %s '1:topic:_prettypath_help_topics' ;;
        manpage) _arguments -s %s ;;
      esac
      return ;;
  esac
  _arguments -s \
%s \
    '1:: :_prettypath_commands'
}

if [[ $funcstack[1] == _prettypath ]]; then
  _prettypath "$@"
else
  compdef _prettypath prettypath
fi
]==]):format(
		zarray("commands", commands),
		zarray("tokens", tokens),
		zarray("names", colors),
		zarray("topics", topics),
		zarray("tokens", tokens),
		zarray("shells", shells, "          "),
		help_switch,
		help_switch,
		help_switch,
		table.concat(specs, " \\\n")
	)
end

local function fish()
	local function fq(s)
		return (s:gsub("\\", "\\\\"):gsub("'", "\\'"))
	end
	local commands = {}
	for _, c in ipairs(M.commands) do
		commands[#commands + 1] = c.name
	end
	local cmds = words(commands)
	local out = {
		"# fish completion for prettypath, generated by prettypath completion fish from prettypath/cli.lua",
		"complete -c prettypath -f",
		"",
		"# the value being typed, without its --option= and opening quote",
		"function __prettypath_value",
		"    commandline -ct | string replace -r -- '^--[^=]*=' '' | string replace -r '^[\\'\"]' ''",
		"end",
		"",
		"# --format: a token after an unclosed % (the text before it is kept), else a new one at the end",
		"function __prettypath_format",
		"    set -l pre (__prettypath_value)",
		"    if test (math (string split -- % $pre | count) % 2) -eq 0",
		"        set pre (string replace -r '%[^%]*$' '' -- $pre)",
		"    end",
	}
	for _, t in ipairs(M.tokens) do
		out[#out + 1] = ("    printf '%%s\\t%%s\\n' \"$pre\"'%%%s%%' '%s'"):format(t[1], fq(t[2]))
	end
	for _, l in ipairs({
		"end",
		"",
		"# --colors: NAME:#RRGGBB items, a name after the last comma, or none as its color",
		"function __prettypath_colors",
		"    set -l cur (__prettypath_value)",
		"    set -l pre (string replace -r '[^,]*$' '' -- $cur)",
		"    if string match -qr ':[^,]*$' -- $cur",
		"        printf '%s\\t%s\\n' (string replace -r ':[^:]*$' ':none' -- $cur) 'No color for this part'",
		"        return",
		"    end",
	}) do
		out[#out + 1] = l
	end
	for _, c in ipairs(M.color_names) do
		out[#out + 1] = ("    printf '%%s\\t%%s\\n' \"$pre\"'%s:' '%s'"):format(c[1], fq(c[2]))
	end
	out[#out + 1] = "end"
	out[#out + 1] = ""
	for _, c in ipairs(M.commands) do
		out[#out + 1] = ("complete -c prettypath -n '__fish_use_subcommand' -a %s -d '%s'"):format(c.name, fq(c.summary))
	end
	for _, s in ipairs(M.shells) do
		out[#out + 1] = ("complete -c prettypath -n '__fish_seen_subcommand_from completion' -a %s -d '%s'"):format(
			s,
			fq(M.shell_summaries[s])
		)
	end
	for _, t in ipairs(help_topics()) do
		out[#out + 1] = ("complete -c prettypath -n '__fish_seen_subcommand_from help' -a '%s' -d '%s'"):format(
			fq(t[1]),
			fq(t[2])
		)
	end
	for _, o in ipairs(M.options) do
		local line = "complete -c prettypath -n 'not __fish_seen_subcommand_from "
			.. cmds
			.. "'"
			.. (o.short and (" -s " .. o.short) or "")
			.. " -l "
			.. o.name
		if o.values then
			-- 'VALUE\t"summary" ...': fish shows the summary beside the value
			local values = {}
			for _, v in ipairs(o.values) do
				values[#values + 1] = v .. "\\t'" .. fq(o.value_summaries[v]) .. "'"
			end
			line = line .. " -x -a '" .. fq(words(values)):gsub("\\\\t", "\\t") .. "'"
		elseif o.complete == "dir" then
			line = line .. " -x -a '(__fish_complete_directories)'"
		elseif o.complete == "format" or o.complete == "colors" then
			line = line .. " -x -a '(__prettypath_" .. o.complete .. ")'"
		elseif o.arg then
			line = line .. " -x"
		end
		out[#out + 1] = line .. " -d '" .. fq(o.desc) .. "'"
	end
	return table.concat(out, "\n") .. "\n"
end

local generators = { bash = bash, zsh = zsh, fish = fish }

-- the completion script for a shell, or nil and an error for an unknown one
function M.completion(shell)
	local gen = generators[shell or ""]
	if gen == nil then
		return nil, "completion takes bash, zsh or fish, not '" .. tostring(shell or "") .. "'"
	end
	return gen()
end

-- ---------------------------------------------------------------------------------------------------------
-- The commands and the help switches, before any option is applied

local function is_help(a)
	return a == "-h" or a == "--help"
end

-- Run what comes before path processing: a command, --help or --version. Returns the exit code, or nil when
-- argv is for path processing. out and err are writers (io.stdout, io.stderr).
function M.run(argv, out, err)
	argv = argv or {}
	local first = argv[1]
	local function fail(msg)
		err:write("prettypath: " .. msg .. "\n")
		return 2
	end
	local function show(name)
		local text, e = M.help(name)
		if text == nil then
			return fail(e)
		end
		out:write(text)
		return 0
	end
	local c = first and M.command(first)
	if c then
		for i = 2, #argv do
			if is_help(argv[i]) then
				return show(c.name)
			end
		end
		if c.name == "help" then
			if #argv > 2 then
				return fail("help takes one command or topic")
			end
			return show(argv[2])
		elseif c.name == "completion" then
			if #argv > 2 then
				return fail("completion takes one shell: bash, zsh or fish")
			end
			local text, e = M.completion(argv[2])
			if text == nil then
				return fail(e)
			end
			out:write(text)
			return 0
		end
		if #argv > 1 then
			return fail("manpage takes no arguments, not '" .. argv[2] .. "'")
		end
		out:write(M.manpage())
		return 0
	end
	for _, a in ipairs(argv) do
		if is_help(a) then
			-- a word before --help that is no command: an unknown command
			if first and first:sub(1, 1) ~= "-" then
				return fail("unknown command '" .. first .. "' (commands: completion, manpage, help)")
			end
			return show(nil)
		elseif a == "-v" or a == "--version" then
			out:write("prettypath " .. tostring(M.version) .. "\n")
			return 0
		end
	end
	return nil
end

return M
