-- scripts/demo.lua (make demo): each path on stdin printed with every format token, to look at in a terminal
package.path = "./?.lua;" .. package.path
local prettypath = require("prettypath")
local cli = require("prettypath.cli")

for path in io.lines() do
	print("\n" .. prettypath.pretty_path(path, { format = "%icon% %dir%%name%", stat_file = true }))
	for _, token in ipairs(cli.tokens) do
		local name = "%" .. token[1] .. "%"
		print(("  %-14s %s"):format(name, prettypath.pretty_path(path, { format = name })))
	end
end
