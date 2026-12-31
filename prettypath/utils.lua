local uv = require("luv") -- "luv" when stand-alone, "uv" in luvi apps
local format = require("prettypath.format")
local inspect = require("prettypath.inspect")

-- opts.time_format (strftime) for %access%, %mod% and %create%; read per call, so a library caller can change it
local function time_format()
	return require("prettypath.opts").time_format
end

-- a name as it may be printed: control characters (an ESC would drive the terminal, a tab break a column) as
-- "?", as ls does, and so the characters that reorder or break the text around them: bidi controls
-- ("uni<U+202E>gnp.exe" would show as "uniexe.png") and the line and paragraph separators. Newlines stay: a
-- name has one only with --null, where the record keeps it.
local function printable(s)
	if not s:find("[%z\1-\9\11-\31\127\194\216\226]") then
		return s
	end
	s = s:gsub("[%z\1-\9\11-\31\127]", "?")
	-- C1 controls (U+0080 to U+009F) are two bytes in UTF-8
	s = s:gsub("\194[\128-\159]", "?")
	-- U+061C; U+200E, U+200F and U+2028 to U+202E; U+2066 to U+2069
	s = s:gsub("\216\156", "?"):gsub("\226\128[\142\143\168-\174]", "?"):gsub("\226\129[\166-\169]", "?")
	return s
end

-- "lua" and "init" for "init.lua"; a dotfile or a directory has no extension
local function split_ext(p)
	local stem, ext
	if p.type ~= "directory" then
		stem, ext = p.name:match("^(.+)%.([^.]+)$")
	end
	return stem or p.name, ext or ""
end

