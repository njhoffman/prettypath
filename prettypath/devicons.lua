local iconmap = require("prettypath.iconmap")

-- icons: entries merged over iconmap; aliases: key -> the key of an entry (after the merge) whose icon and
-- color it reuses, under its own name. An alias to a missing entry is an error, so a renamed donor shows up.
-- directories: lowercase directory name -> the glyph shown for it, in the folder icon's color.
local directory_icons = {}
local override = function(icons, filetypes, aliases, directories)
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
	for k, glyph in pairs(directories or {}) do
		directory_icons[k] =
			{ icon = glyph, color = folder.color, cterm_color = folder.cterm_color, name = "Directory." .. k }
	end
end

local match_icon = function(name, path_type)
	local icons = iconmap.icons
	if path_type == "directory" then
		return directory_icons[name:lower()] or icons["/"]
	end
	local ext = name:match("^.*%.(.*)$") or ""
	local icon_data = icons[name] or (ext ~= "" and icons[ext])
	if icon_data then
		return icon_data
	end
	-- then without regard to case (IMG_1.JPG, notes.MD); exact entries (R, Makefile) came first
	name, ext = name:lower(), ext:lower()
	return icons[name] or (ext ~= "" and icons[ext]) or icons[""]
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
}
