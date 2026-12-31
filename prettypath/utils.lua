local uv = require("luv") -- "luv" when stand-alone, "uv" in luvi apps
local format = require("prettypath.format")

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
	return uv.fs_readlink(p.real_path or p.path) or (not p.missing and "" or nil)
end

-- %token% -> function(pathinfo); built on first use (color requires opts, which requires this module)
local token_formatters
local last_dir, last_printable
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
			-- a list has many paths of one directory in a row
			if p.dir ~= last_dir then
				last_dir, last_printable = p.dir, printable(p.dir)
			end
			return color.dir(last_printable, p.missing)
		end,
		name = function(p)
			return color.name(printable(p.name), p.missing, p)
		end,
		ext = function(p)
			local _, ext = split_ext(p)
			return color.name(printable(ext), p.missing, p)
		end,
		stem = function(p)
			return color.name(printable((split_ext(p))), p.missing, p)
		end,
		mode = function(p)
			-- the link's own mode and owner for a symlink, as ls -l shows them
			local own = p.own or p
			return color.date(mode_string(own.mode, own.stat_type) or format.NONE)
		end,
		owner = function(p)
			return color.date(user_name((p.own or p).uid) or format.NONE)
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

-- M.stat_into(p, path): set mtime, ctime, atime, btime (birth; the ctime where the filesystem keeps none), size,
-- mode, uid and stat_type of p from path's stat. true, or false and whether path is a broken symlink.
M.stat_into = function(p, path)
	-- luarocks install luv
	local stat, _, errname = uv.fs_stat(path)

	if stat == nil then
		-- a symlink whose target is gone (or that loops): fs_stat follows it and fails, fs_lstat sees the link
		-- itself. Any other failure (EACCES: a target in an unreadable directory) says nothing about the target
		if errname ~= "ENOENT" and errname ~= "ELOOP" and errname ~= "ENOTDIR" then
			return false, false
		end
		local link = uv.fs_lstat(path)
		return false, link ~= nil and link.type == "link"
	end
	local birth = stat.birthtime
	p.mtime, p.ctime, p.atime = stat.mtime.sec, stat.ctime.sec, stat.atime.sec
	p.btime = birth and birth.sec > 0 and birth.sec or p.ctime
	p.size, p.mode, p.uid, p.stat_type = stat.size, stat.mode, stat.uid, stat.type
	return true
end

-- M.file_stat(path): the same in a new table, its type as `type`; or nil and whether path is a broken symlink
M.file_stat = function(path)
	local t = {}
	local found, broken = M.stat_into(t, path)
	if not found then
		return nil, broken
	end
	t.type, t.stat_type = t.stat_type, nil
	return t
end

-- M.executable(mode): an executable by its mode (any of the three x bits)
M.executable = function(mode)
	return mode ~= nil and (mode % 2 == 1 or math.floor(mode / 8) % 2 == 1 or math.floor(mode / 64) % 2 == 1)
end

-- M.own_stat(path): mode, uid and stat_type of the path itself, a symlink not followed; nil when it is missing
M.own_stat = function(path)
	local stat = uv.fs_lstat(path)
	return stat and { mode = stat.mode, uid = stat.uid, stat_type = stat.type }
end

-- M.compile_format(fmt): the format as a list of literal strings and token functions, compiled once per
-- format. Only %name% (lowercase letters and _) is a token, or %name:8% for one padded to 8 columns (the text
-- at the right; %name:-8% at the left), or %name:8.20% also cut to 20; any other text, "%" included, is literal.
-- An unknown token is an error. parts.needs_stat is true when a token reads file metadata, parts.needs_own
-- when it reads a symlink's own (%mode%, %owner%), parts.needs_score when the format shows %score%.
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

