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

describe("input that cannot be read", function()
	it("is an error with a message and exit 1, with and without -0", function()
		for _, args in ipairs({ "", "-0 " }) do
			local out, err, code = run(CLI .. args .. "< /")
			assert.are.same({ "", 1 }, { out, code })
			assert.is_truthy(err:match("^prettypath: read error: [^\n]*directory[^\n]*\n$"), err)
		end
	end)

	it("a closed stdin or stdout too", function()
		-- without env, which opens closed streams on /dev/null
		local bare = "${LUA:-lua} bin/prettypath.lua "
		local _, err, code = run(bare .. "<&-")
		assert.are.same({ "prettypath: read error: Bad file descriptor\n", 1 }, { err, code })
		_, err, code = run("echo a | " .. bare .. ">&-")
		assert.are.same({ "prettypath: write error: Bad file descriptor\n", 1 }, { err, code })
	end)
end)

describe("line mode", function()
	it("keeps a line with NULs whole", function()
		assert.are.equal("a.lua?b.lua?\nc\n", (cli("--format=%name%", "a.lua\0b.lua\0\nc\n")))
	end)

	it("reads lines across the read buffer, empty lines and a last line without a newline", function()
		local long = ("x"):rep(150000)
		assert.are.equal(long .. "\n\n\nlast\n", (cli("--format=%name%", long .. "\n\n\nlast")))
	end)

	it("shows a row of a slow source as it comes with --line-buffered, with -0 too", function()
		for _, case in ipairs({ { "", "\\n" }, { "-0 ", "\\0" } }) do
			-- the first row is out while the source is still open: head ends the pipeline before the sleep does
			local start = os.time()
			local source = "(printf 'a.lua" .. case[2] .. "'; exec sleep 20) & sleep 1; kill $! 2> /dev/null"
			local out = run("(" .. source .. ") | " .. CLI .. case[1] .. "--line-buffered --format=%name% | head -c 5")
			assert.are.equal("a.lua", out)
			assert.is_true(os.time() - start < 10)
		end
	end)
end)

describe("paths", function()
	it("under ~ are looked up in HOME, and printed as given", function()
		local home = os.tmpname()
		os.remove(home)
		run("mkdir -p " .. home .. "/d && printf 12345 > " .. home .. "/d/f && ln -s f " .. home .. "/d/link")
		local format = "--format='%path% %size% %target%|'"
		local out = run("cd / && printf '~/d/f\\n~/d/link\\n~/none\\n' | HOME=" .. home .. " " .. CLI .. format)
		local dirs = run("cd / && printf '~\\n~/d\\n~x\\n' | HOME=" .. home .. " " .. CLI .. "--format='%path% %mode%'")
		run("rm -r " .. home)
		assert.are.equal("~/d/f 5 B |\n~/d/link 5 B f|\n~/none - -|\n", out)
		assert.is_truthy(dirs:match("^~ d%S+\n~/d d%S+\n~x %-\n$"), dirs)
	end)

	it("with ./ and more slashes stay relative", function()
		assert.are.equal("a.lua\nb/c\n/d\n", (cli("--format='%dir%%name%'", ".//a.lua\n.///b/c\n/d\n")))
	end)
end)

describe("--field", function()
	it("takes whole decimal numbers only", function()
		for _, bad in ipairs({ "inf", "nan", "0x2", "1.0", "1e1", "0", "-0", "+1" }) do
			local _, err, code = cli("--field=" .. bad, "a\n")
			assert.are.equal(2, code, bad)
			assert.is_truthy(err:find("--field takes a field number", 1, true), bad)
		end
		assert.are.equal("a\tc\n", (cli("--field=-1 --format=%name%", "a\t/b/c\n")))
	end)
end)