-- 10 characters as in ls -l: drwxr-xr-x
local type_chars = { directory = "d", link = "l", char = "c", block = "b", fifo = "p", socket = "s" }
local function mode_string(mode, kind)
	if mode == nil then
		return nil
	end
	local function bit(n)
		return math.floor(mode / n) % 2 == 1
	end
	local out = { type_chars[kind] or "-" }
	for i, who in ipairs({ 64, 8, 1 }) do
		-- setuid, setgid, sticky in the owner's, group's and others' x
		local special = bit(({ 2048, 1024, 512 })[i])
		local letter = i == 3 and "t" or "s"
		out[#out + 1] = bit(who * 4) and "r" or "-"
		out[#out + 1] = bit(who * 2) and "w" or "-"
		if special then
			out[#out + 1] = bit(who) and letter or letter:upper()
		else
			out[#out + 1] = bit(who) and "x" or "-"
		end
	end
	return table.concat(out)
end

-- uid -> user name, from /etc/passwd (read once); the number for one not listed there
local users
local function user_name(uid)
	if uid == nil then
		return nil
	end
	if users == nil then
		users = {}
		local f = io.open("/etc/passwd")
		if f then
			for line in f:lines() do
				local name, id = line:match("^([^:]*):[^:]*:(%d+):")
				if name then
					users[tonumber(id)] = users[tonumber(id)] or name
				end
			end
			f:close()
		end
	end
	return users[uid] or tostring(uid)
end

-- a symlink's target; "" for anything else, nil for a path that is missing or was not stat'ed
local function link_target(p)
	if not p.statted then
		return nil
	end
	return uv.fs_readlink(p.path) or (not p.missing and "" or nil)
end

-- %token% -> function(pathinfo); built on first use (color requires opts, which requires this module)
local token_formatters
local function formatters()
	if token_formatters then
		return token_formatters
	end
	local color = require("prettypath.color")
	token_formatters = {
		path = function(p)
			return p.path
		end,
		score = function(p)
			return color.score(p.score)
		end,
		icon = function(p)
			return color.icon(p.icon_data, p.missing)
		end,
		dir = function(p)
			return color.dir(printable(p.dir), p.missing)
		end,
		name = function(p)
			return color.name(printable(p.name), p.missing)
		end,
		ext = function(p)
			local _, ext = split_ext(p)
			return color.name(printable(ext), p.missing)
		end,
		stem = function(p)
			return color.name(printable((split_ext(p))), p.missing)
		end,
		mode = function(p)
			return color.date(mode_string(p.mode, p.stat_type) or format.NONE)
		end,
		owner = function(p)
			return color.date(user_name(p.uid) or format.NONE)
		end,
		target = function(p)
			local target = link_target(p)
			return target and color.dir(printable(target), p.missing) or color.date(format.NONE)
		end,
		size = function(p)
			-- a directory's own size says nothing about what is in it
			return color.size(format.size(p.stat_type ~= "directory" and p.size or nil))
		end,
		access = function(p)
			return color.date(format.time(p.atime, false, time_format()))
		end,
		mod = function(p)
			return color.date(format.time(p.mtime, false, time_format()))
		end,
		create = function(p)
			return color.date(format.time(p.btime, false, time_format()))
		end,
		access_ago = function(p)
			return color.date(format.time(p.atime, true))
		end,
		mod_ago = function(p)
			return color.date(format.time(p.mtime, true))
		end,
		create_ago = function(p)
			return color.date(format.time(p.btime, true))
		end,
	}
	return token_formatters
end

local M = {}

-- M.file_stat(path): mtime, ctime, atime, btime (birth; the ctime where the filesystem keeps none), size
-- and type, or nil and true for a broken symlink (nil and false for any other path that cannot be read)
M.file_stat = function(path)
	-- luarocks install luv
	local stat, _, errname = uv.fs_stat(path)

	if stat == nil then
		-- a symlink whose target is gone (or that loops): fs_stat follows it and fails, fs_lstat sees the link
		-- itself. Any other failure (EACCES: a target in an unreadable directory) says nothing about the target
		if errname ~= "ENOENT" and errname ~= "ELOOP" and errname ~= "ENOTDIR" then
			return nil, false
		end
		local link = uv.fs_lstat(path)
		return nil, link ~= nil and link.type == "link"
	end
	local birth = stat.birthtime
	return {
		mtime = stat.mtime.sec,
		ctime = stat.ctime.sec,
		atime = stat.atime.sec,
		btime = birth and birth.sec > 0 and birth.sec or stat.ctime.sec,
		size = stat.size,
		type = stat.type,
		mode = stat.mode,
		uid = stat.uid,
	}
end

-- M.compile_format(fmt): the format as a list of literal strings and token functions, compiled once per
-- format. Only %name% (lowercase letters and _) is a token, or %name:8% for one padded to 8 columns (the text
-- at the right; %name:-8% at the left); any other text, "%" included, is literal.
-- An unknown token is an error. parts.needs_stat is true when a token reads file metadata, parts.needs_score
-- when the format shows %score%.
local stat_tokens = {
	size = true,
	access = true,
	mod = true,
	create = true,
	access_ago = true,
	mod_ago = true,
	create_ago = true,
	mode = true,
	owner = true,
	target = true,
}
M.stat_tokens = stat_tokens
local compiled = {}

-- columns a character takes: 0 (combining marks, joiners), 2 (CJK, emoji) or 1
local function char_width(c)
	if (c >= 0x300 and c <= 0x36F) or (c >= 0x200B and c <= 0x200D) or (c >= 0xFE00 and c <= 0xFE0F) then
		return 0
	end
	local wide = (c >= 0x1100 and c <= 0x115F)
		or (c >= 0x2E80 and c <= 0xA4CF and c ~= 0x303F)
		or (c >= 0xAC00 and c <= 0xD7A3)
		or (c >= 0xF900 and c <= 0xFAFF)
		or (c >= 0xFE30 and c <= 0xFE6F)
		or (c >= 0xFF00 and c <= 0xFF60)
		or (c >= 0xFFE0 and c <= 0xFFE6)
		or (c >= 0x1F300 and c <= 0x1F64F)
		or (c >= 0x1F900 and c <= 0x1F9FF)
		or (c >= 0x20000 and c <= 0x3FFFD)
	return wide and 2 or 1
end

-- M.display_width(text): the columns text takes in a terminal, color escapes not counted
M.display_width = function(text)
	text = text:gsub("\27%[[%d;]*m", "")
	if not text:find("[\128-\255]") then
		return #text
	end
	local width = 0
	for char in text:gmatch("[^\128-\191][\128-\191]*") do
		local b = char:byte()
		local c = b < 0x80 and b or b < 0xE0 and b % 0x20 or b < 0xF0 and b % 0x10 or b % 0x08
		for i = 2, #char do
			c = c * 64 + char:byte(i) % 64
		end
		width = width + char_width(c)
	end
	return width
end

-- a token function whose text is padded to width columns (negative: on the right); longer text is kept whole
local function padded(fn, width)
	return function(p)
		local text = tostring(fn(p) or "")
		local pad = string.rep(" ", math.abs(width) - M.display_width(text))
		return width < 0 and text .. pad or pad .. text
	end
end
M.compile_format = function(fmt)
	if compiled[fmt] then
		return compiled[fmt]
	end
	local fns = formatters()
	local parts, pos, from = {}, 1, 1
	while true do
		local s, e, token, spec = fmt:find("%%([a-z_]+)(:?%-?%d*)%%", from)
		-- "%size-5%" or "%size:%" is not a token: look again after its first "%"
		while s ~= nil and spec ~= "" and not spec:match("^:%-?%d%d?%d?$") do
			s, e, token, spec = fmt:find("%%([a-z_]+)(:?%-?%d*)%%", s + 1)
		end
		if s == nil then
			break
		end
		if fns[token] == nil then
			error("unknown format token %" .. token .. "%", 0)
		end
		if s > pos then
			parts[#parts + 1] = fmt:sub(pos, s - 1)
		end
		local width = tonumber(spec:sub(2))
		parts[#parts + 1] = width and padded(fns[token], width) or fns[token]
		if stat_tokens[token] then
			parts.needs_stat = true
		elseif token == "score" then
			parts.needs_score = true
		end
		pos, from = e + 1, e + 1
	end
	if pos <= #fmt then
		parts[#parts + 1] = fmt:sub(pos)
	end
	compiled[fmt] = parts
	return parts
end

-- token output is inserted as is (no gsub replacement strings, so "%" in a name survives)
M.format_path = function(pathinfo, user_config)
	local fmt = require("prettypath.opts").format
	if user_config ~= nil and user_config.format ~= nil then
		fmt = user_config.format
	end
	local parts = M.compile_format(fmt)
	local out = {}
	for i = 1, #parts do
		local part = parts[i]
		if type(part) == "string" then
			out[i] = part
		else
			out[i] = tostring(part(pathinfo) or "")
		end
	end
	return table.concat(out)
end

M.deep_extend = function(t1, t2)
	for k, v in pairs(t2) do
		if type(t1[k]) == "table" and type(v) == "table" then
			-- If both values are tables, recurse
			M.deep_extend(t1[k], v)
		else
			-- Otherwise, set or overwrite the value in t1
			t1[k] = v
		end
	end
	return t1
end

M.inspect = function(obj)
	return inspect.inspect(obj)
end

return M
