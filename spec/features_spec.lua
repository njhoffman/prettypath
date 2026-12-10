-- 0.10.0 features: --colors, directory icons, control characters, column widths, %ext% %stem% %mode% %owner% %target%
local function strip(s)
	return (s:gsub("\27%[[0-9;]*m", ""))
end

local function sh_quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- the CLI on input bytes; returns stdout (raw), stderr and the exit code
local function cli(args, input, env)
	local inp, out, err = os.tmpname(), os.tmpname(), os.tmpname()
	local f = io.open(inp, "wb")
	f:write(input)
	f:close()
	local r1, _, r3 = os.execute(
		"env -u NO_COLOR -u PRETTYPATH_COLORS "
			.. (env or "")
			.. " ${LUA:-lua} bin/prettypath.lua "
			.. args
			.. " < "
			.. inp
			.. " > "
			.. out
			.. " 2> "
			.. err
	)
	local code = type(r1) == "number" and math.floor(r1 / 256) or r3
	local o, e = io.open(out, "rb"):read("*a"), io.open(err):read("*a")
	os.remove(inp)
	os.remove(out)
	os.remove(err)
	return o, e, code
end

local function red(text)
	return "\27[38;2;255;0;0m" .. text .. "\27[0m"
end

describe("--colors", function()
	it("sets a color by name, none printing plain, the rest unchanged", function()
		local default = cli("--format=%name%", "/a/b\n")
		assert.are.equal(red("/a/") .. "|b\n", (cli("--colors=dir:#FF0000,name:none --format='%dir%|%name%'", "/a/b\n")))
		assert.are.equal(default, (cli("--colors=dir:#ff0000 --format=%name%", "/a/b\n")))
	end)

	it("reads PRETTYPATH_COLORS, which the option wins over", function()
		assert.are.equal(red("b") .. "\n", (cli("--format=%name%", "b\n", "PRETTYPATH_COLORS=name:#ff0000")))
		local both = cli("--colors=name:#ff0000 --format='%dir%%name%'", "a/b\n", "PRETTYPATH_COLORS=name:none,dir:none")
		assert.are.equal("a/" .. red("b") .. "\n", both)
	end)

	it("rejects a bad spec; a bad environment is only a warning", function()
		for _, bad in ipairs({ "nope:#ff0000", "name:red", "name", "name:#fff" }) do
			local out, err, code = cli("--colors=" .. bad, "a\n")
			assert.are.equal("", out)
			assert.is_truthy(err:match("%-%-colors takes"), err)
			assert.are.equal(2, code)
		end
		local out, err, code = cli("--color=never --format=%name%", "a\n", "PRETTYPATH_COLORS=x")
		assert.are.equal("a\n", out)
		assert.is_truthy(err:match("PRETTYPATH_COLORS ignored"), err)
		assert.are.equal(0, code)
	end)
end)

describe("directory icons", function()
	local devicons = require("prettypath.devicons")
	require("prettypath")

	it("has one for a known name, without regard to case, in the folder color", function()
		local git, folder = devicons.get(".git", "directory"), devicons.get("zzz", "directory")
		assert.are.equal("Directory", folder.name)
		assert.are_not.equal(folder.icon, git.icon)
		assert.are.equal(folder.color, git.color)
		assert.are.equal(devicons.get("downloads", "directory"), devicons.get("Downloads", "directory"))
	end)

	it("is for directories only", function()
		assert.are.equal("Default", devicons.get("downloads", "file").name)
	end)

	it("has one character per glyph", function()
		for k, glyph in pairs(require("prettypath.override").directories) do
			assert.are.equal(1, require("prettypath.utils").display_width(glyph), k)
			assert.are.equal(k:lower(), k)
		end
	end)
end)

describe("control characters", function()
	it("show as ? in the name and directory, not in %path%", function()
		local out = cli("--color=never --format='%dir%%name%|%path%'", "/a\27[31m/b\tc\127\194\155é\n")
		assert.are.equal("/a?[31m/b?c??é|/a\27[31m/b\tc\127\194\155é\n", out)
	end)

	it("a CR at the end of a line is dropped, and kept with -0", function()
		assert.are.equal("x.lua|lua\n", (cli("--color=never --format='%path%|%ext%'", "x.lua\r\n")))
		assert.are.equal("x.lua\r\0", (cli("-0 --format=%path%", "x.lua\r\0")))
	end)
end)

