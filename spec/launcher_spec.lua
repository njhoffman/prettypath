-- scripts/install-launcher.sh: the launcher make install writes over the luarocks wrapper
local function sh_quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function read(path)
	local f = io.open(path)
	if not f then
		return nil
	end
	local s = f:read("*a")
	f:close()
	return s
end

-- run a shell command; returns stdout, stderr and the exit code
local function run(cmd)
	local out, err = os.tmpname(), os.tmpname()
	local r1, _, r3 = os.execute(cmd .. " > " .. out .. " 2> " .. err)
	local code = type(r1) == "number" and math.floor(r1 / 256) or r3
	local o, e = read(out), read(err)
	os.remove(out)
	os.remove(err)
	return o, e, code
end

describe("install-launcher", function()
	local cwd = io.popen("pwd"):read("*l")
	local real_lua = io.popen("command -v lua"):read("*l")
	local dir, launcher, record

	local function script_file(path, body)
		local f = io.open(path, "w")
		f:write("#!/bin/sh\n" .. body .. "\n")
		f:close()
		run("chmod +x " .. sh_quote(path))
	end

	-- an interpreter that records its name and then runs the real lua
	local function fake_lua(path, name)
		local f = io.open(path, "w")
		f:write("#!/bin/sh\necho " .. name .. " >> " .. sh_quote(record) .. "\nexec " .. sh_quote(real_lua) .. ' "$@"\n')
		f:close()
		run("chmod +x " .. sh_quote(path))
	end

	local function generate(script, fallback)
		return run(
			"PATH="
				.. sh_quote(dir .. "/lua:" .. os.getenv("PATH"))
				.. " bash scripts/install-launcher.sh "
				.. table.concat({ sh_quote(launcher), sh_quote(cwd), sh_quote(cwd), sh_quote(script), sh_quote(fallback) }, " ")
		)
	end

	before_each(function()
		dir = os.tmpname()
		os.remove(dir)
		-- a space and a quote: the generated sh must quote the paths it holds
		dir = dir .. " it's"
		run("mkdir -p " .. sh_quote(dir .. "/bin") .. " " .. sh_quote(dir .. "/path"))
		launcher = dir .. "/prettypath"
		record = dir .. "/used"
		fake_lua(dir .. "/fallback-lua", "fallback")
		fake_lua(dir .. "/path/luajit", "luajit")
		fake_lua(dir .. "/override-lua", "override")
		-- the `lua` generate() finds: not a LuaJIT
		run("mkdir -p " .. sh_quote(dir .. "/lua"))
		script_file(dir .. "/lua/lua", "exit 1")
	end)

	after_each(function()
		run("rm -rf " .. sh_quote(dir))
	end)

	it("writes an executable launcher that runs prettypath", function()
		local _, err, code = generate(cwd .. "/bin/prettypath.lua", dir .. "/fallback-lua")
		assert.are.equal(0, code, err)
		local out = run("echo /etc/hosts | " .. sh_quote(launcher) .. " --color=never --format=%name%")
		assert.are.equal("hosts\n", out)
		assert.is_truthy(run(sh_quote(launcher) .. " --version"):match("^prettypath %d+%.%d+%.%d+"))
	end)

	it("runs a script from a path with spaces and quotes", function()
		run("cp bin/prettypath.lua " .. sh_quote(dir .. "/bin/prettypath.lua"))
		local _, err, code = generate(dir .. "/bin/prettypath.lua", dir .. "/fallback-lua")
		assert.are.equal(0, code, err)
		assert.are.equal("hosts\n", run("echo /etc/hosts | " .. sh_quote(launcher) .. " --color=never --format=%name%"))
	end)

	it("picks luajit from PATH, else the fallback; PRETTYPATH_LUA overrides both", function()
		generate(cwd .. "/bin/prettypath.lua", dir .. "/fallback-lua")
		run("mkdir -p " .. sh_quote(dir .. "/empty"))
		-- the fake luajit first on PATH; then a PATH with no luajit at all (the launcher needs only sh
		-- builtins and the fallback's absolute path)
		local with_jit = "PATH=" .. sh_quote(dir .. "/path:" .. os.getenv("PATH")) .. " "
		local no_jit = "PATH=" .. sh_quote(dir .. "/empty") .. " "
		run(with_jit .. sh_quote(launcher) .. " --version")
		run(no_jit .. sh_quote(launcher) .. " --version")
		run(with_jit .. "PRETTYPATH_LUA=" .. sh_quote(dir .. "/override-lua") .. " " .. sh_quote(launcher) .. " --version")
		assert.are.equal("luajit\nfallback\noverride\n", read(record))
	end)

	it("uses a LuaJIT installed as lua when there is no luajit", function()
		-- stands for a LuaJIT: passes the installer's probe (-e) and records its runs
		script_file(dir .. "/lua/lua", '[ "$1" = -e ] && exit 0; echo jit-lua >> ' .. sh_quote(record))
		generate(cwd .. "/bin/prettypath.lua", dir .. "/fallback-lua")
		run("mkdir -p " .. sh_quote(dir .. "/empty"))
		local no_jit = "PATH=" .. sh_quote(dir .. "/empty") .. " "
		run(no_jit .. sh_quote(launcher) .. " --version")
		run("PATH=" .. sh_quote(dir .. "/path:" .. os.getenv("PATH")) .. " " .. sh_quote(launcher) .. " --version")
		-- gone since: the fallback
		os.remove(dir .. "/lua/lua")
		run(no_jit .. sh_quote(launcher) .. " --version")
		assert.are.equal("jit-lua\nluajit\nfallback\n", read(record))
	end)

	it("keeps a caller's LUA_PATH after its own", function()
		generate(cwd .. "/bin/prettypath.lua", dir .. "/fallback-lua")
		local text = read(launcher)
		assert.is_truthy(text:find('LUA_PATH="$lua_dir/?.lua;$lua_dir/?/init.lua;${LUA_PATH:-;}"', 1, true))
		assert.is_truthy(text:find('LUA_CPATH="$lib_dir/?.so;${LUA_CPATH:-;}"', 1, true))
	end)

	describe("with a bytecode directory", function()
		local bytecode, tree

		-- a copy of the modules and the script, so that the sources can be broken
		before_each(function()
			bytecode, tree = dir .. "/bytecode", dir .. "/tree"
			run("mkdir -p " .. sh_quote(tree .. "/rock/bin"))
			run("cp -r prettypath prettypath.lua " .. sh_quote(tree))
			run("cp bin/prettypath.lua " .. sh_quote(tree .. "/rock/bin/prettypath"))
			local args = { launcher, tree, cwd, tree .. "/rock/bin/prettypath", real_lua, bytecode }
			for i, a in ipairs(args) do
				args[i] = sh_quote(a)
			end
			local _, err, code = run("bash scripts/install-launcher.sh " .. table.concat(args, " "))
			assert.are.equal(0, code, err)
			assert.are.equal("", err)
		end)

		local function names(args)
			return run(
				"echo /etc/hosts | PRETTYPATH_LUA="
					.. sh_quote(real_lua)
					.. " "
					.. sh_quote(launcher)
					.. " --color=never "
					.. (args or "--format=%name%")
			)
		end

		it("runs without parsing the sources", function()
			run(
				"for f in "
					.. sh_quote(tree)
					.. "/prettypath.lua "
					.. sh_quote(tree)
					.. "/prettypath/*.lua; do echo '(' > \"$f\"; done"
			)
			run("echo '(' > " .. sh_quote(tree .. "/rock/bin/prettypath"))
			local out, err, code = names()
			assert.are.same({ "hosts\n", "", 0 }, { out, err, code })
			assert.is_truthy(names("--help"):match("^prettypath %- "))
			assert.is_truthy(names("--version"):match("^prettypath %d"))
			assert.are.equal(2, select(3, names("--nope")))
		end)

		it("runs the sources when there is none for the interpreter, or it does not load", function()
			run("for f in " .. sh_quote(bytecode) .. "/by-interpreter/*/main.lua; do printf '\\033Lua\\001' > \"$f\"; done")
			assert.are.equal("hosts\n", (names()))
			run("rm -r " .. sh_quote(bytecode .. "/by-interpreter"))
			assert.are.equal("hosts\n", (names()))
		end)
	end)

	it("warns when an interpreter cannot compile, and still writes the launcher", function()
		script_file(dir .. "/bad-lua", "exit 1")
		local args = { launcher, cwd, cwd, cwd .. "/bin/prettypath.lua", dir .. "/bad-lua", dir .. "/bytecode" }
		for i, a in ipairs(args) do
			args[i] = sh_quote(a)
		end
		local _, err, code = run("bash scripts/install-launcher.sh " .. table.concat(args, " "))
		assert.are.equal(0, code)
		assert.is_truthy(err:find("not precompiled for " .. dir .. "/bad-lua", 1, true), err)
		assert.is_string(read(launcher))
	end)

	it("fails on a wrong argument count or a missing script, leaving no launcher", function()
		local _, err, code = run("bash scripts/install-launcher.sh " .. sh_quote(launcher))
		assert.are.equal(2, code)
		assert.is_truthy(err:match("usage"))
		_, err, code = generate(dir .. "/nope.lua", dir .. "/fallback-lua")
		assert.are.equal(1, code)
		assert.is_truthy(err:match("no script"))
		assert.is_nil(read(launcher))
	end)
end)

describe("just install-check", function()
	it("passes only for this checkout's version", function()
		if read("Justfile") == nil or select(3, run("command -v just")) ~= 0 then
			pending("just not installed")
			return
		end
		local function check(version)
			local bin = os.tmpname()
			local f = io.open(bin, "w")
			f:write("#!/bin/sh\necho '" .. version .. "'\n")
			f:close()
			run("chmod +x " .. bin)
			local _, _, code = run("PRETTYPATH_BIN=" .. bin .. " just install-check")
			os.remove(bin)
			return code
		end
		local current = run("${LUA:-lua} bin/prettypath.lua --version"):gsub("\n$", "")
		assert.are.equal(0, check(current))
		assert.are_not.equal(0, check("prettypath 0.1.0"))
		assert.are_not.equal(0, check(""))
		assert.are_not.equal(0, (select(3, run("PRETTYPATH_BIN=/nonexistent/x just install-check"))))
	end)
end)
