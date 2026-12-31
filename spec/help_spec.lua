-- help-format v1: the layout of every help page (the main help, each command, each topic and format token),
-- the help switches and commands, width and color, timing, and that the man page and the completions carry
-- the same spec (prettypath/cli.lua) with a summary and a page for every item they offer.
local cli = require("prettypath.cli")

local function sh_quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- a shell command line; returns stdout, stderr and the exit code
local function run(cmd)
	local out, err = os.tmpname(), os.tmpname()
	local r1, _, r3 = os.execute(cmd .. " > " .. out .. " 2> " .. err)
	local code = type(r1) == "number" and math.floor(r1 / 256) or r3
	local o = io.open(out):read("*a")
	local e = io.open(err):read("*a")
	os.remove(out)
	os.remove(err)
	return o, e, code
end

-- the CLI with the help's environment cleared (the caller's must not change the result)
local function prettypath(args, env)
	return run(
		"env -u NO_COLOR -u CLICOLOR_FORCE -u FZF_PREVIEW_COLUMNS -u COLUMNS "
			.. (env or "")
			.. " ${LUA:-lua} bin/prettypath.lua "
			.. args
			.. " < /dev/null"
	)
end

local function strip(s)
	return (s:gsub("\27%[[0-9;]*m", ""))
end

