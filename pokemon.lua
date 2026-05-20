-- BizHawk entry: Open THIS file from disk in EmuHawk (File → Open Script…).
-- If you paste this into the console as [string "main"], cwd fallback below must find the repo.

local sep = package.config:sub(1, 1)

local function file_exists(path)
	local f = io.open(path, "rb")
	if f then
		f:close()
		return true
	end
	return false
end

local function is_bizhawk_launch_dir(d)
	if d == "" then
		return false
	end
	if d:sub(-1) ~= "/" and d:sub(-1) ~= "\\" then
		d = d .. sep
	end
	return file_exists(d .. "compat_bizhawk.lua") and file_exists(d .. "stubs" .. sep .. "win-controls.lua")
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

local function this_dir_from_getinfo()
	for level = 1, 12 do
		local info = debug.getinfo(level, "S")
		if info and info.source then
			local d = dir_from_debug_source(info.source)
			if d ~= "" and is_bizhawk_launch_dir(d) then
				return d
			end
		end
	end
	return ""
end

local function getcwd_line()
	local p = io.popen("cd", "r")
	if not p then
		return nil
	end
	local line = p:read("*l")
	p:close()
	return line
end

local function this_dir_from_cwd()
	if type(POKEMON_ACCESS_BIZHAWK_ROOT) == "string" and POKEMON_ACCESS_BIZHAWK_ROOT ~= "" then
		local d = POKEMON_ACCESS_BIZHAWK_ROOT
		if is_bizhawk_launch_dir(d) then
			if d:sub(-1) ~= "/" and d:sub(-1) ~= "\\" then
				d = d .. sep
			end
			return d
		end
	end
	local cwd = getcwd_line()
	if not cwd or cwd == "" then
		return ""
	end
	if cwd:sub(-1) ~= "/" and cwd:sub(-1) ~= "\\" then
		cwd = cwd .. sep
	end
	local rels = {
		".." .. sep .. "pokemon-access-bizhawk" .. sep,
		".." .. sep .. ".." .. sep .. "pokemon-access-bizhawk" .. sep,
		"pokemon-access-bizhawk" .. sep,
	}
	for _, rel in ipairs(rels) do
		local d = cwd .. rel
		if is_bizhawk_launch_dir(d) then
			return d
		end
	end
	return ""
end

local this_dir = this_dir_from_getinfo()
if this_dir == "" then
	this_dir = this_dir_from_cwd()
end
if this_dir == "" then
	error(
		"pokemon-access-bizhawk: cannot locate this folder (no file path in debug info, cwd probe failed).\n"
			.. "Fix: use File → Open Script and pick pokemon-access-bizhawk/pokemon.lua from disk; OR set before running:\n"
			.. "  POKEMON_ACCESS_BIZHAWK_ROOT = [[D:\\WorkSpace\\Dev\\pokemon-access\\pokemon-access-bizhawk]]"
	)
end
if this_dir:sub(-1) ~= "/" and this_dir:sub(-1) ~= "\\" then
	this_dir = this_dir .. sep
end

-- Game data pack (pokemon-access-style layout): default ./data/; override with POKEMON_ACCESS_DATA_PATH.
_G.POKEMON_ACCESS_BUNDLE_ROOT = this_dir
local get_data_root = assert(loadfile(this_dir .. "src" .. sep .. "data_root.lua"))
local data_root = get_data_root()
_G.POKEMON_ACCESS_DATA_ROOT = data_root

local stubs_dir = this_dir .. "stubs" .. sep

-- No Tolk DLL / no HTTP stub: satisfy `require "tolk"` from data/*.lua with EmeraldAccess-style socket + console only.
local socket_voice = assert(loadfile(this_dir .. "src" .. sep .. "socket_voice.lua"))()
package.preload["tolk"] = function()
	return {
		output = socket_voice.output,
		silence = socket_voice.silence,
	}
end

local function engine_mode()
	local e = rawget(_G, "POKEMON_ACCESS_ENGINE")
	if type(e) == "string" then
		e = e:lower()
		if e == "native" or e == "legacy" then
			return e
		end
	end
	e = os.getenv("POKEMON_ACCESS_ENGINE")
	if type(e) == "string" then
		e = e:lower()
		if e == "native" or e == "legacy" then
			return e
		end
	end
	return "native"
end

local _engine = engine_mode()
local stub_names = { "win-controls", "crc32", "encoding" }
for _, name in ipairs(stub_names) do
	package.preload[name] = function()
		local path = stubs_dir .. name .. ".lua"
		local chunk, err = loadfile(path)
		if not chunk then
			error("BizHawk stub missing: " .. tostring(path) .. " — " .. tostring(err))
		end
		return chunk()
	end
end

package.preload["ffi"] = function()
	error(
		"LuaJIT FFI is not available in EmuHawk. You are loading upstream FFI modules.\n"
			.. "Use: File → Open Script → pokemon.lua from this bundle (from disk)."
	)
end

do
	local pl = package.loadlib
	function package.loadlib(path, sym)
		if sym == "luaopen_audio" and type(path) == "string" then
			local low = path:lower()
			-- plain find: literal ".dll", not a Lua pattern (%.dll as plain text never matches)
			if low:find("audio", 1, true) and low:find(".dll", 1, true) then
				return function()
					_G.audio = {
						play = function() end,
						stop = function() end,
						pitch = function() end,
					}
				end
			end
		end
		if pl then
			return pl(path, sym)
		end
		return nil, "package.loadlib not available"
	end
end

package.path = data_root .. "?.lua;" .. package.path

local compat = loadfile(this_dir .. "compat_bizhawk.lua")
if compat then
	compat()
end

-- BizHawk ships a `bit` compat that logs "deprecated, use & / << / >>" on every call — main loop spams the console.
-- Replace with a quiet Lua 5.4 implementation (unsigned 32-bit where luabitop would).
do
	local U = 0xFFFFFFFF
	local function u32(x)
		return x & U
	end

	_G.bit = {
		band = function(a, b)
			return u32(a) & u32(b)
		end,
		bor = function(a, b)
			return u32(a) | u32(b)
		end,
		bxor = function(a, b)
			return u32(a) ~ u32(b)
		end,
		bnot = function(x)
			return u32(~u32(x))
		end,
		lshift = function(a, n)
			n = n % 64
			if n >= 32 then
				return 0
			end
			return u32(u32(a) << n)
		end,
		rshift = function(a, n)
			n = n % 64
			if n >= 32 then
				return 0
			end
			return math.floor(u32(a) / (2 ^ n))
		end,
	}
end

-- Lua 5.4: global `unpack` removed (use `table.unpack`).
if unpack == nil and table.unpack then
	unpack = table.unpack
end

-- Lua 5.4: `math.pow` removed (use `^`). Polyfill in case an older cached copy of a module still calls it.
if math and rawget(math, "pow") == nil then
	math.pow = function(x, y)
		return x ^ y
	end
end

if _engine == "native" then
	dofile(this_dir .. "src" .. sep .. "main.lua")
else
	local legacy_warn =
		"[pokemon-access-bizhawk] LEGACY engine enabled (POKEMON_ACCESS_ENGINE=legacy). "
		.. "This path is for migration/debug only; default development target is native."
	console.writeline(legacy_warn)
	pcall(socket_voice.output, "提示：当前使用 legacy 调试模式，默认开发目标是 native。")
	dofile(data_root .. "pokemon.lua")
end
