-- LS_COLORS for file names (--colors=name:ls): the codes ls would color a name with. Loaded only when asked for.
local utils = require("prettypath.utils")
local types, endings, others = {}, {}, {}

for key, codes in (os.getenv("LS_COLORS") or ""):gmatch("([^:=]+)=([%d;]+)") do
	local pattern = key:match("^%*(.+)$")
	if pattern == nil then
		types[key] = codes
	elseif pattern:sub(1, 1) == "." then
		endings[pattern] = codes
		endings[pattern:lower()] = endings[pattern:lower()] or codes
	else
		-- "*README", "*rc": any end of a name, by its last byte
		local last = pattern:sub(-1)
		others[last] = others[last] or {}
		table.insert(others[last], { pattern, codes })
	end
end
-- the longest pattern that fits wins
for _, list in pairs(others) do
	table.sort(list, function(a, b)
		return #a[1] > #b[1]
	end)
end

local stat_types = { fifo = "pi", socket = "so", block = "bd", char = "cd" }

-- codes(p): the SGR codes for a path ({ name, type, stat_type, mode }), or nil when LS_COLORS says nothing about
-- it. Types other than a directory are known only with a stat.
local function codes(p)
	if p.type == "directory" then
		return types.di
	elseif stat_types[p.stat_type] then
		return types[stat_types[p.stat_type]]
	end
	-- as ls: an executable before its extension
	if types.ex and p.stat_type == "file" and utils.executable(p.mode) then
		return types.ex
	end
	local name = p.name
	for _, entry in ipairs(others[name:sub(-1)] or {}) do
		if name:sub(-#entry[1]) == entry[1] then
			return entry[2]
		end
	end
	local dot = name:find(".", 1, true)
	while dot do
		local ending = name:sub(dot)
		local found = endings[ending] or endings[ending:lower()]
		if found then
			return found
		end
		dot = name:find(".", dot + 1, true)
	end
	return types.fi
end

return { codes = codes }
