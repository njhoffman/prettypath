-- README.md keeps up with the CLI: its usage block is the help, built from prettypath/cli.lua (the spec the
-- completions and the man page come from too), and every format token is documented
describe("README.md", function()
	local readme = io.open("README.md"):read("*a")

	it("shows the help as its usage block (make readme writes it)", function()
		local start = "<!-- usage: make readme writes this block from prettypath/cli.lua -->"
		local s = readme:find(start, 1, true)
		local e = readme:find("<!-- /usage -->", 1, true)
		assert.is_truthy(s and e, "README.md: no usage markers")
		local want = start
			.. "\n\n```\n"
			.. require("prettypath.cli").help(nil, { width = 100, color = false })
			.. "```\n\n"
		assert.are.equal(want, readme:sub(s, e - 1), "README.md's usage block is out of date: make readme")
	end)

	it("documents every format token", function()
		local utils = require("prettypath.utils")
		-- every token compile_format accepts: probe the formatter table through a format of each name
		local names = { "path", "icon", "dir", "name", "ext", "stem", "score" }
		for token in pairs(utils.stat_tokens) do
			names[#names + 1] = token
		end
		for _, token in ipairs(names) do
			assert.has_no.errors(function()
				utils.compile_format("%" .. token .. "%")
			end, token)
			assert.is_truthy(readme:find("`%" .. token .. "%`", 1, true), token)
		end
	end)

	it("documents the completion command and the --version contract", function()
		for _, shell in ipairs({ "bash", "zsh", "fish" }) do
			assert.is_truthy(readme:find("prettypath completion " .. shell, 1, true), shell)
		end
		assert.is_truthy(readme:find("prettypath manpage", 1, true))
		assert.is_truthy(readme:find("prints `prettypath X.Y.Z`", 1, true))
	end)
end)
