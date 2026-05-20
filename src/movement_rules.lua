-- Movement rules for native path planning.
-- Keeps terrain/HM capability policy outside auto_walk.

return function(deps)
	local env = assert(deps.env, "movement_rules: deps.env missing")
	local opts = deps.opts or {}
	local caps = opts.capabilities or opts.moves or {}

	local M = {}

	local function truthy(v)
		return v == true or v == 1 or v == "1" or v == "true" or v == "yes"
	end

	local function env_or_opt(name, default)
		local v = opts[name]
		if v ~= nil then
			return v
		end
		v = rawget(_G, "POKEMON_ACCESS_" .. string.upper(name))
		if v ~= nil then
			return v
		end
		local e = os.getenv("POKEMON_ACCESS_" .. string.upper(name))
		if e ~= nil then
			return e
		end
		return default
	end

	local profile = rawget(_G, "POKEMON_ACCESS_PROFILE")
	local profile_move = profile and profile.toml and profile.toml.movement
	local default_badges = true
	if type(profile_move) == "table" and profile_move.require_badges ~= nil then
		default_badges = truthy(profile_move.require_badges)
	end
	local require_badges = truthy(env_or_opt("require_badges", default_badges))

	local function has_capability(name)
		local v = caps[name]
		if v == nil then
			v = rawget(_G, "POKEMON_ACCESS_CAN_" .. string.upper(name))
		end
		if v == nil then
			v = os.getenv("POKEMON_ACCESS_CAN_" .. string.upper(name))
		end
		return truthy(v)
	end

	local function has_badge(badge)
		if not require_badges then
			return true
		end
		if type(badge) ~= "number" or badge == 0 then
			return true
		end
		if type(env.RAM_SAVEBLOCK1_POINTER) ~= "number" or type(env.RAM_FLAGS) ~= "number" then
			return false
		end
		local save1 = memory.readdword(env.RAM_SAVEBLOCK1_POINTER)
		if not save1 or save1 == 0 then
			return false
		end
		local index = (env.BADGES_START or 0x867) + (badge - 1)
		local flag_byte = memory.readbyte(save1 + env.RAM_FLAGS + (index >> 3))
		return ((flag_byte >> (index % 8)) & 1) ~= 0
	end

	function M.has_capability(name)
		return has_capability(name)
	end

	function M.has_badge_for(name)
		local key = "BADGE_" .. string.upper(name)
		return has_badge(env[key])
	end

	function M.has_hm_access(name)
		return has_capability(name) and M.has_badge_for(name)
	end

	function M.block_type(block)
		if type(env.get_block_type) == "function" then
			local ok, value = pcall(env.get_block_type, block)
			if ok then
				return value
			end
		end
		return block and (block & 0x3FF) or 0
	end

	function M.block_elevation(block)
		if block == nil then
			return 0
		end
		return block >> 12
	end

	function M.block_impassable(block)
		if block == nil or block == 0x3FF then
			return true
		end
		return ((block & 0xC00) >> 10) ~= 0
	end

	local function table_contains(t, value)
		if type(t) ~= "table" then
			return false
		end
		for _, item in pairs(t) do
			if item == value then
				return true
			end
		end
		return false
	end

	function M.is_water_type(tile_type)
		if type(env.is_water) == "function" then
			local ok, value = pcall(env.is_water, tile_type)
			if ok then
				return value == true
			end
		end
		if type(env.is_water_tile) == "function" then
			local ok, value = pcall(env.is_water_tile, tile_type)
			if ok then
				return value == true
			end
		end
		return table_contains(env.WATER_TILES, tile_type)
	end

	function M.is_waterfall_type(tile_type)
		if type(env.is_waterfall) == "function" then
			local ok, value = pcall(env.is_waterfall, tile_type)
			if ok then
				return value == true
			end
		end
		if type(env.is_waterfall_tile) == "function" then
			local ok, value = pcall(env.is_waterfall_tile, tile_type)
			if ok then
				return value == true
			end
		end
		return false
	end

	function M.is_dive_type(tile_type)
		local configured = opts.dive_tiles or env.DIVE_TILES
		return table_contains(configured, tile_type)
	end

	function M.is_transition_blocked(current_block, next_block)
		local current_type = M.block_type(current_block)
		local next_type = M.block_type(next_block)
		local current_elevation = M.block_elevation(current_block)
		local next_elevation = M.block_elevation(next_block)

		if M.is_dive_type(next_type) and not M.has_hm_access("dive") then
			return true, "dive_required"
		end
		if M.is_waterfall_type(next_type) and not M.has_hm_access("waterfall") then
			return true, "waterfall_required"
		end

		if M.is_water_type(next_type) and not M.is_water_type(current_type) then
			if not M.has_hm_access("surf") then
				return true, "surf_required"
			end
		end

		if M.block_impassable(next_block) then
			return true, "impassable"
		end

		if current_elevation ~= 0 and next_elevation ~= 0 and next_elevation ~= 0xF and current_elevation ~= next_elevation then
			local entering_water = M.is_water_type(next_type) and M.has_hm_access("surf")
			local leaving_water = M.is_water_type(current_type) and M.has_hm_access("surf")
			if not entering_water and not leaving_water then
				return true, "elevation"
			end
		end

		return false, nil
	end

	function M.describe()
		local active = {}
		for _, name in ipairs({ "surf", "dive", "waterfall", "whirlpool", "cut" }) do
			if M.has_hm_access(name) then
				active[#active + 1] = name
			end
		end
		if #active == 0 then
			return "移动能力：未启用秘传技能。"
		end
		return "移动能力：" .. table.concat(active, ", ") .. "。"
	end

	return M
end
