-- 0.11.1: column widths, %mode% of links, sizes and the help's words for times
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

describe("display_width", function()
	local width = require("prettypath.utils").display_width

	it("knows emoji and CJK as two columns", function()
		-- a rocket (U+1F680), a green circle (U+1F7E2), a check mark (U+2705), a watch (U+231A), a star (U+2B50)
		for _, char in ipairs({ "🚀", "🟢", "✅", "⌚", "⭐", "日", "한", "🥐" }) do
			assert.are.equal(2, width(char), char)
		end
		assert.are.equal(8, width("🚀🟢.md") + width("a"))
	end)

	it("counts a joined emoji and a skin tone as one picture", function()
		assert.are.equal(2, width("👩‍💻"))
		assert.are.equal(2, width("👨‍👩‍👧"))
		assert.are.equal(2, width("👍🏽"))
		assert.are.equal(4, width("👩💻"))
	end)

	it("keeps letters, accents and icons at one", function()
		assert.are.equal(3, width("aé—"))
		assert.are.equal(1, width("e\204\129"))
		assert.are.equal(2, width("\238\152\160󰌺")) -- a Nerd Font glyph of each private use area
	end)
end)

describe("%mode% and %owner% of a symlink", function()
	it("are the link's own, broken or not", function()
		local dir = os.tmpname()
		os.remove(dir)
		run("mkdir " .. dir .. " && touch " .. dir .. "/f && ln -s f " .. dir .. "/link && ln -s gone " .. dir .. "/broken")
		local paths = dir .. "/f\\n" .. dir .. "/link\\n" .. dir .. "/broken\\n" .. dir .. "/missing\\n"
		local out = run("printf '" .. paths .. "' | " .. CLI .. "--format='%mode% %owner% %name%'")
		local user = run("id -un"):gsub("%s", "")
		run("rm -r " .. dir)
		local modes = {}
		for mode, owner, name in out:gmatch("(%S+) (%S+) (%S+)\n") do
			modes[name] = mode:sub(1, 1) .. " " .. owner
		end
		assert.are.same({ f = "- " .. user, link = "l " .. user, broken = "l " .. user, missing = "- -" }, modes)
	end)
end)

describe("the help of the relative times", function()
	it("names the words they print", function()
		local format = require("prettypath.format")
		local cli = require("prettypath.cli")
		assert.are.equal("now", format.time(os.time() - 30, true))
		for _, token in ipairs({ "access_ago", "mod_ago", "create_ago" }) do
			local page = cli.help(token, { width = 100, color = false })
			assert.is_truthy(page:find("now (under 45 seconds)", 1, true), token)
			assert.is_nil(page:find("45s", 1, true), token)
		end
	end)
end)

describe("%size%", function()
	it("rounds up into the next unit", function()
		local size = require("prettypath.format").size
		local want = {
			[0] = "0 B",
			[1023] = "1023 B",
			[1024] = "1 KB",
			[1536] = "1.5 KB",
			[12939427] = "12.34 MB",
			[1048575] = "1 MB",
			[1048576] = "1 MB",
			[1073741823] = "1 GB",
			[1125899906842624] = "1 PB",
		}
		for bytes, text in pairs(want) do
			assert.are.equal(text, size(bytes))
		end
	end)
end)
