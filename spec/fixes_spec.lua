-- 0.10.0 fixes: --output_stats counts, %create%, icon case, write errors, --base forms, HOME, --time_format,
-- unreadable symlink targets, icon-report
local function strip(s)
	return (s:gsub("\27%[[0-9;]*m", ""))
end

local function sh_quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- run a shell command; returns stdout, stderr and the exit code
local function run(cmd)
	local out, err = os.tmpname(), os.tmpname()
	local r1, _, r3 = os.execute("( " .. cmd .. " ) > " .. out .. " 2> " .. err)
	local code = type(r1) == "number" and math.floor(r1 / 256) or r3
	local o, e = io.open(out):read("*a"), io.open(err):read("*a")
	os.remove(out)
	os.remove(err)
	return o, e, code
end

local CLI = "env -u NO_COLOR -u PRETTYPATH_COLORS ${LUA:-lua} "
	.. sh_quote(io.popen("pwd"):read("*l") .. "/bin/prettypath.lua")
	.. " "

-- the CLI on input bytes, colors stripped
local function cli(args, input)
	local out, err, code = run("printf %s " .. sh_quote(input) .. " | " .. CLI .. args)
	return strip(out), err, code
end

describe("--output_stats with missing files", function()
	it("counts every path", function()
		local _, err = cli("--output_stats --stat_file=true", "/nonexistent/a.zz\n/nonexistent/b.zz\n/etc\n/etc/\n")
		assert.are.equal("4", err:match("Total:%s+(%S+)"))
		assert.are.equal("2", err:match("Missing:%s+(%S+)"))
		assert.are.equal("50%", err:match("Percentage:%s+(%S+)"))
	end)
end)

describe("%create%", function()
	it("is the birth time, which a chmod does not change", function()
		local utils = require("prettypath.utils")
		local uv = require("luv")
		local real = uv.fs_stat
		local fake = { mtime = { sec = 3 }, ctime = { sec = 2 }, atime = { sec = 4 }, size = 0, type = "file" }
		uv.fs_stat = function()
			return fake
		end
		fake.birthtime = { sec = 1 }
		local born = utils.file_stat("x").btime
		-- a filesystem without birth times
		fake.birthtime = { sec = 0 }
		local unknown = utils.file_stat("x").btime
		fake.birthtime = nil
		local none = utils.file_stat("x").btime
		uv.fs_stat = real
		assert.are.same({ 1, 2, 2 }, { born, unknown, none })
	end)
end)

describe("icon lookup", function()
	local devicons = require("prettypath.devicons")
	require("prettypath")

	it("falls back to the lowercase name and extension", function()
		assert.are.same(devicons.get("x.jpg"), devicons.get("x.JPG"))
		assert.are.same(devicons.get("x.md"), devicons.get("notes.MD"))
		assert.are.same(devicons.get("dockerfile"), devicons.get("DOCKERFILE"))
	end)

	it("still prefers an exact entry", function()
		local icons = devicons.get_icons()
		assert.are.equal(icons.R, devicons.get("x.R"))
		assert.are.equal(icons.Makefile, devicons.get("Makefile"))
		assert.are.equal(icons[""], devicons.get("x.ZZUNKNOWN"))
		assert.are.equal(icons[""], devicons.get("plain"))
	end)
end)

describe("write errors", function()
	it("exit 1 with a message", function()
		if not io.open("/dev/full") then
			pending("no /dev/full")
			return
		end
		for _, args in ipairs({ "", "--line-buffered " }) do
			local _, err, code = run("echo /etc/hosts | " .. CLI .. args .. "> /dev/full")
			assert.are.equal(1, code)
			assert.is_truthy(err:match("^prettypath: write error: "), err)
		end
	end)

	it("a closed pipe is not one", function()
		local out, err = run("seq 100000 2> /dev/null | " .. CLI .. "--color=never --format=%name% | head -1")
		assert.are.equal("1\n", out)
		assert.are.equal("", err)
		-- SIGPIPE ignored: the write fails with EPIPE instead
		out, err = run("trap '' PIPE; seq 100000 2> /dev/null | " .. CLI .. "--color=never --format=%name% | sed 1q")
		assert.are.equal("1\n", out)
		assert.are.equal("", err)
	end)
end)
