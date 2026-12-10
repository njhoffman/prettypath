describe("format", function()
	local format

	setup(function()
		format = require("prettypath.format")
	end)

	describe("size", function()
		it("formats bytes to human readable", function()
			local result = format.size(1024)
			assert.is_string(result)
			-- lua-filesize returns "1 KB" or similar
			assert.is_truthy(result:match("1"))
		end)

		it("formats large sizes", function()
			local result = format.size(1048576) -- 1 MB
			assert.is_string(result)
			assert.is_truthy(result:match("1"))
		end)

		it("formats zero bytes", function()
			local result = format.size(0)
			assert.is_string(result)
		end)
	end)

	describe("time", function()
		it("formats timestamp to date string", function()
			local now = os.time()
			local result = format.time(now)
			assert.is_string(result)
			-- Should contain date components
			assert.is_truthy(result:match("%d"))
		end)

		it("prints relative times with a count and a unit that stands for one thing", function()
			local m, h, d = 60, 3600, 86400
			local cases = {
				{ 0, "now" },
				{ 30, "now" },
				{ m, "1m ago" },
				{ 10 * m, "10m ago" },
				{ h, "1h ago" },
				{ 2 * h, "2h ago" },
				{ d, "1d ago" },
				{ 3 * d, "3d ago" },
				{ 8 * d, "1w ago" },
				{ 21 * d, "3w ago" },
				{ 40 * d, "1mo ago" },
				{ 90 * d, "3mo ago" },
				{ 360 * d, "1y ago" },
				{ 731 * d, "2y ago" },
			}
			for _, c in ipairs(cases) do
				assert.equals(c[2], format.time(os.time() - c[1], true))
			end
		end)

		it("prints a future time as such", function()
			assert.equals("in 2d", format.time(os.time() + 2 * 86400 + 5, true))
			assert.equals("now", format.time(os.time() + 5, true))
		end)
	end)
end)
