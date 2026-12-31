-- 0.11.1: column widths, %mode% of links, sizes and the help's words for times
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