local function lines(s)
	local t = {}
	for l in s:gmatch("([^\n]*)\n") do
		t[#t + 1] = l
	end
	return t
end

-- every page name: nil (the main help), the commands, the topics and the tokens
local function page_names()
	local names = { false }
	for _, t in ipairs(cli.help_topics()) do
		names[#names + 1] = t[1]
	end
	return names
end

local ORDER = {
	"Usage",
	"Description",
	"Commands",
	"Format tokens",
	"Arguments",
	"Switches",
	"Environment",
	"Files",
	"Examples",
	"See also",
}

-- the sections of a rendered page: { heading, body lines }, in order; and line 1
local function sections(text)
	local ls = lines(text)
	local secs, cur = {}, nil
	for i = 2, #ls do
		local l = ls[i]
		local heading = l:match("^(%u[%w ]*):$")
		if heading then
			cur = { heading, {} }
			secs[#secs + 1] = cur
		elseif cur then
			table.insert(cur[2], l)
		end
	end
	return ls[1], secs, ls
end

describe("help layout", function()
	for _, name in ipairs(page_names()) do
		local label = name or "--help"
		local text = cli.help(name or nil, { width = 80, color = false })

		it(label .. ": line 1 is NAME [SUB] - summary, at most 70 characters, no final period", function()
			local first = sections(text)
			local title, summary = first:match("^(prettypath[^ ]*[^-]*) %- (.+)$")
			assert.is_truthy(title, first)
			assert.are.equal(name and ("prettypath " .. name) or "prettypath", title)
			assert.is_true(#summary <= 70, summary)
			assert.is_falsy(summary:match("%.$"), summary)
		end)

		it(label .. ": sections in order, headings at column 0, bodies at 2, one blank line between", function()
			local _, secs, ls = sections(text)
			assert.are.equal("", ls[2])
			assert.are.equal("Usage", secs[1][1])
			local at = 0
			for i, sec in ipairs(secs) do
				local pos
				for j, h in ipairs(ORDER) do
					if h == sec[1] then
						pos = j
					end
				end
				assert.is_truthy(pos, label .. ": heading " .. sec[1])
				-- Format tokens is the main help's one shared section
				if sec[1] == "Format tokens" then
					assert.is_false(name)
				end
				assert.is_true(pos > at, label .. ": " .. sec[1] .. " out of order")
				at = pos
				local body = sec[2]
				-- the main help's footer follows its last section
				if i == #secs and not name then
					assert.are.equal("Run prettypath COMMAND --help, or prettypath help TOPIC, for details.", body[#body])
					body = { unpack(body, 1, #body - 2) }
				end
				for k, l in ipairs(body) do
					if k == #body and i < #secs then
						assert.are.equal("", l, label .. ": no blank line after " .. sec[1])
					elseif l ~= "" then
						assert.is_truthy(l:match("^  "), label .. ": " .. sec[1] .. ": " .. l)
						assert.is_falsy(l:match("%s$"), label .. ": trailing space: " .. l)
					end
				end
			end
		end)

		it(label .. ": usage lines start with the command; topics have Usage, Description and Examples", function()
			local _, secs = sections(text)
			local have = {}
			for _, sec in ipairs(secs) do
				have[sec[1]] = sec[2]
			end
			for _, l in ipairs(have.Usage) do
				if l ~= "" then
					assert.is_truthy(l:match("^  prettypath"), l)
				end
			end
			assert.is_truthy(have.Description, label)
			assert.is_truthy(have.Examples, label)
		end)

		it(label .. ": 2 to 5 examples, whole commands at 2 with an explanation at 6", function()
			local _, secs = sections(text)
			local ex
			for _, sec in ipairs(secs) do
				if sec[1] == "Examples" then
					ex = sec[2]
				end
			end
			if not name then
				-- the main help's footer
				ex = { unpack(ex, 1, #ex - 2) }
			end
			local count, prev = 0, nil
			for _, l in ipairs(ex) do
				if l:match("^  %S") then
					assert.is_truthy(l:match("^  prettypath "), l)
					count = count + 1
					prev = "command"
				elseif l:match("^      %S") then
					assert.is_truthy(prev == "command" or prev == "text", l)
					prev = "text"
				else
					assert.are.equal("", l)
				end
			end
			assert.is_true(count >= 2 and count <= 5, label .. ": " .. count .. " examples")
		end)
	end

	it("aligns each table's descriptions in one column, continuations too", function()
		for _, name in ipairs({ false, "help", "color", "completion" }) do
			local _, secs = sections(cli.help(name or nil, { width = 80, color = false }))
			for _, sec in ipairs(secs) do
				if sec[1] == "Switches" or sec[1] == "Commands" or sec[1] == "Arguments" or sec[1] == "Environment" then
					local col
					for _, l in ipairs(sec[2]) do
						if l ~= "" then
							local c = l:match("^  %S.-  +()%S") or l:match("^ +()%S")
							col = col or c
							assert.are.equal(col, c, sec[1] .. ": " .. l)
						end
					end
				end
			end
		end
	end)

	it("puts the allowed values and the default last, in parentheses", function()
		local help = cli.help(nil, { width = 1000, color = false })
		assert.is_truthy(help:find("--stat_file=MODE  .-%(auto, true, false; default: auto%)\n"))
		assert.is_truthy(
			help:find("--color=MODE  .-%(always, never, auto, 256; default: always, or never with NO_COLOR%)\n")
		)
		assert.is_truthy(help:find("--delimiter=D  .-%(default: tab%)\n"))
	end)

	it("wraps to the width, but for example commands and words longer than a line", function()
		for _, width in ipairs({ 60, 80, 100 }) do
			for _, name in ipairs(page_names()) do
				local _, secs = sections(cli.help(name or nil, { width = width, color = false }))
				for _, sec in ipairs(secs) do
					for _, l in ipairs(sec[2]) do
						if not (sec[1] == "Examples" and l:match("^  %S")) and #l > width then
							assert.is_truthy(l:match("^%s*%S+$"), width .. ": " .. l)
						end
					end
				end
			end
		end
	end)
end)

describe("help width and color", function()
	local function env(t)
		return function(k)
			return t[k]
		end
	end

	it("takes FZF_PREVIEW_COLUMNS, then COLUMNS, then the terminal's, at most 100, else 80", function()
		assert.are.equal(60, (cli.terminal(env({ FZF_PREVIEW_COLUMNS = "60", COLUMNS = "90" }), false)))
		assert.are.equal(90, (cli.terminal(env({ COLUMNS = "90" }), true, 70)))
		assert.are.equal(70, (cli.terminal(env({}), true, 70)))
		assert.are.equal(100, (cli.terminal(env({ COLUMNS = "200" }), false)))
		assert.are.equal(80, (cli.terminal(env({}), false)))
		assert.are.equal(80, (cli.terminal(env({ COLUMNS = "x" }), false)))
	end)

	it("colors on a terminal or with CLICOLOR_FORCE=1, never with NO_COLOR", function()
		assert.is_true(select(2, cli.terminal(env({}), true, 80)))
		assert.is_false(select(2, cli.terminal(env({}), false)))
		assert.is_true(select(2, cli.terminal(env({ CLICOLOR_FORCE = "1" }), false)))
		assert.is_false(select(2, cli.terminal(env({ CLICOLOR_FORCE = "1", NO_COLOR = "1" }), true, 80)))
	end)

	it("colors without moving a column: stripped, the colored text is the plain one", function()
		for _, name in ipairs(page_names()) do
			local colored = cli.help(name or nil, { width = 80, color = true })
			assert.is_truthy(colored:find("\27[1m", 1, true))
			assert.are.equal(cli.help(name or nil, { width = 80, color = false }), strip(colored))
		end
	end)

	it("follows the environment from the command line", function()
		local forced = prettypath("--help", "CLICOLOR_FORCE=1 COLUMNS=60")
		assert.is_truthy(forced:find("\27[1mUsage:\27[22m", 1, true))
		assert.are.equal(cli.help(nil, { width = 60, color = false }), strip(forced))
		local plain = prettypath("--help", "CLICOLOR_FORCE=1 NO_COLOR=1")
		assert.are.equal(cli.help(nil, { width = 80, color = false }), plain)
	end)
end)

describe("help switches and commands", function()
	it("SUB --help, SUB -h and help SUB print the same text, exit 0", function()
		for _, c in ipairs(cli.commands) do
			local a, ea, ca = prettypath(c.name .. " --help")
			local b, _, cb = prettypath(c.name .. " -h")
			local h, _, ch = prettypath("help " .. c.name)
			assert.are.equal(cli.help(c.name, { width = 80, color = false }), a)
			assert.are.equal(a, b)
			assert.are.equal(a, h)
			assert.are.same({ 0, 0, 0, "" }, { ca, cb, ch, ea })
		end
		local main = prettypath("--help")
		assert.are.equal(main, (prettypath("-h")))
		assert.are.equal(main, (prettypath("help")))
		assert.are.equal(main, (prettypath("--format=%name% --help")))
	end)

	it("help TOPIC prints a topic's or a token's page", function()
		for _, t in ipairs(cli.help_topics()) do
			local out, err, code = prettypath("help " .. sh_quote(t[1]))
			assert.are.same({ 0, "" }, { code, err }, t[1])
			assert.is_truthy(out:find("prettypath " .. t[1] .. " - " .. t[2] .. "\n", 1, true), t[1])
		end
		assert.are.equal((prettypath("help %size%")), (prettypath("help size")))
	end)

	it("an unknown command or topic is an error on stderr, exit 2", function()
		for _, args in ipairs({ "nope --help", "nope -h", "help nope", "help %nope%", "help format color" }) do
			local out, err, code = prettypath(args)
			assert.are.equal("", out, args)
			assert.is_truthy(err:match("^prettypath: "), args .. ": " .. err)
			assert.are.equal(2, code, args)
		end
		assert.is_truthy(select(2, prettypath("nope --help")):find("unknown command 'nope'", 1, true))
		assert.is_truthy(select(2, prettypath("help nope")):find("unknown command or topic 'nope'", 1, true))
	end)

	it("manpage takes no arguments", function()
		local out, err, code = prettypath("manpage extra")
		assert.are.same({ "", 2 }, { out, code })
		assert.is_truthy(err:find("manpage takes no arguments", 1, true))
	end)

	it("has no side effects: no files, no config, a broken environment does not break it", function()
		local home = os.tmpname()
		os.remove(home)
		run("mkdir -p " .. sh_quote(home))
		local env = "HOME=" .. sh_quote(home) .. " PRETTYPATH_COLORS=bad:x XDG_CONFIG_HOME=/nonexistent"
		for _, args in ipairs({ "--help", "help format", "completion zsh", "manpage" }) do
			local _, err, code = prettypath(args, env)
			assert.are.same({ 0, "" }, { code, err }, args)
		end
		assert.are.equal("", (run("ls -A " .. sh_quote(home))))
		run("rm -rf " .. sh_quote(home))
	end)

	it("answers within 300 ms (a warning above), and fails above 2 s", function()
		local uv = require("luv")
		local slow = {}
		local runs = { "--help", "help %size%", "help format" }
		for _, c in ipairs(cli.commands) do
			runs[#runs + 1] = c.name .. " --help"
		end
		for _, args in ipairs(runs) do
			local t0 = uv.hrtime()
			prettypath(args)
			local ms = (uv.hrtime() - t0) / 1e6
			assert.is_true(ms < 2000, args .. ": " .. ms .. " ms")
			if ms > 300 then
				slow[#slow + 1] = ("%s %.0f ms"):format(args, ms)
			end
		end
		if #slow > 0 then
			io.stderr:write("\nwarning: help slower than 300 ms: " .. table.concat(slow, ", ") .. "\n")
		end
	end)
end)

describe("completion data", function()
	it("every command, switch, value, token, color name and shell has a summary", function()
		for _, c in ipairs(cli.commands) do
			assert.is_truthy(c.summary and #c.summary > 0 and #c.summary <= 70, c.name)
		end
		for _, o in ipairs(cli.options) do
			assert.is_truthy(o.desc and #o.desc > 0, o.name)
			for _, v in ipairs(o.values or {}) do
				assert.is_truthy(o.value_summaries and o.value_summaries[v], o.name .. "=" .. v)
			end
		end
		for _, t in ipairs(cli.tokens) do
			assert.is_truthy(#t[2] > 0 and #t[2] <= 70 and #t[3] > 0 and t[4] and t[5], t[1])
		end
		for _, c in ipairs(cli.color_names) do
			assert.is_truthy(#c[2] > 0, c[1])
		end
		for _, s in ipairs(cli.shells) do
			assert.is_truthy(cli.shell_summaries[s], s)
		end
	end)

	it("every literal value has a page: a switch's values its topic, a token its own", function()
		for _, o in ipairs(cli.options) do
			if o.values or o.complete == "format" or o.complete == "colors" then
				assert.is_truthy(o.topic and cli.page(o.topic), o.name)
			end
		end
		for _, t in ipairs(cli.tokens) do
			assert.is_truthy(cli.page("%" .. t[1] .. "%"), t[1])
		end
		for _, t in ipairs(cli.help_topics()) do
			assert.is_truthy(cli.page(t[1]), t[1])
		end
	end)

	it("the stat tokens are the formatter's", function()
		assert.are.same(require("prettypath.utils").stat_tokens, cli.stat_tokens)
		for _, t in ipairs(cli.tokens) do
			assert.has_no.errors(function()
				require("prettypath.utils").compile_format("%" .. t[1] .. "%")
			end, t[1])
		end
		for token in pairs(cli.stat_tokens) do
			assert.is_truthy(cli.token(token), token)
		end
	end)

	it("the zsh script describes every command, switch, token, topic, value, shell and color name", function()
		local z = cli.completion("zsh")
		local function has(s)
			assert.is_truthy(z:find(s, 1, true), s)
		end
		for _, c in ipairs(cli.commands) do
			has("'" .. c.name .. ":" .. c.summary:gsub("'", "'\\''") .. "'")
		end
		for _, t in ipairs(cli.help_topics()) do
			has("'" .. t[1] .. ":" .. t[2]:gsub("'", "'\\''") .. "'")
		end
		for _, o in ipairs(cli.options) do
			has("--" .. o.name)
			has("[" .. o.desc:sub(1, 12))
			for _, v in ipairs(o.values or {}) do
				has(v .. '\\:"')
			end
		end
		for _, s in ipairs(cli.shells) do
			has("'" .. s .. ":")
		end
		for _, c in ipairs(cli.color_names) do
			has("'" .. c[1] .. ":")
		end
	end)

	it("the bash and fish scripts name every command and help topic", function()
		for _, shell in ipairs({ "bash", "fish" }) do
			local s = cli.completion(shell)
			for _, c in ipairs(cli.commands) do
				assert.is_truthy(s:find(c.name, 1, true), shell .. ": " .. c.name)
			end
			for _, t in ipairs(cli.help_topics()) do
				assert.is_truthy(s:find(t[1], 1, true), shell .. ": " .. t[1])
			end
		end
	end)

	it("the man page has every command, switch, token, topic, variable and example", function()
		local man = cli.manpage()
		local function has(s)
			s = s:gsub("\\", "\\e"):gsub("%-", "\\-")
			assert.is_truthy(man:find(s, 1, true), s)
		end
		assert.is_truthy(man:match("^%.TH PRETTYPATH 1 "))
		for _, c in ipairs(cli.commands) do
			has(".SS " .. c.name)
			has(c.summary)
		end
		for _, o in ipairs(cli.options) do
			has(cli.switch_left(o))
		end
		for _, t in ipairs(cli.help_topics()) do
			has(t[2])
		end
		for _, e in ipairs(cli.environment) do
			has(e[1])
		end
		for _, e in ipairs(cli.examples) do
			has(e[1])
		end
	end)

	it("the man page renders without warnings", function()
		if select(3, run("command -v groff")) ~= 0 then
			pending("groff not installed")
			return
		end
		local f = os.tmpname()
		local h = io.open(f, "w")
		h:write(cli.manpage())
		h:close()
		local _, err, code = run("groff -man -Tutf8 -ww -z " .. sh_quote(f))
		os.remove(f)
		assert.are.same({ 0, "" }, { code, err })
	end)

	it("the commands print the same scripts and man page as the spec", function()
		cli.version = cli.version or select(1, prettypath("--version")):match("^prettypath (%S+)")
		assert.are.equal(cli.manpage(), (prettypath("manpage")))
		for _, shell in ipairs(cli.shells) do
			assert.are.equal(cli.completion(shell), (prettypath("completion " .. shell)))
		end
	end)
end)

describe("zsh completion groups", function()
	local dir

	local function skip()
		if select(3, run("zsh -fc 'zmodload zsh/zpty'")) ~= 0 then
			pending("zsh with zsh/zpty not available")
			return true
		end
	end

	setup(function()
		dir = os.tmpname()
		os.remove(dir)
		run(
			"(mkdir -p "
				.. sh_quote(dir)
				.. " && ${LUA:-lua} bin/prettypath.lua completion zsh > "
				.. sh_quote(dir .. "/_prettypath")
				.. ")"
		)
	end)

	teardown(function()
		run("rm -rf " .. sh_quote(dir))
	end)

	-- TAG -> candidates zsh offers for a line
	local function groups(line)
		local out = dir .. "/out"
		local _, err, code = run(
			"zsh spec/support/zsh-complete.zsh " .. sh_quote(dir) .. " " .. sh_quote(out) .. " " .. sh_quote(line) .. " tags"
		)
		assert.are.equal(0, code, "zsh-complete: " .. err)
		local g = {}
		for l in io.open(out):read("*a"):gmatch("[^\n]+") do
			local tag, cand = l:match("^([^\t]*)\t(.*)$")
			g[tag] = g[tag] or {}
			table.insert(g[tag], cand)
		end
		return g
	end

	it("offers the commands in their own group, the switches in theirs", function()
		if skip() then
			return
		end
		assert.are.same({ "completion", "help", "manpage" }, groups("prettypath ").commands)
		local g = groups("prettypath -")
		assert.is_nil(g.commands)
		assert.is_truthy(g.options and #g.options >= #cli.options, "options")
	end)

	it("offers help's commands, topics and tokens, each in a group", function()
		if skip() then
			return
		end
		local g = groups("prettypath help ")
		assert.are.same({ "completion", "help", "manpage" }, g.commands)
		assert.are.same({ "color", "colors", "format", "icons", "output_stats", "stat_file", "theme" }, g.topics)
		assert.are.equal(#cli.tokens, #g.tokens)
	end)

	it("completes a format token after an open %, color names and their none, and shells", function()
		if skip() then
			return
		end
		assert.are.same({ "%name%" }, groups("prettypath --format='%icon% %na").tokens)
		assert.are.same({ "date", "dir" }, groups("prettypath --colors=name:#ffffff,d")["color-names"])
		assert.are.same({ "none" }, groups("prettypath --colors=dir:").colors)
		assert.are.same({ "bash", "fish", "zsh" }, groups("prettypath completion ").shells)
	end)
end)

describe("help examples", function()
	-- the switch examples run as written, with prettypath this checkout (the commands that install files are
	-- left out)
	local function examples()
		local all = {}
		for _, name in ipairs(page_names()) do
			local page = cli.page(name or nil)
			for _, sec in ipairs(page.sections) do
				for _, ex in ipairs(sec.examples or {}) do
					if ex[1]:match("^prettypath %-%-") then
						all[ex[1]] = true
					end
				end
			end
		end
		return all
	end

	it("work in bash", function()
		if select(3, run("command -v fd")) ~= 0 then
			pending("fd not installed")
			return
		end
		local has_zoxide = select(3, run("command -v zoxide")) == 0
		for cmd in pairs(examples()) do
			if has_zoxide or not cmd:find("zoxide", 1, true) then
				local script = 'prettypath() { ${LUA:-lua} bin/prettypath.lua "$@"; }; ' .. cmd .. " > /dev/null"
				-- (--output_stats writes its report to stderr)
				local _, err, code = run("bash -c " .. sh_quote(script))
				assert.are.equal(0, code, cmd .. ": " .. err)
			end
		end
	end)
end)