-- first and last code points of the ranges two columns wide (East Asian Width W and F, Unicode 16.0: CJK and
-- emoji), in order
-- stylua: ignore
local wide = {
	0x1100, 0x115F, 0x231A, 0x231B, 0x2329, 0x232A, 0x23E9, 0x23EC, 0x23F0, 0x23F0, 0x23F3, 0x23F3,
	0x25FD, 0x25FE, 0x2614, 0x2615, 0x2630, 0x2637, 0x2648, 0x2653, 0x267F, 0x267F, 0x268A, 0x268F,
	0x2693, 0x2693, 0x26A1, 0x26A1, 0x26AA, 0x26AB, 0x26BD, 0x26BE, 0x26C4, 0x26C5, 0x26CE, 0x26CE,
	0x26D4, 0x26D4, 0x26EA, 0x26EA, 0x26F2, 0x26F3, 0x26F5, 0x26F5, 0x26FA, 0x26FA, 0x26FD, 0x26FD,
	0x2705, 0x2705, 0x270A, 0x270B, 0x2728, 0x2728, 0x274C, 0x274C, 0x274E, 0x274E, 0x2753, 0x2755,
	0x2757, 0x2757, 0x2795, 0x2797, 0x27B0, 0x27B0, 0x27BF, 0x27BF, 0x2B1B, 0x2B1C, 0x2B50, 0x2B50,
	0x2B55, 0x2B55, 0x2E80, 0x2E99, 0x2E9B, 0x2EF3, 0x2F00, 0x2FD5, 0x2FF0, 0x303E, 0x3041, 0x3096,
	0x3099, 0x30FF, 0x3105, 0x312F, 0x3131, 0x318E, 0x3190, 0x31E5, 0x31EF, 0x321E, 0x3220, 0x3247,
	0x3250, 0xA48C, 0xA490, 0xA4C6, 0xA960, 0xA97C, 0xAC00, 0xD7A3, 0xF900, 0xFAFF, 0xFE10, 0xFE19,
	0xFE30, 0xFE52, 0xFE54, 0xFE66, 0xFE68, 0xFE6B, 0xFF01, 0xFF60, 0xFFE0, 0xFFE6, 0x16FE0, 0x16FE4,
	0x16FF0, 0x16FF1, 0x17000, 0x187F7, 0x18800, 0x18CD5, 0x18CFF, 0x18D08, 0x1AFF0, 0x1AFF3, 0x1AFF5, 0x1AFFB,
	0x1AFFD, 0x1AFFE, 0x1B000, 0x1B122, 0x1B132, 0x1B132, 0x1B150, 0x1B152, 0x1B155, 0x1B155, 0x1B164, 0x1B167,
	0x1B170, 0x1B2FB, 0x1D300, 0x1D356, 0x1D360, 0x1D376, 0x1F004, 0x1F004, 0x1F0CF, 0x1F0CF, 0x1F18E, 0x1F18E,
	0x1F191, 0x1F19A, 0x1F200, 0x1F202, 0x1F210, 0x1F23B, 0x1F240, 0x1F248, 0x1F250, 0x1F251, 0x1F260, 0x1F265,
	0x1F300, 0x1F320, 0x1F32D, 0x1F335, 0x1F337, 0x1F37C, 0x1F37E, 0x1F393, 0x1F3A0, 0x1F3CA, 0x1F3CF, 0x1F3D3,
	0x1F3E0, 0x1F3F0, 0x1F3F4, 0x1F3F4, 0x1F3F8, 0x1F43E, 0x1F440, 0x1F440, 0x1F442, 0x1F4FC, 0x1F4FF, 0x1F53D,
	0x1F54B, 0x1F54E, 0x1F550, 0x1F567, 0x1F57A, 0x1F57A, 0x1F595, 0x1F596, 0x1F5A4, 0x1F5A4, 0x1F5FB, 0x1F64F,
	0x1F680, 0x1F6C5, 0x1F6CC, 0x1F6CC, 0x1F6D0, 0x1F6D2, 0x1F6D5, 0x1F6D7, 0x1F6DC, 0x1F6DF, 0x1F6EB, 0x1F6EC,
	0x1F6F4, 0x1F6FC, 0x1F7E0, 0x1F7EB, 0x1F7F0, 0x1F7F0, 0x1F90C, 0x1F93A, 0x1F93C, 0x1F945, 0x1F947, 0x1F9FF,
	0x1FA70, 0x1FA7C, 0x1FA80, 0x1FA89, 0x1FA8F, 0x1FAC6, 0x1FACE, 0x1FADC, 0x1FADF, 0x1FAE9, 0x1FAF0, 0x1FAF8,
	0x20000, 0x2FFFD, 0x30000, 0x3FFFD,
}

-- columns a character takes: 0 (combining marks, joiners), 2 (wide) or 1
local function char_width(c)
	if (c >= 0x300 and c <= 0x36F) or (c >= 0x200B and c <= 0x200D) or (c >= 0xFE00 and c <= 0xFE0F) then
		return 0
	end
	local lo, hi = 1, #wide / 2
	while lo <= hi do
		local mid = math.floor((lo + hi) / 2)
		if c < wide[mid * 2 - 1] then
			hi = mid - 1
		elseif c > wide[mid * 2] then
			lo = mid + 1
		else
			return 2
		end
	end
	return 1
end

