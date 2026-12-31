local uv = require("luv")
local devicons = require("prettypath.devicons")
local opts = require("prettypath.opts")
local utils = require("prettypath.utils")

local overriden = require("prettypath.override")
devicons.override(overriden.icons, nil, overriden.aliases, overriden.directories)

local stats = {
	unassigned = {},
	missing = {},
	total = 0,
	time_start = os.time(),
	config = opts,
}

-- the icon for a symlink whose target is gone (nf-md-link_variant_off)
local broken_link = { icon = "󰌺", color = "#334455", cterm_color = "238", name = "BrokenLink" }

local function parse_score(score)
	score = tonumber(score) or 0
	return string.format("%6.2f", score)
end

-- without a trailing slash (HOME=/home/me/)
local home = (os.getenv("HOME") or ""):gsub("/+$", "")

-- plain prefix test (no Lua patterns: paths are full of magic characters)
local function starts_with(str, prefix)
	return prefix ~= "" and str:sub(1, #prefix) == prefix
end

-- a path with "." and ".." segments and repeated slashes resolved, textually ("./a/../b/" -> "b"; "." -> "")
local function normalize(path)
	local out = {}
	local absolute = path:sub(1, 1) == "/"
	for part in path:gmatch("[^/]+") do
		if part == ".." and #out > 0 and out[#out] ~= ".." then
			out[#out] = nil
		elseif part == ".." and not absolute then
			out[#out + 1] = part
		elseif part ~= "." and part ~= ".." then
			out[#out + 1] = part
		end
	end
	return (absolute and "/" or "") .. table.concat(out, "/")
end

-- the working directory as the shell names it ($PWD, symlinks kept) when that is right, else its real path
local function working_dir()
	local cwd = uv.cwd()
	local pwd = os.getenv("PWD")
	if pwd and pwd:sub(1, 1) == "/" and uv.fs_realpath(pwd) == uv.fs_realpath(cwd) then
		return pwd
	end
	return cwd
end

-- opts.base as given ("~/x", "/x/", "./x", ".") -> the base paths it stands for, each with the prefix dropped
-- from %dir% ({ path = "/home/me/x", prefix = "/home/me/x/" }): one, or for a relative base two, as written
-- and under the working directory. nil when unset. Worked out once per value (a library caller may set it).
local cached_raw, cached_bases
local function base_dirs()
	local raw = opts.base
	if raw == nil or raw == "" then
		return nil
	end
	if raw ~= cached_raw then
		local b = raw
		if home ~= "" and (b == "~" or starts_with(b, "~/")) then
			b = home .. b:sub(2)
		end
		local paths = { normalize(b) }
		if b:sub(1, 1) ~= "/" then
			paths[2] = normalize(working_dir() .. "/" .. b)
		end
		cached_raw, cached_bases = raw, {}
		for _, p in ipairs(paths) do
			-- "" is the working directory itself: relative paths are shown relative to it already
			if p ~= "" then
				cached_bases[#cached_bases + 1] = { path = p, prefix = p == "/" and "/" or p .. "/" }
			end
		end
	end
	return cached_bases
end

-- "path", "score path", "path/" (a directory); absolute or relative. A score before an absolute path is
-- always read; before a relative one only when ranked (the format shows %score%), so a file named
-- "2024 report.pdf" stays one name otherwise. A directory under opts.base is shown relative to it, then a
-- directory under HOME with "~"; HOME itself is shown as "~".
local function parse_path(line, path_type, ranked)
	local score, pathname = line:match("^%s*(%d+%.?%d*)%s+(/.*)$")
	if score == nil and ranked then
		score, pathname = line:match("^%s*(%d+%.?%d*)%s+(%S.*)$")
	end
	pathname = pathname or line
	-- a trailing slash marks a directory (fd --type d, ls -p); "/" itself stays
	if #pathname > 1 and pathname:sub(-1) == "/" then
		pathname = pathname:gsub("/+$", "")
		if pathname == "" then
			pathname = "/"
		end
		path_type = path_type or "directory"
	end
	local dir, name = pathname:match("^(.*/)([^/]+)$")
	if dir == nil then
		-- no slash (a relative name) or "/" itself
		dir, name = "", pathname
	end
	-- "./x" and ".//x" are x
	dir = dir:gsub("^%./+", "")
	local is_base = false
	for _, base in ipairs(base_dirs() or {}) do
		if pathname == base.path or pathname == "./" .. base.path then
			dir, is_base = "", true
			break
		elseif starts_with(dir, base.prefix) then
			dir = dir:sub(#base.prefix + 1)
			break
		end
	end
	if home ~= "" and (dir == home .. "/" or starts_with(dir, home .. "/")) then
		dir = opts.home_name .. dir:sub(#home + 1)
	elseif home ~= "" and pathname == home and not is_base then
		-- HOME itself (zoxide and fzx's dirs list it): "~", unless it is the --base, shown by its name
		dir, name = "", opts.home_name
	end
	return { dir = dir, name = name, score = parse_score(score), path = pathname, type = path_type }
end

-- stat_file = "auto" stats only for formats with a metadata token (%size%, %mod%, ...)
local function wants_stat(parts)
	local stat_file = opts.stat_file
	if stat_file == "auto" then
		return parts.needs_stat == true
	end
	return stat_file == true
end

local pretty_path = function(path, user_opts, path_type)
	-- an empty line (or field, or record) stays empty: no icon for no path
	if path == "" then
		return ""
	end
	if path_type == nil and opts.dirs == true then
		path_type = "directory"
	end
	local parts = utils.compile_format((user_opts and user_opts.format) or opts.format)
	local pathinfo = parse_path(path, path_type, parts.needs_score)
	-- the path lists are only reported by --output_stats; skip them otherwise (a long run would keep them all)
	local collect = opts.output_stats == true
	stats.total = stats.total + 1

	if wants_stat(parts) then
		pathinfo.statted = true
		local filestat, broken = utils.file_stat(pathinfo.path)
		-- "~/x" (a list from a shell or its history) is under HOME, unless there is a directory named "~"
		if filestat == nil and not broken and home ~= "" and pathinfo.path:match("^~%f[/%z]") then
			pathinfo.real_path = home .. pathinfo.path:sub(2)
			filestat, broken = utils.file_stat(pathinfo.real_path)
		end
		if filestat == nil then
			if collect then
				table.insert(stats.missing, path)
			end
			pathinfo.missing = true
			pathinfo.broken = broken
		else
			for name, val in pairs(filestat) do
				if name ~= "type" then
					pathinfo[name] = val
				end
			end
			-- the stat marks a directory the input did not (no trailing "/"); an explicit type wins
			pathinfo.stat_type = filestat.type
			if pathinfo.type == nil and filestat.type == "directory" then
				pathinfo.type = "directory"
			end
		end
		if parts.needs_own then
			pathinfo.own = utils.own_stat(pathinfo.real_path or pathinfo.path)
		end
	end

	-- a broken symlink gets its own icon (drawn in the missing color, like any missing path)
	pathinfo.icon_data = pathinfo.broken and broken_link or devicons.get(pathinfo.name, pathinfo.type)
	if collect and pathinfo.icon_data.name == "Default" then
		table.insert(stats.unassigned, path)
	end

	local parsed_str = utils.format_path(pathinfo, user_opts)
	return parsed_str
end

-- split on a literal delimiter (not a pattern); "" yields one empty field
local function split_plain(line, delim)
	local fields, pos = {}, 1
	while true do
		local s, e = line:find(delim, pos, true)
		if s == nil then
			fields[#fields + 1] = line:sub(pos)
			return fields
		end
		fields[#fields + 1] = line:sub(pos, s - 1)
		pos = e + 1
	end
end

-- One input line: the whole line is the path, or with opts.field only that field of it (the other fields
-- pass through, rejoined with opts.delimiter). A line without that field is returned unchanged.
local pretty_line = function(line, user_opts)
	local n = opts.field
	if n == nil then
		return pretty_path(line, user_opts)
	end
	local delim = opts.delimiter
	local fields = split_plain(line, delim)
	local i = n < 0 and #fields + n + 1 or n
	if i < 1 or i > #fields then
		return line
	end
	fields[i] = pretty_path(fields[i], user_opts)
	return table.concat(fields, delim)
end

return {
	stats = stats,
	pretty_path = pretty_path,
	pretty_line = pretty_line,
	pretty_dir = function(path, user_opts)
		return pretty_path(path, user_opts, "directory")
	end,
	pretty_file = function(path, user_opts)
		return pretty_path(path, user_opts, "file")
	end,
}
