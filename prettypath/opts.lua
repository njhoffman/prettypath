local utils = require("prettypath.utils")

--stylua: ignore
local default_opts = {
  colors      = {
    score = '#8864fc',
    date  = '#556789',
    size  = '#957769',
  },
}

--stylua: ignore
local opts = {
  colors = {
    missing   = '#334455',
    path_dir  = '#556789',
    path_name = '#4489bb',
  },
  -- \u00a0
  -- format       = "%score% %icon% %dir%%name%",
  format       = "%path% %icon% %dir%%name%",
  -- format       = "%path%: %icon%: %dir%:%name%",
  -- format       = "%path% %icon% %dir%%name%",
  stat_file    = "auto",
  home_name    = "~",
  -- color the icon and the name (false: print them plain; a missing file's icon is still dimmed)
  color_icon   = true,
  color_name   = true,
  output_stats = false,
  -- always | never | auto (only when stdout is a terminal) | 256 (xterm-256 escapes instead of truecolor);
  -- NO_COLOR (non-empty) makes the default never
  color        = "always",
  -- the background the colors are for: dark or light (set it with opts.apply_theme)
  theme        = "dark",
  -- drop this directory prefix from %dir% (nil: none)
  base         = nil,
  -- treat every path as a directory
  dirs         = false,
  -- format only this field of each line (1-based; negative counts from the end), split on delimiter
  field        = nil,
  delimiter    = "\t",
  -- flush after every line (for a consumer that shows rows as they come, on a slow source)
  line_buffered = false,
  -- records separated by NUL instead of newline, in and out
  null         = false,
  -- os.date (strftime) format for %access%, %mod% and %create%
  time_format  = "%x %X",
}

local no_color = os.getenv("NO_COLOR")
if no_color ~= nil and no_color ~= "" then
	opts.color = "never"
end

opts = utils.deep_extend(default_opts, opts)

-- "true"/"false" from the command line; a plain "false" string would be truthy in Lua
local bools =
	{ ["true"] = true, ["1"] = true, yes = true, on = true, ["false"] = false, ["0"] = false, no = false, off = false }
local function parse_bool(val, name)
	local b = bools[tostring(val):lower()]
	if b == nil then
		error("--" .. (name or "option") .. " takes true or false, not '" .. tostring(val) .. "'", 0)
	end
	return b
end

-- stat_file: "auto" (stat only when the format has a metadata token), true or false
local function parse_stat(val)
	val = tostring(val):lower()
	if val == "auto" then
		return "auto"
	end
	local b = bools[val]
	if b == nil then
		error("--stat_file takes auto, true or false, not '" .. val .. "'", 0)
	end
	return b
end

local color_modes = { always = true, never = true, auto = true, ["256"] = true }

-- text colors for a light background (--theme=light); the defaults above are for a dark one. Icon colors are
-- darkened as they are printed (prettypath/color.lua).
local themes = {
	light = {
		missing = "#9aa5b1",
		path_dir = "#556789",
		path_name = "#1f6391",
		score = "#6a3ff0",
		date = "#556789",
		size = "#7d5c4d",
	},
	dark = {},
}
for name, color in pairs(opts.colors) do
	themes.dark[name] = color
end

-- --colors names -> opts.colors keys
local color_names = {
	dir = "path_dir",
	path_dir = "path_dir",
	name = "path_name",
	path_name = "path_name",
	missing = "missing",
	score = "score",
	date = "date",
	size = "size",
	icon = "icon",
	folder = "folder",
}

-- opts.colors keys set by --colors or its variable: a theme leaves them alone, in either order
local chosen = {}
local function apply_theme(val, source)
	if themes[val] == nil then
		error(source .. " takes dark or light, not '" .. val .. "'", 0)
	end
	local colors = {}
	for k, v in pairs(opts.colors) do
		colors[k] = v
	end
	for k, v in pairs(themes[val]) do
		if not chosen[k] then
			colors[k] = v
		end
	end
	opts.theme, opts.colors = val, colors
end

-- set one color in a colors table; false for one that is not valid. nil in the table is no color, but for icon
-- and folder nil is each icon's own color and false none. name:ls takes the name's color from LS_COLORS.
local function set_color(colors, name, val)
	local key = color_names[name]
	local hex = type(val) == "string" and val:match("^#?(%x%x%x%x%x%x)$")
	if key == "path_name" then
		colors.name_ls = val == "ls" or nil
		if val == "ls" then
			return true
		end
	end
	if key == nil or not (hex or val == "none") then
		return false
	end
	colors[key] = hex and ("#" .. hex:lower()) or nil
	if val == "none" and (key == "icon" or key == "folder") then
		colors[key] = false
	end
	return true
end

-- "name:#4489bb,dir:none" merged over opts.colors, in a new table (none: no color)
local function apply_colors(val, source)
	local colors = {}
	for k, v in pairs(opts.colors) do
		colors[k] = v
	end
	for item in val:gmatch("[^,]+") do
		local name, color = item:match("^%s*([%a_]+):(%S+)%s*$")
		if name == nil or not set_color(colors, name, color) then
			error(
				source
					.. " takes NAME:#RRGGBB or NAME:none (dir, name, icon, folder, missing, score, date, size) or name:ls, not '"
					.. item
					.. "'",
				0
			)
		end
		chosen[color_names[name]] = true
	end
	opts.colors = colors
end

-- Apply the environment: $PRETTYPATH_THEME and $PRETTYPATH_COLORS, as --theme and --colors take them. Returns a
-- message for each that is not valid. Like apply_args, only bin calls this.
local function apply_env()
	local errors = {}
	for _, var in ipairs({ { "PRETTYPATH_THEME", apply_theme }, { "PRETTYPATH_COLORS", apply_colors } }) do
		local val = os.getenv(var[1])
		if val and val ~= "" then
			local ok, err = pcall(var[2], val, "it")
			if not ok then
				errors[#errors + 1] = var[1] .. " ignored: " .. err
			end
		end
	end
	return errors
end

-- the options prettypath/switches.lua lists, by key ("-" and "_" are the same in a name): the arg
-- placeholder, or false for a flag without a value
local known, shorts
local function known_options()
	if known == nil then
		known, shorts = {}, {}
		for _, o in ipairs(require("prettypath.switches")) do
			local key = o.name:gsub("%-", "_")
			known[key] = o.arg or false
			if o.short then
				shorts[o.short] = o.name
			end
		end
	end
	return known, shorts
end

-- Apply --key=value (or a bare --flag, meaning true) command-line arguments. Only bin/prettypath.lua
-- calls this: a library caller's global `arg` belongs to the host program, not to prettypath.
-- An unknown option, a stray argument or an invalid value is an error (the CLI reports it, exits 2).
local function apply_args(argv)
	local options, short_names = known_options()
	argv = argv or {}
	local i = 0
	while i < #argv do
		i = i + 1
		local command_arg = argv[i]
		local name, val = command_arg:match("^%-%-([%w_%-]+)=(.*)$")
		if name == nil then
			name = command_arg:match("^%-%-([%w_%-]+)$")
			val = nil
		end
		-- a short alias of a flag: -0 is --null
		if name == nil and short_names[command_arg:match("^%-(%w)$") or ""] then
			name = short_names[command_arg:sub(2)]
		end
		if name == nil then
			if command_arg:sub(1, 1) == "-" and command_arg ~= "-" then
				error("unknown option '" .. command_arg .. "' (see --help)", 0)
			end
			error("unexpected argument '" .. command_arg .. "': prettypath reads paths from stdin (see --help)", 0)
		end
		local key = name:gsub("%-", "_")
		local takes = options[key]
		if takes == nil then
			error("unknown option '--" .. name .. "' (see --help)", 0)
		end
		if val == nil then
			-- a bare flag means true; an option that takes a value takes the next argument (but not another long
			-- switch, which means the value was forgotten; --delimiter=-- gives one that starts so)
			if takes and takes ~= "BOOL" then
				i = i + 1
				val = argv[i]
				if val == nil or val:sub(1, 2) == "--" then
					error("--" .. name .. " needs a value (--" .. name .. "=" .. takes .. ")", 0)
				end
			else
				val = "true"
			end
		end
		if key == "format" then
			opts.format = val
		elseif key == "stat_file" then
			opts.stat_file = parse_stat(val)
		elseif key == "output_stats" then
			opts.output_stats = parse_bool(val, name)
		elseif key == "dirs" then
			opts.dirs = parse_bool(val, name)
		elseif key == "base" then
			opts.base = val ~= "" and val or nil
		elseif key == "color" then
			val = val:lower()
			if not color_modes[val] then
				error("--color takes always, never, auto or 256, not '" .. val .. "'", 0)
			end
			opts.color = val
		elseif key == "colors" then
			apply_colors(val, "--colors")
		elseif key == "theme" then
			apply_theme(val:lower(), "--theme")
		elseif key == "field" then
			local n = val:match("^%-?%d+$") and tonumber(val)
			if not n or n == 0 then
				error("--field takes a field number (1 is the first, -1 the last), not '" .. val .. "'", 0)
			end
			opts.field = n
		elseif key == "delimiter" then
			-- "\t" as typed (no $'\t' in the shell) means a tab
			val = val == "\\t" and "\t" or val
			if val == "" then
				error("--delimiter cannot be empty", 0)
			end
			opts.delimiter = val
		elseif key == "line_buffered" then
			opts.line_buffered = parse_bool(val, name)
		elseif key == "null" then
			opts.null = parse_bool(val, name)
		elseif key == "time_format" then
			-- os.date rejects some conversions (5.2+, luajit); fail up front, not on the first file
			-- (and "*t" returns a table)
			local ok, text = pcall(os.date, val, 0)
			if val == "" or not ok or type(text) ~= "string" then
				error("--time_format takes an os.date (strftime) format, not '" .. val .. "'", 0)
			end
			opts.time_format = val
		end
	end
	return opts
end

-- the options a call may set for itself (pretty_path(path, { color = "never" })), with the type of each
local per_call = {
	format = "string",
	color = "string",
	colors = "table",
	base = "string",
	home_name = "string",
	time_format = "string",
	dirs = "boolean",
	stat_file = "any",
	color_icon = "boolean",
	color_name = "boolean",
	field = "number",
	delimiter = "string",
}

-- Run fn(...) with user_opts in place of the options of those names, and put them back. An unknown name or a
-- wrong value is an error. colors is merged: { name = "#a9b665", dir = "none" }.
local function with(user_opts, fn, ...)
	local set = {}
	for key, val in pairs(user_opts) do
		local want = per_call[key]
		if want == nil or (want ~= "any" and type(val) ~= want) or (key == "color" and not color_modes[val]) then
			error("prettypath: bad option " .. tostring(key) .. " = " .. tostring(val), 0)
		end
		set[key] = key == "stat_file" and parse_stat(val) or val
	end
	if set.colors then
		local colors = {}
		for k, v in pairs(opts.colors) do
			colors[k] = v
		end
		for name, val in pairs(set.colors) do
			if not set_color(colors, name, val) then
				error("prettypath: bad color " .. tostring(name) .. " = " .. tostring(val), 0)
			end
		end
		set.colors = colors
	end
	local before = {}
	for key, val in pairs(set) do
		before[key], opts[key] = opts[key], val
	end
	local ok, result = pcall(fn, ...)
	for key in pairs(set) do
		opts[key] = before[key]
	end
	if not ok then
		error(result, 0)
	end
	return result
end

-- a metatable keeps the functions out of pairs(opts) (stats.config, deep_extend)
return setmetatable(opts, {
	__index = {
		apply_args = apply_args,
		apply_env = apply_env,
		with = with,
		apply_theme = function(val)
			apply_theme(val, "theme")
		end,
	},
})
