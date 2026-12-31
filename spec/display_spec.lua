-- 0.13.0: --theme, icon and folder colors, name:ls, widths that cut, icons by type, per-call options and
-- switch values as separate arguments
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
	.. " "

local prettypath = require("prettypath")
local utils = require("prettypath.utils")

local function hex(color)
	local r, g, b = color:match("#(%x%x)(%x%x)(%x%x)")
	return ("38;2;%d;%d;%dm"):format(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
end

-- the CLI on lines, with variables set for it
local function cli(args, lines, env)
	return run("printf '%b' " .. sh_quote(lines) .. " | " .. (env or "") .. " " .. CLI .. args)
end

describe("switch values", function()
	it("can be the next argument", function()
		assert.are.equal("lua\n", (cli("--color never --format %ext%", "a.lua\\n")))
		assert.are.equal("a\tb.lua\n", (cli("--color never --field -1 --format %name%", "a\\t/x/b.lua\\n")))
	end)

	it("are still needed, and a switch is not one", function()
		for _, args in ipairs({ "--format", "--base --dirs" }) do
			local _, err, code = cli(args, "a\\n")
			assert.are.equal(2, code)
			assert.is_truthy(err:find("needs a value", 1, true), err)
		end
	end)

	it("never belong to a flag", function()
		local _, err, code = cli("--dirs true", "a\\n")
		assert.are.equal(2, code)
		assert.is_truthy(err:find("unexpected argument 'true'", 1, true), err)
	end)
end)

describe("--colors icon and folder", function()
	it("color all icons, and directories on their own", function()
		local format = "--format=%icon% "
		local out = cli(format .. "--colors=icon:#010203", "a.lua\\nsrc/\\n")
		assert.are.same({ hex("#010203"), hex("#010203") }, { out:match("%[([%d;]+m).-%[0m\n.-%[([%d;]+m)") })
		out = cli(format .. "--colors=icon:none,folder:#040506", "a.lua\\nsrc/\\nx/\\n")
		assert.is_nil(out:match("^[^\n]*"):find("\27", 1, true))
		assert.are.equal(2, select(2, out:gsub("38;2;4;5;6m", "")))
		out = cli(format .. "--colors=folder:none", "a.lua\\nsrc/\\n")
		assert.are.equal(1, select(2, out:gsub("38;2;", "")))
	end)
end)

describe("--theme", function()
	-- WCAG contrast with white of an "r;g;b" color
	local function contrast(rgb)
		local sum = 0
		local weights = { 0.2126, 0.7152, 0.0722 }
		local i = 0
		for v in rgb:gmatch("%d+") do
			i = i + 1
			v = v / 255
			sum = sum + weights[i] * (v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4)
		end
		return 1.05 / (sum + 0.05)
	end

	it("light makes every icon and text color readable on white", function()
		local names = {}
		for key in pairs(require("prettypath.devicons").get_icons()) do
			if key:match("^%w+$") then
				names[#names + 1] = "x." .. key
			end
		end
		local out = cli("--theme=light", table.concat(names, "\\n") .. "\\n/a/b\\n")
		local seen = 0
		for rgb in out:gmatch("38;2;(%d+;%d+;%d+)m") do
			seen = seen + 1
			assert.is_true(contrast(rgb) >= 3, rgb)
		end
		assert.is_true(seen > #names)
	end)

	it("leaves chosen colors alone, in any order, and its variable loses to the switch", function()
		local want = hex("#eeeeee")
		assert.is_truthy(cli("--colors=name:#eeeeee --theme=light --format=%name%", "a\\n"):find(want, 1, true))
		assert.is_truthy(cli("--theme=light --colors=name:#eeeeee --format=%name%", "a\\n"):find(want, 1, true))
		local env = "PRETTYPATH_THEME=light"
		assert.is_truthy(cli("--format=%name%", "a\\n", env):find(hex("#1f6391"), 1, true))
		assert.is_truthy(cli("--theme=dark --format=%name%", "a\\n", env):find(hex("#4489bb"), 1, true))
	end)

	it("an unknown one is an error, or a warning from the variable", function()
		assert.are.equal(2, select(3, cli("--theme=blue", "a\\n")))
		local out, err, code = cli("--format=%name%", "a\\n", "PRETTYPATH_THEME=blue")
		assert.are.same({ 0, true }, { code, out:find(hex("#4489bb"), 1, true) ~= nil })
		assert.is_truthy(err:match("^prettypath: PRETTYPATH_THEME ignored: "), err)
	end)
end)

describe("--colors=name:ls", function()
	local env = "LS_COLORS='*.md=31:di=34:ex=32:fi=0:*Makefile=33:*.tar.gz=35:*.gz=36:bad=x\27y'"

	it("takes the name's color from LS_COLORS", function()
		local out = cli("--colors=name:ls --format=%name%", "a.md\\nB.MD\\nGNUMakefile\\nx/\\ny.tar.gz\\ny.gz\\nz\\n", env)
		local got = {}
		for codes in out:gmatch("\27%[([%d;]+)m[^\27]+") do
			if codes ~= "0" or #got == 6 then
				got[#got + 1] = codes
			end
		end
		assert.are.same({ "31", "31", "33", "34", "35", "36", "0" }, got)
	end)

	it("knows executables with a stat, and falls back to the name color", function()
		local out = cli("--stat_file=true --colors=name:ls --format=%name%", "scripts/icon-report.sh\\n", env)
		local mode = require("luv").fs_stat("scripts/icon-report.sh").mode
		assert.are.equal(utils.executable(mode) and "32" or "0", out:match("^\27%[(%d+)m"))
		out = cli("--colors=name:ls --format=%name%", "z\\n", "LS_COLORS=")
		assert.is_truthy(out:find(hex("#4489bb"), 1, true))
	end)

	it("is for the name only", function()
		assert.are.equal(2, select(3, cli("--colors=dir:ls", "a\\n")))
	end)
end)

describe("widths that cut", function()
	local function show(format, path)
		return prettypath.pretty_path(path, { format = format, color = "never" })
	end

	it("cut names at the end and paths in the middle, within the columns", function()
		assert.are.equal("averyve…", show("%name:.8%", "/x/averyverylong.lua"))
		assert.are.equal("averyve…  |", show("%name:-10.8%|", "/x/averyverylong.lua"))
		assert.are.equal("  averyve…", show("%name:10.8%", "/x/averyverylong.lua"))
		assert.are.equal("/usr/sh…p/dir/", show("%dir:.14%", "/usr/share/doc/some/deep/dir/x"))
		assert.are.equal("x.lua     ", show("%name:-10.10%", "x.lua"))
		assert.are.equal("…", show("%name:.1%", "abc"))
	end)

	it("count wide characters, keep joined ones whole, and keep the color around the text", function()
		assert.are.equal("日本…", show("%name:.5%", "日本語日本語"))
		assert.are.equal("日本…", show("%name:.6%", "日本語日本語"))
		assert.are.equal("👩‍💻…", show("%name:.4%", "👩‍💻👩‍💻👩‍💻"))
		local colored = prettypath.pretty_path("abcdef", { format = "%name:.3%", color = "always" })
		assert.is_truthy(colored:match("^\27%[[%d;]+mab…\27%[0m$"))
		for max = 1, 12 do
			for _, token in ipairs({ "name", "path" }) do
				local text = show(("%%%s:.%d%%"):format(token, max), "日a本b語c日d")
				assert.is_true(utils.display_width(text) <= max, text)
			end
		end
	end)

	it("other text after the colon is literal", function()
		for _, text in ipairs({ "%name:%", "%name:8.%", "%name:.0%", "%name:.%", "%name:1234%", "%name:-%" }) do
			assert.are.equal(text, show(text, "x"))
		end
	end)
end)

describe("icons by type", function()
	it("are for names without an icon, when the file is stat'ed", function()
		local dir = os.tmpname()
		os.remove(dir)
		run("mkdir " .. dir .. " && cd " .. dir .. " && mkfifo pipe && touch tool plain x.lua && chmod +x tool x.lua")
		local function icon(name, stat)
			return prettypath.pretty_path(dir .. "/" .. name, { format = "%icon%", color = "never", stat_file = stat })
		end
		local default, lua = icon("plain", true), icon("x.lua", false)
		local tool, pipe, char = icon("tool", true), icon("pipe", true), icon("../null", true)
		local unstatted, named = icon("tool", false), icon("x.lua", true)
		run("rm -r " .. dir)
		assert.are.same({ default, lua }, { unstatted, named })
		assert.is_true(tool ~= default and pipe ~= default and tool ~= pipe)
		assert.is_string(char)
		assert.are_not.equal(
			default,
			prettypath.pretty_path("/dev/null", { format = "%icon%", color = "never", stat_file = true })
		)
	end)
end)

describe("options of one call", function()
	local opts = require("prettypath.opts")

	it("apply to it alone", function()
		local before = { opts.color, opts.base, opts.colors, opts.home_name }
		local home = os.getenv("HOME")
		local set = { format = "%dir%%name%", color = "never", home_name = "H" }
		assert.are.equal("H/a", prettypath.pretty_path(home .. "/a", set))
		assert.are.equal("b/c", prettypath.pretty_path("/a/b/c", { format = "%dir%%name%", color = "never", base = "/a" }))
		local out = prettypath.pretty_path("c", { format = "%name%", color = "always", colors = { name = "#010203" } })
		assert.are.equal("\27[" .. hex("#010203") .. "c\27[0m", out)
		assert.are.equal(
			"1:b",
			prettypath.pretty_line("1:/a/b", { field = 2, delimiter = ":", format = "%name%", color = "never" })
		)
		assert.are.same(before, { opts.color, opts.base, opts.colors, opts.home_name })
	end)

	it("that are unknown or wrong raise, and change nothing", function()
		local before = opts.color
		for _, set in ipairs({ { colour = "never" }, { color = "blue" }, { dirs = 1 }, { colors = { name = "red" } } }) do
			assert.has_error(function()
				prettypath.pretty_path("a", set)
			end)
		end
		assert.has_error(function()
			prettypath.pretty_path("a", { color = "never", format = "%nope%" })
		end)
		assert.are.equal(before, opts.color)
	end)
end)
