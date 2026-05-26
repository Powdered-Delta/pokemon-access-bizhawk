-- Load pokemon-access-style ROM data pack into an isolated environment (Lua 5.4).
-- Same phase order as data/pokemon.lua: load_game + load_data (maps/sprites, optional core.lua).
--
-- Usage:
--   _G.POKEMON_ACCESS_BUNDLE_ROOT = this_dir  -- with trailing sep (set by launcher)
--   local load_pack = assert(loadfile(bundle .. "src/rom_pack_loader.lua"))
--   local rom_pack = load_pack()
--   local ok, env, err = rom_pack.load(data_root, {
--     game = "emerald", data = "en",
--     required_files = { "chars.lua", "memory.lua" },  -- from gba.lua / gb.lua
--     expansion_files = nil,  -- optional list of names without .lua
--   })
--
-- `env` holds new globals defined by the pack (e.g. RAM_*). Metatable __index = _G so
-- config chunks can call memory.* etc. New assignments go into `env`, not _G.

local sep = package.config:sub(1, 1)

local function to_dir(s)
	s = tostring(s or "")
	if s == "" then
		return ""
	end
	if s:sub(-1) ~= "/" and s:sub(-1) ~= "\\" then
		s = s .. sep
	end
	return s
end

local function path_join(...)
	local t = { ... }
	local r = t[1]
	for i = 2, #t do
		r = r .. t[i]
	end
	return r
end

local function make_rom_env()
	return setmetatable({}, { __index = _G })
end

local function run_file(env, path)
	local c, err = loadfile(path, "t", env)
	if not c then
		return false, err or path
	end
	local ok, perr = pcall(c)
	if not ok then
		return false, perr
	end
	return true
end

local M = {}

---@param data_root string trailing sep; e.g. POKEMON_ACCESS_DATA_ROOT
---@param opts table game, data, required_files: string[], expansion_files: string[]|nil
---@return boolean ok
---@return table|nil env isolated env with ROM globals
---@return string|nil err
function M.load(data_root, opts)
	if type(data_root) ~= "string" or data_root == "" then
		return false, nil, "data_root empty"
	end
	data_root = to_dir(data_root)
	local game = opts.game
	local data = opts.data
	local required = opts.required_files
	local expansions = opts.expansion_files
	if type(game) ~= "string" or type(data) ~= "string" then
		return false, nil, "opts.game and opts.data must be strings"
	end
	if type(required) ~= "table" then
		return false, nil, "opts.required_files must be a table"
	end

	local env = make_rom_env()
	env.names = {}
	local names_path = path_join(data_root, "names_" .. game .. "_" .. data .. ".lua")
	do
		local f = io.open(names_path, "rb")
		if f then
			f:close()
			run_file(env, names_path)
		end
	end
	local base = path_join(data_root, "game", sep, game, sep, data, sep)

	for _, name in ipairs(required) do
		local ok, err = run_file(env, base .. name)
		if not ok then
			return false, nil, "required " .. name .. ": " .. tostring(err)
		end
	end

	local core_file = env.core_file
	if type(core_file) ~= "string" or core_file == "" then
		return false, nil, "core_file not set after required_files"
	end

	local common_path = path_join(data_root, "game", sep, "common", sep) .. core_file .. ".lua"
	local ok, err = run_file(env, common_path)
	if not ok then
		return false, nil, "common " .. core_file .. ".lua: " .. tostring(err)
	end

	local main_path = path_join(data_root, "game", sep, game, sep) .. "main.lua"
	do
		local f = io.open(main_path, "rb")
		if f then
			f:close()
			ok, err = run_file(env, main_path)
			if not ok then
				return false, nil, "main.lua: " .. tostring(err)
			end
		end
	end

	if type(expansions) == "table" then
		for _, name in ipairs(expansions) do
			if type(name) == "string" and name ~= "" then
				local ep = path_join(data_root, "game", sep, "expansion", sep, game, sep) .. name .. ".lua"
				ok, err = run_file(env, ep)
				if not ok then
					return false, nil, "expansion " .. name .. ": " .. tostring(err)
				end
			end
		end
	end

	for _, name in ipairs({ "maps.lua", "sprites.lua" }) do
		local p = base .. name
		local f = io.open(p, "rb")
		if f then
			f:close()
			ok, err = run_file(env, p)
			if not ok then
				return false, nil, name .. ": " .. tostring(err)
			end
		end
	end

	local core_extra = base .. "core.lua"
	do
		local f = io.open(core_extra, "rb")
		if f then
			f:close()
			ok, err = run_file(env, core_extra)
			if not ok then
				return false, nil, "core.lua: " .. tostring(err)
			end
		end
	end

	return true, env, nil
end

return M
