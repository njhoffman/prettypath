-- 0.12.0: icons from nvim-web-devicons, lookup by parts of a name, and the user's own icons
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

require("prettypath") -- the overrides apply
local devicons = require("prettypath.devicons")

local function name_of(path)
	return devicons.get(path).name
end

describe("webicons.lua", function()
	it("has complete entries, for keys our own tables lack", function()
		local ours = {}
		for key in pairs(dofile("prettypath/iconmap.lua").icons) do
			ours[key:lower()] = true
		end
		local count = 0
		for _, entries in pairs(require("prettypath.webicons")) do
			for key, e in pairs(entries) do
				count = count + 1
				assert.is_nil(ours[key:lower()], key)
				assert.is_truthy(e.icon ~= "" and e.color:match("^#%x%x%x%x%x%x$") and tonumber(e.cterm_color), key)
			end
		end
		assert.is_true(count > 300)
	end)

	it("gives icons to common types that had none", function()
		for _, name in ipairs({ "a.7z", "a.docx", "a.ipynb", "main.tf", ".editorconfig", "PKGBUILD", "Jenkinsfile" }) do
			assert.are_not.equal("Default", name_of(name), name)
		end
	end)

	it("is not used for an extension's name alone, nor a file name as an extension", function()
		assert.are.equal("Default", name_of("cast"))
		assert.are.equal("Default", name_of("x.build"))
	end)
end)

describe("icon lookup", function()
	it("prefers the whole name, then the longest extension", function()
		assert.are.equal("TSConfig", name_of("tsconfig.json"))
		assert.are.equal("TestTs", name_of("foo.test.ts"))
		assert.are.equal("TypeScriptDeclaration", name_of("foo.bar.d.ts"))
		assert.are.equal("Ts", name_of("foo.bar.ts"))
		assert.are.equal("PackageJson", name_of("PACKAGE.JSON"))
	end)

	it("falls back to the name before the first dot, for file names and dotfiles only", function()
		for _, name in ipairs(require("prettypath.override").prefixes) do
			-- as the entry spells it: Jenkinsfile and COPYING have no lowercase one
			local capital = name:sub(1, 1):upper() .. name:sub(2)
			local found = false
			for _, spelled in ipairs({ name, capital, name:upper() }) do
				found = found or name_of(spelled .. ".zz") ~= "Default"
			end
			assert.is_true(found, name)
		end
		assert.are.equal("Env", name_of(".env.local"))
		assert.are.equal("Default", name_of("lua.zz"))
		assert.are.equal("Default", name_of(".zz.yy"))
	end)

	it("ignores version numbers at the end", function()
		assert.are.equal(name_of("libx.so"), name_of("libx.so.6"))
		assert.are.equal(name_of("libx.so"), name_of("libx.so.1.2.3"))
		assert.are.equal("Log", name_of("server.log.1"))
		for _, name in ipairs({ "core.123", "v1.2", "x.", "a..", ".", "1.2.3" }) do
			assert.are.equal("Default", name_of(name), name)
		end
	end)
end)

describe("~/.config/prettypath/icons", function()
	local dir

	setup(function()
		dir = os.tmpname()
		os.remove(dir)
		run("mkdir -p " .. dir .. "/prettypath")
	end)

	teardown(function()
		run("rm -r " .. dir)
	end)

	-- icons of paths, one per line, with this icons file
	local function icons(text, paths, args)
		local f = io.open(dir .. "/prettypath/icons", "w")
		f:write(text)
		f:close()
		local env = "XDG_CONFIG_HOME=" .. dir .. " "
		return run("printf '" .. paths .. "' | " .. env .. CLI .. "--format=%icon% " .. (args or ""))
	end

	it("wins over every built-in icon, in any case", function()
		local out, err = icons(
			"# mine\n\nmd M #A9B665\nMAKEFILE K\nsrc/ S\n/ F\n7z Z\r\ntest.ts T\nzzz Q",
			"a.md\\nB.MD\\nMakefile\\nsrc/\\nfoo/\\na.7z\\nx.test.ts\\nx.zzz\\n"
		)
		assert.are.equal("", err)
		assert.are.equal("M \nM \nK \nS \nF \nZ \nT \nQ \n", out)
	end)

	it("takes a color, or keeps the present one", function()
		local out = icons("md M #A9B665\nlua L\n", "a.md\\na.lua\\n", "--color=always")
		local r, g, b = devicons.get("a.lua").color:match("#(%x%x)(%x%x)(%x%x)")
		local lua = ("%d;%d;%d"):format(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
		assert.are.equal("\27[38;2;169;182;101mM \27[0m\n\27[38;2;" .. lua .. "mL \27[0m\n", out)
	end)

	it("warns about a line it cannot use, and goes on", function()
		local out, err, code = icons("bad\nx y z\nx \27[31m\nmd M\n", "a.md\\n")
		assert.are.same({ "M \n", 0 }, { out, code })
		local _, n = err:gsub("prettypath/icons:%d: not KEY GLYPH %[#RRGGBB%]\n", "")
		assert.are.equal(3, n, err)
	end)

	it("is not read by the library", function()
		assert.are.equal("Lua", name_of("a.lua"))
	end)
end)
