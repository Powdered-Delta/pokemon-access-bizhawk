-- Pathfinding hazard mask: warps, step-trigger tiles, NPC occupancy (policy-dependent).
-- Shared by auto_walk BFS and pathfind voice (via plan_route).

return function(deps)
	local env = assert(deps.env, "path_grid: deps.env missing")
	local field = assert(deps.field, "path_grid: deps.field missing")
	local movement = deps.movement

	local function block_type(block)
		if movement and type(movement.block_type) == "function" then
			return movement.block_type(block)
		end
		return block and (block & 0x3FF) or 0
	end

	local function read_map_dimensions()
		if type(field.get_map_dimensions) == "function" then
			return field.get_map_dimensions()
		end
		if type(env.RAM_MAP_LAYOUT) ~= "number" then
			return nil, nil
		end
		local w = memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_WIDTH or 0))
		local h = memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_HEIGHT or 4))
		return w, h
	end

	local function read_map_block_pointer()
		if type(env.RAM_MAP_LAYOUT) ~= "number" then
			return nil
		end
		return memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_BLOCKS or 8))
	end

	local function read_block_at(ptr, width, x, y)
		if not ptr or ptr == 0 or not width then
			return nil
		end
		local offset = ((y + 7) * (width * 2)) + ((x + 7) * 2)
		return memory.readword(ptr + offset)
	end

	local function is_warp_metatile(tile_type)
		if type(field.is_warp_tile) == "function" then
			return field.is_warp_tile(tile_type)
		end
		if type(env.WARP_TILES) ~= "table" then
			return false
		end
		for _, v in pairs(env.WARP_TILES) do
			if tile_type == v then
				return true
			end
		end
		return false
	end

	local function is_hole_metatile(tile_type)
		if type(field.is_hole_tile) == "function" then
			return field.is_hole_tile(tile_type)
		end
		if type(env.HOLE_TILES) ~= "table" then
			return false
		end
		for _, v in pairs(env.HOLE_TILES) do
			if tile_type == v then
				return true
			end
		end
		return false
	end

	local function coord_key(x, y)
		return x .. "," .. y
	end

	local function is_endpoint(ctx, x, y)
		return (x == ctx.start_x and y == ctx.start_y) or (x == ctx.dest_x and y == ctx.dest_y)
	end

	local M = {}

	--- @param npc_policy "avoid"|"allow_battle"
	function M.new_context(start_x, start_y, dest_x, dest_y, npc_policy)
		start_x = math.floor(start_x)
		start_y = math.floor(start_y)
		dest_x = math.floor(dest_x)
		dest_y = math.floor(dest_y)
		local policy = (npc_policy == "allow_battle") and "allow_battle" or "avoid"

		local blocked = {}
		local function block_xy(x, y)
			if type(x) ~= "number" or type(y) ~= "number" then
				return
			end
			x, y = math.floor(x), math.floor(y)
			if is_endpoint({ start_x = start_x, start_y = start_y, dest_x = dest_x, dest_y = dest_y }, x, y) then
				return
			end
			blocked[coord_key(x, y)] = true
		end

		if type(field.get_warps) == "function" then
			for _, warp in ipairs(field.get_warps()) do
				if not warp.ignorable then
					block_xy(warp.x, warp.y)
				end
			end
		end

		if policy == "avoid" and type(field.get_objects) == "function" then
			for _, obj in ipairs(field.get_objects()) do
				if not obj.ignorable and obj.hazard == "occupies_tile" then
					block_xy(obj.x, obj.y)
				end
			end
		end

		if type(field.get_signposts) == "function" then
			for _, post in ipairs(field.get_signposts()) do
				if not post.ignorable then
					block_xy(post.x, post.y)
				end
			end
		end

		return {
			start_x = start_x,
			start_y = start_y,
			dest_x = dest_x,
			dest_y = dest_y,
			npc_policy = policy,
			blocked = blocked,
			ptr = read_map_block_pointer(),
			width = select(1, read_map_dimensions()),
			height = select(2, read_map_dimensions()),
		}
	end

	function M.is_hazard_blocked(ctx, x, y, block_word)
		if type(ctx) ~= "table" then
			return false
		end
		x, y = math.floor(x), math.floor(y)
		if is_endpoint(ctx, x, y) then
			return false
		end
		if ctx.blocked[coord_key(x, y)] then
			return true
		end
		if not ctx.ptr or ctx.ptr == 0 or not ctx.width then
			return false
		end
		local block = block_word
		if block == nil then
			block = read_block_at(ctx.ptr, ctx.width, x, y)
		end
		if block == nil then
			return false
		end
		local tile_type = block_type(block)
		if is_warp_metatile(tile_type) or is_hole_metatile(tile_type) then
			return true
		end
		return false
	end

	function M.describe_policy(npc_policy)
		if npc_policy == "allow_battle" then
			return "避开传送点与楼梯；NPC：可能进战斗"
		end
		return "避开传送点、楼梯与 NPC 占格"
	end

	return M
end
