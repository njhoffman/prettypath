-- scripts/readme-usage.lua (make readme): write the help, at 100 columns and without colors, into README.md
-- between its usage markers. spec/readme_spec.lua fails when the two differ.
package.path = "./?.lua;" .. package.path
local cli = require("prettypath.cli")

local START, STOP = "<!-- usage: make readme writes this block from prettypath/cli.lua -->", "<!-- /usage -->"

local f = assert(io.open("README.md"))
local readme = f:read("*a")
f:close()
local s = readme:find(START, 1, true)
local e = readme:find(STOP, 1, true)
assert(s and e and e > s, "README.md: no usage markers")
local block = START .. "\n\n```\n" .. cli.help(nil, { width = 100, color = false }) .. "```\n\n"
local out = readme:sub(1, s - 1) .. block .. readme:sub(e)
if out ~= readme then
	f = assert(io.open("README.md", "w"))
	f:write(out)
	f:close()
	print("README.md: usage block updated")
end
