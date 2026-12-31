describe("iconmap", function()
	local iconmap

	setup(function()
		iconmap = require("prettypath.iconmap")
	end)

	describe("structure", function()
		it("exports icons table", function()
			assert.is_table(iconmap.icons)
		end)

		it("exports filetypes table", function()
			assert.is_table(iconmap.filetypes)
		end)
	end)

	describe("icons", function()
		it("has directory icon", function()
			assert.is_table(iconmap.icons["/"])
			assert.equals("Directory", iconmap.icons["/"].name)
			assert.is_string(iconmap.icons["/"].icon)
			assert.is_string(iconmap.icons["/"].color)
		end)

		it("has default icon", function()
			assert.is_table(iconmap.icons[""])
			assert.equals("Default", iconmap.icons[""].name)
		end)

		it("has lua icon", function()
			assert.is_table(iconmap.icons["lua"])
			assert.equals("Lua", iconmap.icons["lua"].name)
		end)

		it("has common language icons", function()
			local languages = { "py", "js", "ts", "rb", "go", "rs", "java", "c", "cpp" }
			for _, lang in ipairs(languages) do
				assert.is_table(iconmap.icons[lang], "Missing icon for: " .. lang)
				assert.is_string(iconmap.icons[lang].icon, "Missing icon glyph for: " .. lang)
				assert.is_string(iconmap.icons[lang].color, "Missing color for: " .. lang)
				assert.is_string(iconmap.icons[lang].name, "Missing name for: " .. lang)
			end
		end)

		it("has config file icons", function()
			local configs = { "json", "yaml", "yml", "toml", "ini", "conf" }
			for _, ext in ipairs(configs) do
				assert.is_table(iconmap.icons[ext], "Missing icon for: " .. ext)
			end
		end)

		it("has dotfile icons", function()
			local dotfiles = { ".gitignore", ".bashrc", ".zshrc", ".vimrc" }
			for _, file in ipairs(dotfiles) do
				assert.is_table(iconmap.icons[file], "Missing icon for: " .. file)
			end
		end)

		it("has special file icons", function()
			local specials = { "Dockerfile", "makefile", "LICENSE" }
			for _, file in ipairs(specials) do
				assert.is_table(iconmap.icons[file], "Missing icon for: " .. file)
			end
		end)

		it("icon entries have required fields", function()
			for key, icon in pairs(iconmap.icons) do
				assert.is_string(icon.icon, "Missing icon glyph for key: " .. key)
				assert.is_string(icon.color, "Missing color for key: " .. key)
				assert.is_string(icon.name, "Missing name for key: " .. key)
			end
		end)

		it("colors are valid hex format", function()
			for key, icon in pairs(iconmap.icons) do
				assert.is_truthy(icon.color:match("^#%x%x%x%x%x%x$"), "Invalid color format for " .. key .. ": " .. icon.color)
			end
		end)
	end)

	describe("filetypes", function()
		it("maps lua filetype", function()
			assert.equals("lua", iconmap.filetypes["lua"])
		end)

		it("maps python filetype", function()
			assert.equals("py", iconmap.filetypes["python"])
		end)

		it("maps javascript filetype", function()
			assert.equals("js", iconmap.filetypes["javascript"])
		end)

		it("maps typescript filetype", function()
			assert.equals("ts", iconmap.filetypes["typescript"])
		end)

		it("maps common filetypes", function()
			local types = {
				ruby = "rb",
				rust = "rs",
				go = "go",
				java = "java",
				html = "html",
				css = "css",
			}
			for ft, ext in pairs(types) do
				assert.equals(ext, iconmap.filetypes[ft], "Incorrect mapping for filetype: " .. ft)
			end
		end)

		-- rebuilt 2026-11-10 from bin/filetype-generator.sh (vim filetypes from the current nvim-web-devicons)
		it("maps every filetype to a name that has an icon", function()
			require("prettypath") -- the overrides apply
			local devicons = require("prettypath.devicons")
			for ft in pairs(iconmap.filetypes) do
				assert.are_not.equal("Default", devicons.get_by_filetype(ft).name, ft)
			end
		end)

		it("maps filetypes the old table had wrong or lacked", function()
			assert.equals("makefile", iconmap.filetypes["make"])
			assert.equals(".gitignore", iconmap.filetypes["gitignore"])
			assert.equals("typ", iconmap.filetypes["typst"])
			-- fortran pointed at the F# icon; the generator offers no fortran icon, so there is none
			assert.are_not.equal("f#", iconmap.filetypes["fortran"])
		end)

		it("has no keys that are not vim filetypes", function()
			for _, key in ipairs({ "png", "jpg", "Brewfile", "LICENSE", "Gemfile", "javascript.jsx", "lock" }) do
				assert.is_nil(iconmap.filetypes[key], key)
			end
		end)
	end)
end)

describe("icon keys", function()
	it("are names a lookup can match (no pattern leftovers)", function()
		require("prettypath")
		for key in pairs(require("prettypath.iconmap").icons) do
			assert.is_nil(key:match("%$$"), key)
		end
		assert.are.equal("Vagrantfile", require("prettypath.devicons").get("Vagrantfile").name)
	end)

	-- Nerd Fonts 3.0 removed the old Material Design glyphs, U+F500 to U+FD46 (they moved to U+F0001 and up)
	it("use no glyph that Nerd Fonts v3 removed", function()
		require("prettypath")
		local glyphs = {}
		for key, entry in pairs(require("prettypath.iconmap").icons) do
			glyphs[key] = entry.icon
		end
		for kind, entries in pairs(require("prettypath.webicons")) do
			for key, entry in pairs(entries) do
				glyphs[kind .. " " .. key] = entry.icon
			end
		end
		for name, glyph in pairs(require("prettypath.override").directories) do
			glyphs["directory " .. name] = glyph
		end
		for key, glyph in pairs(glyphs) do
			-- three UTF-8 bytes: EF 94 80 (U+F500) to EF B5 86 (U+FD46)
			for a, b in glyph:gmatch("\239([\128-\191])([\128-\191])") do
				local c = 0xF000 + (a:byte() - 128) * 64 + b:byte() - 128
				assert.is_false(c >= 0xF500 and c <= 0xFD46, ("%s: U+%X"):format(key, c))
			end
		end
	end)
end)
