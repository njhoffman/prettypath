-- 0.11.1: what is read (bad input, NULs, ~ and ./ paths) and how unsafe names print
local function sh_quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- run a shell command; returns stdout, stderr and the exit code
local function run(cmd)
	local out, err = os.tmpname(), os.tmpname()
	local r1, _, r3 = os.execute("( " .. cmd .. " ) > " .. out .. " 2> " .. err)
	local code = type(r1) == "number" and math.floor(r1 / 256) or r3
	local o, e = io.open(out, "rb"):read("*a"), io.open(err):read("*a")
	os.remove(out)
	os.remove(err)
	return o, e, code
end

local CLI = "env -u NO_COLOR -u PRETTYPATH_COLORS ${LUA:-lua} "
	.. sh_quote(io.popen("pwd"):read("*l") .. "/bin/prettypath.lua")
	.. " --color=never "

-- the CLI on raw input bytes
local function cli(args, input)
	local inp = os.tmpname()
	local f = io.open(inp, "wb")
	f:write(input)
	f:close()
	local out, err, code = run(CLI .. args .. " < " .. inp)
	os.remove(inp)
	return out, err, code
end

describe("characters that reorder text", function()
	it("show as ? in the name and directory, not in %path%", function()
		local rlo, isolate, separator = "\226\128\174", "\226\129\166", "\226\128\168"
		local line = "/d" .. isolate .. "/uni" .. rlo .. "gnp" .. separator .. "\216\156.exe"
		assert.are.equal("/d?/uni?gnp??.exe|" .. line .. "\n", cli("--format='%dir%%name%|%path%'", line .. "\n"))
	end)

	it("other characters with the same first bytes stay", function()
		-- a dash, an ellipsis, a joined emoji, a euro sign and Arabic letters
		local name = "a–b…👩‍💻€عربي.md"
		assert.are.equal(name .. "\n", cli("--format=%name%", name .. "\n"))
	end)
end)