-- the columns text takes. An emoji joined to the one before it (U+200D), or a skin tone after one, adds none:
-- together they are one picture. pieces, when given, gets { text, columns } for each such unit.
local function measure(text, pieces)
	if not pieces and not text:find("[\128-\255]") then
		return #text
	end
	-- before: the width of the last character that takes columns
	local width, before, joined = 0, 0, false
	for char in text:gmatch("[^\128-\191][\128-\191]*") do
		local b = char:byte()
		local c = b < 0x80 and b or b < 0xE0 and b % 0x20 or b < 0xF0 and b % 0x10 or b % 0x08
		for i = 2, #char do
			c = c * 64 + char:byte(i) % 64
		end
		local w = char_width(c)
		if w == 2 and before == 2 and (joined or (c >= 0x1F3FB and c <= 0x1F3FF)) then
			w = 0
		end
		width = width + w
		before = w > 0 and w or before
		joined = c == 0x200D
		if pieces and w == 0 and #pieces > 0 then
			pieces[#pieces][1] = pieces[#pieces][1] .. char
		elseif pieces then
			pieces[#pieces + 1] = { char, w }
		end
	end
	return width
end

-- M.display_width(text): the columns text takes in a terminal, color escapes not counted
M.display_width = function(text)
	return measure((text:gsub("\27%[[%d;]*m", "")))
end

-- text cut to max columns, an ellipsis in place of what is left out: at the end, or in the middle (a path keeps
-- its start and its end). A color around the whole text stays around it.
local function shortened(text, max, middle)
	local open, inner, close = text:match("^(\27%[[%d;]*m)(.*)(\27%[0m)$")
	inner = inner or text
	if measure(inner) <= max then
		return text
	end
	local pieces = {}
	measure(inner, pieces)
	local tail_room = middle and math.floor((max - 1) / 2) or 0
	local first, last, room = 1, #pieces + 1, max - 1 - tail_room
	while pieces[first][2] <= room do
		room = room - pieces[first][2]
		first = first + 1
	end
	while pieces[last - 1][2] <= tail_room do
		last = last - 1
		tail_room = tail_room - pieces[last][2]
	end
	local out = {}
	for i = 1, first - 1 do
		out[#out + 1] = pieces[i][1]
	end
	out[#out + 1] = "…"
	for i = last, #pieces do
		out[#out + 1] = pieces[i][1]
	end
	return (open or "") .. table.concat(out) .. (close or "")
end

-- a token function whose text is cut to max columns (nil: kept whole) and padded to width (negative: on the
-- right)
local function padded(fn, width, max, middle)
	return function(p)
		local text = tostring(fn(p) or "")
		if max then
			text = shortened(text, max, middle)
		end
		local pad = string.rep(" ", math.abs(width) - M.display_width(text))
		return width < 0 and text .. pad or pad .. text
	end
end

-- the parts as one function(pathinfo) -> line: its body is a single concatenation, `p1 .. (p2(p) or "") .. ...`,
-- which saves a loop, a table and a call per path. nil for a format with too many parts for one (Lua allows a
-- function 60 upvalues).
local function compile_line(parts)
	if #parts == 0 or #parts > 50 then
		return nil
	end
	local names, terms = {}, {}
	for i, part in ipairs(parts) do
		names[i] = "p" .. i
		terms[i] = type(part) == "string" and names[i] or ("(%s(p) or '')"):format(names[i])
	end
	local list = table.concat(names, ", ")
	local source = ("local %s = ... return function(p) return '' .. %s end"):format(list, table.concat(terms, " .. "))
	return (loadstring or load)(source)(unpack(parts))
end

-- "8", "-8", "8.20" and ".20" of %name:8.20% -> width and max; nil for any other text
local function parse_spec(spec)
	local side, width, max = spec:match("^:(%-?)(%d*)%.?(%d*)$")
	if side == nil or #width > 3 or #max > 3 or (width == "" and (max == "" or side == "-")) then
		return nil
	end
	max = tonumber(max)
	if max == 0 or (spec:find(".", 1, true) and max == nil) then
		return nil
	end
	return (tonumber(width) or 0) * (side == "-" and -1 or 1), max
end

-- tokens cut in the middle: the start and the end of a path say more than its middle
local cut_middle = { path = true, dir = true, target = true }

M.compile_format = function(fmt)
	if compiled[fmt] then
		return compiled[fmt]
	end
	local fns = formatters()
	local parts, pos, from = {}, 1, 1
	while true do
		local s, e, token, spec = fmt:find("%%([a-z_]+)(:?%-?%d*%.?%d*)%%", from)
		-- "%size-5%" or "%size:%" is not a token: look again after its first "%"
		while s ~= nil and spec ~= "" and not parse_spec(spec) do
			s, e, token, spec = fmt:find("%%([a-z_]+)(:?%-?%d*%.?%d*)%%", s + 1)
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
		local width, max = parse_spec(spec)
		parts[#parts + 1] = width and padded(fns[token], width, max, cut_middle[token]) or fns[token]
		if stat_tokens[token] then
			parts.needs_stat = true
			parts.needs_own = parts.needs_own or token == "mode" or token == "owner"
		elseif token == "score" then
			parts.needs_score = true
		end
		pos, from = e + 1, e + 1
	end
	if pos <= #fmt then
		parts[#parts + 1] = fmt:sub(pos)
	end
	parts.line = compile_line(parts)
	compiled[fmt] = parts
	return parts
end

-- token output is inserted as is (no gsub replacement strings, so "%" in a name survives)
M.format_path = function(pathinfo, user_config)
	local fmt = require("prettypath.opts").format
	if user_config ~= nil and user_config.format ~= nil then
		fmt = user_config.format
	end
	return M.render(M.compile_format(fmt), pathinfo)
end

-- M.render(parts, pathinfo): the line for a compiled format
M.render = function(parts, pathinfo)
	if parts.line then
		return parts.line(pathinfo)
	end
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
	return require("prettypath.inspect").inspect(obj)
end

return M
