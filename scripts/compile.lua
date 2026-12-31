-- scripts/compile.lua BYTECODE_DIR SCRIPT LUA_DIR MODULE_FILE...: write SCRIPT (as main.lua) and LUA_DIR's
-- module files as bytecode of the interpreter that runs this, where scripts/boot.lua looks for it
local out, script, lua_dir = arg[1], arg[2], arg[3]
-- the same name as in scripts/boot.lua
local key = (jit and jit.version .. " " .. jit.arch or _VERSION):gsub("[^%w.]+", "-")
local dir = out .. "/by-interpreter/" .. key

local function compile(from, to)
	local code = string.dump(assert(loadfile(from)))
	local f = assert(io.open(to, "wb"))
	assert(f:write(code))
	assert(f:close())
end

local quoted = "'" .. (dir .. "/prettypath"):gsub("'", "'\\''") .. "'"
os.execute("mkdir -p -- " .. quoted)
for i = 4, #arg do
	compile(lua_dir .. "/" .. arg[i], dir .. "/" .. arg[i])
end
-- last: boot.lua takes a directory with a main.lua as complete
compile(script, dir .. "/main.lua")
