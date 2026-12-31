-- scripts/boot.lua SCRIPT [ARGS...]: what the make install launcher starts. Runs SCRIPT from the bytecode
-- scripts/compile.lua made for this very interpreter, or from its source when there is none that loads.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local script = table.remove(arg, 1)
arg[0] = script -- luacheck: ignore 122

-- the directory name of an interpreter: bytecode is only good for the version and machine that wrote it
local key = (jit and jit.version .. " " .. jit.arch or _VERSION):gsub("[^%w.]+", "-")
local dir = here .. "/by-interpreter/" .. key
local main = loadfile(dir .. "/main.lua")
if main then
	package.path = dir .. "/?.lua;" .. package.path
else
	main = assert(loadfile(script))
end
main()
