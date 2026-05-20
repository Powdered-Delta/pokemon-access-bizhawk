-- BizHawk one-shot load test (no frame loop). Launch via tools/run_test_load.bat
-- Exits after profile + rom pack + auto_walk module initialize.

local sep = package.config:sub(1, 1)

local function file_exists(path)
	local f = io.open(path, "rb")
	if f then
		f:close()
		return true
	end
	return false
end

local function dir_from_debug_source(raw)
	if not raw or raw == "" then
		return ""
	end
	if raw:byte(1) == 64 then
		raw = raw:sub(2)
	end
	if raw:sub(1, 1) == "=" then
		return ""
	end
	return raw:match("(.*[/\\])") or ""
end

local bundle = dir_from_debug_source(debug.getinfo(1, "S").source)
if bundle == "" or not file_exists(bundle .. "pokemon.lua") then
	error("emu_test_load: place script in pokemon-access-bizhawk/tools/ and run from EmuHawk")
end

_G.POKEMON_ACCESS_TEST_LOAD = true
dofile(bundle .. "pokemon.lua")
