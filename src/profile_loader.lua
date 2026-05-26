-- Resolve ROM profile (TOML) by SHA1, load Lua data pack via rom_pack_loader, apply RAM overrides.
--
-- Profiles root: POKEMON_ACCESS_ROM_PROFILES_PATH or bundle profiles/
-- Layout: gen3/<game>/{original,modded}/<sha1>.toml  (+ default.toml fallback)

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

local function file_exists(path)
	local f = io.open(path, "rb")
	if f then
		f:close()
		return true
	end
	return false
end

local function normalize_sha1(h)
	if type(h) ~= "string" then
		return nil
	end
	h = h:lower():gsub("%s+", "")
	if #h == 40 and h:match("^%x+$") then
		return h
	end
	return nil
end

local function get_rom_sha1()
	if gameinfo then
		if type(gameinfo.getromhash) == "function" then
			local ok, h = pcall(gameinfo.getromhash)
			h = normalize_sha1(ok and h or nil)
			if h then
				return h
			end
		end
		if type(gameinfo.romhash) == "function" then
			local ok, h = pcall(gameinfo.romhash)
			h = normalize_sha1(ok and h or nil)
			if h then
				return h
			end
		end
	end
	return nil
end

local function profiles_root()
	local override = rawget(_G, "POKEMON_ACCESS_ROM_PROFILES_PATH") or os.getenv("POKEMON_ACCESS_ROM_PROFILES_PATH")
	if type(override) == "string" and override ~= "" then
		return to_dir(override)
	end
	local bundle = rawget(_G, "POKEMON_ACCESS_BUNDLE_ROOT")
	if type(bundle) == "string" and bundle ~= "" then
		return to_dir(bundle) .. "profiles" .. sep
	end
	return ""
end

local function resolve_profile_path(profiles_dir, opts, sha1)
	local game = (opts and opts.game) or "emerald"
	local gen = (opts and opts.gen) or "gen3"
	local kinds = { "modded", "original" }
	if opts and type(opts.profile_kind) == "string" then
		kinds = { opts.profile_kind }
	end

	local candidates = {}
	if sha1 then
		for _, kind in ipairs(kinds) do
			candidates[#candidates + 1] = path_join(profiles_dir, gen, sep, game, sep, kind, sep) .. sha1 .. ".toml"
		end
	end
	for _, kind in ipairs(kinds) do
		candidates[#candidates + 1] = path_join(profiles_dir, gen, sep, game, sep, kind, sep) .. "default.toml"
	end

	for _, p in ipairs(candidates) do
		if file_exists(p) then
			return p, sha1
		end
	end
	return nil, sha1
end

local function table_copy_shallow(t)
	local out = {}
	for k, v in pairs(t) do
		out[k] = v
	end
	return out
end

local function apply_ram_overrides(env, ram_table)
	if type(ram_table) ~= "table" then
		return
	end
	for k, v in pairs(ram_table) do
		if type(k) == "string" and k:match("^RAM_") and v ~= nil then
			if type(v) == "number" or type(v) == "string" then
				env[k] = v
			end
		end
	end
end

local function build_pack_opts(profile, opts, fallback_data_root)
	local data = profile.data or {}
	local load = profile.load or {}
	local game = data.game or (opts and opts.game) or "emerald"
	local lang = data.lang or data.language or (opts and opts.data) or "en"
	local required = load.required_files
	if type(required) ~= "table" or #required == 0 then
		required = { "chars.lua", "memory.lua" }
	end
	local expansions = load.expansion_files
	if expansions == nil and opts then
		expansions = opts.expansion_files
	end

	local rel_root = data.root or data.bundle_relative_root or "data"
	local bundle = to_dir(rawget(_G, "POKEMON_ACCESS_BUNDLE_ROOT") or "")
	local data_root = fallback_data_root
	if type(rel_root) == "string" and rel_root ~= "" and bundle ~= "" then
		data_root = to_dir(bundle .. rel_root:gsub("[/\\]$", ""))
	elseif type(data_root) ~= "string" or data_root == "" then
		data_root = to_dir(bundle .. "data")
	end

	return {
		game = game,
		data = lang,
		required_files = required,
		expansion_files = expansions,
		data_root = data_root,
	}
end

local M = {}

---@param opts table|nil game, data, profile_kind, gen, required_files, ...
---@param fallback_data_root string|nil POKEMON_ACCESS_DATA_ROOT
---@return boolean ok
---@return table|nil env
---@return table|nil meta profile info (path, sha1, parsed toml, pack_opts)
---@return string|nil err
function M.load(opts, fallback_data_root)
	opts = opts or {}
	fallback_data_root = to_dir(fallback_data_root or rawget(_G, "POKEMON_ACCESS_DATA_ROOT") or "")

	local profiles_dir = profiles_root()
	if profiles_dir == "" then
		return false, nil, nil, "profiles root unknown (POKEMON_ACCESS_BUNDLE_ROOT missing)"
	end

	local sha1 = normalize_sha1(opts.rom_sha1) or get_rom_sha1()
	local profile_path, matched_sha1 = resolve_profile_path(profiles_dir, opts, sha1)
	if not profile_path then
		return false, nil, nil, "no profile TOML found under " .. profiles_dir
	end

	local bundle = to_dir(rawget(_G, "POKEMON_ACCESS_BUNDLE_ROOT") or "")
	local toml = assert(loadfile(bundle .. "src" .. sep .. "profile_toml.lua"))()
	local profile, perr = toml.load_file(profile_path)
	if not profile then
		return false, nil, nil, "profile parse: " .. tostring(perr)
	end

	local schema = (profile.meta and profile.meta.schema_version) or 1
	if type(schema) ~= "number" then
		schema = tonumber(schema) or 1
	end
	if schema > 1 then
		if console and console.writeline then
			console.writeline("[profile] warning: schema_version " .. tostring(schema) .. " > 1")
		end
	end

	local pack_opts = build_pack_opts(profile, opts, fallback_data_root)
	if type(pack_opts.data) == "string" and pack_opts.data ~= "" then
		local msg = rawget(_G, "message")
		if type(msg) == "table" and type(msg.set_strings) == "function" then
			msg.set_strings(pack_opts.data)
		end
	end
	local rom_pack = assert(loadfile(bundle .. "src" .. sep .. "rom_pack_loader.lua"))()
	local ok, env, err = rom_pack.load(pack_opts.data_root, pack_opts)
	if not ok then
		return false, nil, nil, err
	end

	apply_ram_overrides(env, profile.ram)

	local bootstrap = assert(loadfile(bundle .. "src" .. sep .. "rom_env_bootstrap.lua"))()
	bootstrap(env)

	local meta = {
		path = profile_path,
		sha1 = matched_sha1 or sha1,
		schema_version = schema,
		profile_kind = profile.meta and profile.meta.kind,
		title = profile.meta and profile.meta.title,
		game = pack_opts.game,
		lang = pack_opts.data,
		data_root = pack_opts.data_root,
		toml = profile,
	}

	_G.POKEMON_ACCESS_PROFILE = meta
	return true, env, meta, nil
end

function M.get_rom_sha1()
	return get_rom_sha1()
end

return M
