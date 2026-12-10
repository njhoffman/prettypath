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
