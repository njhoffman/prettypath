local iconmap = require("prettypath.iconmap")
-- what nvim-web-devicons has and iconmap and override lack; a file name (names) or the end of one (extensions)
local web = require("prettypath.webicons")

-- icons: entries merged over iconmap; aliases: key -> the key of an entry (after the merge) whose icon and
-- color it reuses, under its own name. An alias to a missing entry is an error, so a renamed donor shows up.
-- directories: lowercase directory name -> the glyph shown for it, in the folder icon's color.
-- prefixes: lowercase file names that keep their icon with more after a dot (Dockerfile.dev).
local directory_icons = {}
local prefixes = {}
local override = function(icons, filetypes, aliases, directories, prefix_names)
	for _, name in ipairs(prefix_names or {}) do
		prefixes[name] = true
	end
	for k, v in pairs(icons or {}) do
		iconmap.icons[k] = v
	end
	for k, v in pairs(filetypes or {}) do
		iconmap.filetypes[k] = v
	end
	for k, donor in pairs(aliases or {}) do
		local d = iconmap.icons[donor]
		if d == nil then
			error("icon alias " .. k .. " -> " .. donor .. ": no such icon", 0)
		end
		iconmap.icons[k] = { icon = d.icon, color = d.color, cterm_color = d.cterm_color, double = d.double, name = k }
	end
	local folder = iconmap.icons["/"]
	folder.folder = true
	for k, glyph in pairs(directories or {}) do
		directory_icons[k] =
			{ icon = glyph, color = folder.color, cterm_color = folder.cterm_color, name = "Directory." .. k, folder = true }
	end
end

-- the entry for key as written, then in lowercase (IMG_1.JPG, notes.MD; exact entries such as R come first)
local function lookup(key, extra)
	local icons = iconmap.icons
	local found = icons[key] or extra[key]
	if found then
		return found
	end
	key = key:lower()
	return icons[key] or extra[key]
end

-- the entry for the longest end of name after a dot: test.ts, then ts, for foo.test.ts
local function by_extension(name)
	local dot = name:find(".", 1, true)
	while dot and dot < #name do
		local found = lookup(name:sub(dot + 1), web.extensions)
		if found then
			return found
		end
		dot = name:find(".", dot + 1, true)
	end
end

local match_icon = function(name, path_type)
	local icons = iconmap.icons
	if path_type == "directory" then
		return directory_icons[name:lower()] or icons["/"]
	end
	-- "" is the default icon's key
	local found = name ~= "" and (lookup(name, web.names) or by_extension(name))
	if found then
		return found
	end
	-- Dockerfile.dev, .env.local: the name before its first dot, for a dotfile or one of the known file names
	local before = name:match("^(%.?[^.]+)%.")
	if before and (before:byte() == 46 or prefixes[before:lower()]) then
		found = lookup(before, web.names)
	end
	-- libx.so.6, server.log.1: numbers at the end are versions
	local versioned = name:match("^(.+)%.%d+$")
	while not found and versioned do
		found = by_extension(versioned)
		versioned = versioned:match("^(.+)%.%d+$")
	end
	return found or icons[""]
end

-- User overrides, `KEY GLYPH [#RRGGBB]` per line (`#` starts a comment line). KEY is an extension or a file name,
-- in any case, or a directory name ending in "/"; without a color the present one stays. Applied over
-- everything else; returns the messages for the lines it cannot use, or nil when there is no file.
local function load_user(path)
	local f = io.open(path)
	if f == nil then
		return nil
	end
	local errors, n = {}, 0
	for line in f:lines() do
		n = n + 1
		line = line:gsub("\r$", "")
		if line:find("%S") and not line:find("^%s*#") then
			local key, glyph, color = line:match("^%s*(%S+)%s+(%S+)%s*(%S*)%s*$")
			local hex = color and color:match("^#?(%x%x%x%x%x%x)$")
			if key == nil or glyph:find("%c") or #glyph > 32 or not (hex or color == "") then
				errors[#errors + 1] = path .. ":" .. n .. ": not KEY GLYPH [#RRGGBB]"
			else
				local dir = #key > 1 and key:match("^(.+)/$")
				local now = dir and match_icon(dir, "directory") or key == "/" and iconmap.icons["/"] or match_icon("x." .. key)
				local entry = { icon = glyph, color = hex and "#" .. hex:lower() or now.color, name = "User." .. key }
				entry.cterm_color = not hex and now.cterm_color or nil
				entry.own_color = hex ~= nil
				entry.folder = dir ~= nil or key == "/"
				key = (dir or key):lower()
				if dir then
					directory_icons[key] = entry
				else
					for _, entries in ipairs({ iconmap.icons, web.names, web.extensions }) do
						for k in pairs(entries) do
							if k:lower() == key then
								entries[k] = entry
							end
						end
					end
					iconmap.icons[key] = entry
				end
			end
		end
	end
	f:close()
	return errors
end

return {
	get = function(...)
		return match_icon(...)
	end,
	get_by_filetype = function(ft)
		local name = iconmap.filetypes[ft]
		return match_icon(name or "")
	end,
	get_icons = function()
		return iconmap.icons
	end,
	override = override,
	load_user = load_user,
}
