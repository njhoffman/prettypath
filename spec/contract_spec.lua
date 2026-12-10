-- docs/contract.md: what fzx relies on, with the exact command lines it runs
local function strip(s)
	return (s:gsub("\27%[[0-9;]*m", ""))
end

local function cli(args, input, env)
	local inp, out = os.tmpname(), os.tmpname()
	local f = io.open(inp, "wb")
	f:write(input)
	f:close()
	local cmd = "env -u NO_COLOR -u PRETTYPATH_COLORS " .. (env or "") .. " ${LUA:-lua} bin/prettypath.lua "
	os.execute(cmd .. args .. " < " .. inp .. " > " .. out .. " 2> /dev/null")
	local o = io.open(out, "rb"):read("*a")
	os.remove(inp)
	os.remove(out)
	return o
end

local PRETTY = "--format='%path%\t%icon% %dir%%name%' "
local FIELD = "--field=-1 --format='%icon% %dir%%name%' "

describe("the fzx contract", function()
	it("one line per line, in order, with %path% exact but for a trailing /", function()
		local input = { "/b", "/a/", "", "/x y/50%.txt", "/e\27[31m", "a/b", "/b" }
		local out, n = strip(cli(PRETTY, table.concat(input, "\n") .. "\n")), 0
		for line in out:gmatch("([^\n]*)\n") do
			n = n + 1
			local want = strip(input[n]):gsub("(.)/$", "%1")
			assert.are.equal(want, line:match("^([^\t]*)"))
		end
		assert.are.equal(#input, n)
	end)

	it("marks a directory alike by a trailing / and by --dirs", function()
		for _, name in ipairs({ "/q/zz", "/q/.git", "/q/src" }) do
			local slash = cli(PRETTY, name .. "/\n")
			assert.are.equal(slash, cli(PRETTY .. "--dirs", name .. "\n"))
			assert.are_not.equal(slash, cli(PRETTY, name .. "\n"))
		end
	end)

	it("shows paths relative to --base, the base by its name, and HOME as ~", function()
		local function shown(path, args)
			return strip(cli(PRETTY .. (args or ""), path .. "\n", "HOME=/h/me")):match("\t%S+%s+(.-)\n$")
		end
		assert.are.equal("a/b.lua", shown("/r/a/b.lua", "--base=/r"))
		assert.are.equal("r", shown("/r/", "--base=/r"))
		assert.are.equal("~/a/b.lua", shown("/h/me/a/b.lua"))
	end)

	it("--field=-1 decorates the last field, which stays one field", function()
		local out = strip(cli(FIELD, "7\t/q/a/\tx\t/q/a/\n"))
		assert.are.equal("7\t/q/a/\tx\t", out:match("^(.*\t)"))
		assert.is_truthy(out:match("\t%S+%s+/q/a\n$"), out)
	end)

	it("colors into a pipe, not under NO_COLOR, and survives a bad PRETTYPATH_COLORS", function()
		local colored = cli(PRETTY, "/q/a.lua\n")
		assert.is_truthy(colored:find("\27[38;2;", 1, true))
		assert.is_nil(cli(PRETTY, "/q/a.lua\n", "NO_COLOR=1"):find("\27", 1, true))
		assert.are.equal(colored, cli(PRETTY, "/q/a.lua\n", "PRETTYPATH_COLORS=nope"))
	end)

	it("does not stat for its formats", function()
		local utils = require("prettypath.utils")
		assert.is_nil(utils.compile_format("%path%\t%icon% %dir%%name%").needs_stat)
		assert.is_nil(utils.compile_format("  %icon% %dir%%name%").needs_stat)
	end)
end)