describe("column widths", function()
	local function fmt(f, path)
		return (cli("--color=never --format='" .. f .. "|'", path .. "\n"):gsub("\n$", ""))
	end

	it("pad right- and left-aligned, and keep longer text", function()
		assert.are.equal("  ab|", fmt("%name:4%", "ab"))
		assert.are.equal("ab  |", fmt("%name:-4%", "ab"))
		assert.are.equal("abcde|", fmt("%name:4%", "abcde"))
	end)

	it("count columns, not bytes or escapes", function()
		assert.are.equal("  é|", fmt("%name:3%", "é"))
		assert.are.equal(" 日本|", fmt("%name:5%", "日本"))
		local out = cli("--format='%name:4%|'", "ab\n")
		assert.are.equal("  ab|\n", strip(out))
		assert.are_not.equal(strip(out), out)
	end)

	it("work with the metadata tokens, which still stat", function()
		assert.are.equal("       -|", fmt("%size:8%", "/nonexistent/x"))
		assert.are.equal(10, #fmt("%mode:9%", "/etc/hosts") - 1)
	end)

	it("leave other text with a % literal", function()
		assert.are.equal("%size-5%x|", fmt("%size-5%%name%", "x"))
		assert.are.equal("%size:%x|", fmt("%size:%%name%", "x"))
	end)

	it("reject an unknown token", function()
		local _, err, code = cli("--format=%nope:5%", "x\n")
		assert.is_truthy(err:match("unknown format token"))
		assert.are.equal(2, code)
	end)
end)

describe("tokens", function()
	local dir

	setup(function()
		dir = os.tmpname()
		os.remove(dir)
		local d = sh_quote(dir)
		os.execute("mkdir -p " .. d .. "/sub && : > " .. d .. "/a.tar.gz && chmod 4750 " .. d .. "/a.tar.gz")
		os.execute("cd " .. d .. " && ln -s a.tar.gz link && ln -s nowhere broken && chmod 1777 sub")
	end)

	teardown(function()
		os.execute("rm -rf " .. sh_quote(dir))
	end)

	local function fmt(f, path, args)
		return (cli("--color=never " .. (args or "") .. " --format='" .. f .. "'", path .. "\n"):gsub("\n$", ""))
	end

	it("%ext% and %stem%", function()
		assert.are.equal("gz|a.tar", fmt("%ext%|%stem%", "/x/a.tar.gz"))
		assert.are.equal("|.bashrc", fmt("%ext%|%stem%", "/x/.bashrc"))
		assert.are.equal("|conf.d", fmt("%ext%|%stem%", "/x/conf.d/"))
	end)

	it("%mode%", function()
		assert.are.equal("-rwsr-x---", fmt("%mode%", dir .. "/a.tar.gz"))
		assert.are.equal("drwxrwxrwt", fmt("%mode%", dir .. "/sub"))
		assert.are.equal("-", fmt("%mode%", dir .. "/none"))
	end)

	it("%owner%", function()
		assert.are.equal("root", fmt("%owner%", "/etc/passwd"))
		assert.are.equal("-", fmt("%owner%", "/etc/passwd", "--stat_file=false"))
	end)

	it("%target%", function()
		assert.are.equal("a.tar.gz", fmt("%target%", dir .. "/link"))
		assert.are.equal("nowhere", fmt("%target%", dir .. "/broken"))
		assert.are.equal("", fmt("%target%", dir .. "/a.tar.gz"))
		assert.are.equal("-", fmt("%target%", dir .. "/none"))
	end)

	it("%size% of a directory is -", function()
		assert.are.equal("-|0 B", fmt("%size%", dir .. "/sub") .. "|" .. fmt("%size%", dir .. "/a.tar.gz"))
	end)
end)

describe("icons for common types", function()
	it("are found", function()
		local devicons = require("prettypath.devicons")
		require("prettypath")
		for _, f in ipairs({ "a.pyx", "a.f90", "a.f", "a.whl", "WHEEL", "Justfile", "go.mod", "a.npy", "a.vcxproj" }) do
			assert.are_not.equal("Default", devicons.get(f).name, f)
		end
	end)
end)
