-- Emerald field RAM scanners (ported subset of upstream gba.lua for map object lists).

return function(deps)
	local env = deps.env
	local message = deps.message or rawget(_G, "message")

	local SPECIAL_FLAGS_START = 0x4000
	local connection_point = { "north", "south", "east", "west", "northeast" }

	local function hasbit(x, p)
		return bit.rshift(x, p) % 2 ~= 0
	end

	local function get_map_id()
		local save1 = memory.readdword(env.RAM_SAVEBLOCK1_POINTER)
		if not save1 or save1 == 0 then
			return nil
		end
		local group = memory.readbyte(save1 + (env.RAM_MAP_GROUP or 4))
		local number = memory.readbyte(save1 + (env.RAM_MAP_NUMBER or 5))
		return group * 256 + number
	end

	local function get_player_xy()
		local save1 = memory.readdword(env.RAM_SAVEBLOCK1_POINTER)
		if not save1 or save1 == 0 then
			return nil, nil
		end
		return memory.readword(save1 + (env.RAM_PLAYER_X or 0)), memory.readword(save1 + (env.RAM_PLAYER_Y or 2))
	end

	local function get_map_dimensions()
		if type(env.RAM_MAP_LAYOUT) ~= "number" then
			return nil, nil
		end
		local w = memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_WIDTH or 0))
		local h = memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_HEIGHT or 4))
		return w, h
	end

	local function check_coordinates_on_screen(x, y)
		local width, height = get_map_dimensions()
		if not width or not height then
			return false
		end
		width = width - 15
		height = height - 14
		return x >= 0 and y >= 0 and x <= width - 1 and y <= height - 1
	end

	local function get_flag(index)
		local flags_address
		if index < SPECIAL_FLAGS_START then
			flags_address = memory.readdword(env.RAM_SAVEBLOCK1_POINTER) + (env.RAM_FLAGS or 0)
		else
			flags_address = env.RAM_SPECIAL_FLAGS
			index = index - SPECIAL_FLAGS_START
		end
		local flag = index % 8
		local flag_byte = memory.readbyte(flags_address + bit.rshift(index, 3))
		return hasbit(flag_byte, flag)
	end

	local function is_warp_tile(tile_type)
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

	local function is_hole_tile(tile_type)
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

	local function read_block_at(x, y)
		if type(env.RAM_MAP_LAYOUT) ~= "number" then
			return nil
		end
		local width = memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_WIDTH or 0))
		local ptr = memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_BLOCKS or 8))
		if not width or not ptr or ptr == 0 then
			return nil
		end
		local offset = ((y + 7) * (width * 2)) + ((x + 7) * 2)
		return memory.readword(ptr + offset)
	end

	local function metatile_at(x, y)
		local block = read_block_at(x, y)
		if block == nil then
			return nil
		end
		return block & 0x3FF
	end

	local function get_blocks_type()
		if type(env.get_blocks_type) == "function" then
			return env.get_blocks_type()
		end
		return nil
	end

	local function get_name(mapid, obj)
		if type(env.names) == "table" and env.names[mapid] and env.names[mapid][obj.id] then
			return env.names[mapid][obj.id]
		end
		return obj.name
	end

	local function format_obj_name(mapid, obj)
		if type(env.format_names) == "function" then
			return env.format_names(get_name(mapid, obj))
		end
		return get_name(mapid, obj)
	end

	local function get_num_objects()
		if type(env.get_num_objects) == "function" then
			return env.get_num_objects()
		end
		local ev = memory.readdword(env.RAM_MAP_EVENT_HEADER_POINTER)
		if not ev or ev == 0 then
			return 0
		end
		return memory.readbyte(ev)
	end

	local function get_warps()
		local current_mapid = get_map_id()
		local eventstart = memory.readdword(env.RAM_MAP_EVENT_HEADER_POINTER)
		if not eventstart or eventstart == 0 then
			return {}
		end
		local warps = memory.readbyte(eventstart + 1)
		local results = {}
		local ptr = memory.readdword(eventstart + 8)
		for i = 1, warps do
			local x = memory.readword(ptr)
			local y = memory.readword(ptr + 2)
			if check_coordinates_on_screen(x, y) then
				local mt = metatile_at(x, y)
				if mt == nil or is_warp_tile(mt) then
					local mapid = memory.readbyte(ptr + 7) * 256 + memory.readbyte(ptr + 6)
					if mapid == 0x7F7F then
						local dynamic_warp = memory.readdword(env.RAM_SAVEBLOCK1_POINTER) + (env.RAM_DYNAMIC_WARP or 0)
						mapid = memory.readbyte(dynamic_warp) * 256 + memory.readbyte(dynamic_warp + 1)
					end
					local name = "Warp " .. i
					if type(env.get_map_name) == "function" then
						local mapname = env.get_map_name(mapid)
						if mapname ~= "" then
							name = mapname
						end
					end
					local warp = {
						x = x,
						y = y,
						name = name,
						type = "warp",
						id = "warp_" .. i,
						hazard = "step_trigger",
						ignorable = false,
					}
					warp.name = format_obj_name(current_mapid, warp)
					results[#results + 1] = warp
				end
			end
			ptr = ptr + 8
		end
		return results
	end

	local function get_signposts()
		local mapid = get_map_id()
		local eventstart = memory.readdword(env.RAM_MAP_EVENT_HEADER_POINTER)
		if not eventstart or eventstart == 0 then
			return {}
		end
		local signposts = memory.readbyte(eventstart + 3)
		local results = {}
		local ptr = memory.readdword(eventstart + 16)
		for i = 1, signposts do
			local x = memory.readword(ptr)
			local y = memory.readword(ptr + 2)
			if check_coordinates_on_screen(x, y) then
				local post = {
					x = x,
					y = y,
					name = message.translate("signpost") .. i,
					type = "signpost",
					id = "signpost_" .. i,
					hazard = "interact_adjacent",
					ignorable = false,
				}
				post.name = format_obj_name(mapid, post)
				results[#results + 1] = post
			end
			ptr = ptr + 12
		end
		return results
	end

	local function get_objects()
		local mapid = get_map_id()
		local count = get_num_objects()
		local ptr = memory.readdword(env.RAM_SAVEBLOCK1_POINTER) + (env.RAM_MAP_OBJECTS or 0)
		local results = {}
		for i = 1, count do
			local flag = bit.band(memory.readword(ptr + 20), 0x3FFF)
			local movement = memory.readbyte(ptr + 9)
			local visible = movement ~= 0x4C
			if flag ~= 0 then
				visible = visible and not get_flag(flag)
			end
			if visible then
				local sprite = memory.readbyte(ptr + 1)
				local x = memory.readword(ptr + 4)
				local y = memory.readword(ptr + 6)
				if check_coordinates_on_screen(x, y) then
					local name = message.translate("object") .. i .. string.format(", %x", sprite)
					if type(env.sprites) == "table" and env.sprites[sprite] ~= nil and type(env.format_names) == "function" then
						name = env.format_names(env.sprites[sprite])
					end
					local object = {
						x = x,
						y = y,
						sprite = sprite,
						movement = movement,
						name = name,
						type = "object",
						id = "object_" .. i,
						hazard = "occupies_tile",
						ignorable = false,
					}
					object.name = format_obj_name(mapid, object)
					results[#results + 1] = object
				end
			end
			ptr = ptr + 24
		end
		return results
	end

	local function get_connections()
		local results = {}
		local header = memory.readdword(env.RAM_MAP_CONNECTION_HEADER_POINTER)
		if not header or header == 0 then
			return results
		end
		local connections = memory.readword(header)
		local ptr = memory.readdword(header + 4)
		for i = 1, connections do
			local dir = memory.readbyte(ptr)
			if dir < 5 then
				local mapid = memory.readbyte(ptr + 8) * 256 + memory.readbyte(ptr + 9)
				local dir_name = connection_point[dir + 1] or "?"
				local name = message.translate("connection_to", message.translate(dir_name))
				if type(env.get_map_name) == "function" then
					local mapname = env.get_map_name(mapid)
					if mapname ~= "" then
						name = name .. ", " .. mapname
					end
				end
				results[#results + 1] = {
					type = "connection",
					direction = dir_name,
					map = mapid,
					name = name,
					id = "connection_" .. dir,
				}
			end
			ptr = ptr + 12
		end
		return results
	end

	local function filter_list(objects, filter)
		if filter == 1 then
			return
		end
		local filter_key
		if filter == 2 then
			filter_key = "warp"
		elseif filter == 3 then
			filter_key = "connection"
		elseif filter == 4 then
			filter_key = "signpost"
		elseif filter == 5 then
			filter_key = "object"
		else
			return
		end
		local i = 1
		while i <= #objects do
			if objects[i].type ~= filter_key then
				table.remove(objects, i)
			else
				i = i + 1
			end
		end
	end

	local function collect_map_objects(filter)
		local mapid = get_map_id()
		local objects = {}
		for _, w in ipairs(get_warps()) do
			objects[#objects + 1] = w
		end
		for _, c in ipairs(get_connections()) do
			objects[#objects + 1] = c
		end
		for _, s in ipairs(get_signposts()) do
			objects[#objects + 1] = s
		end
		for _, o in ipairs(get_objects()) do
			objects[#objects + 1] = o
		end
		filter_list(objects, filter or 1)
		return { mapid = mapid, objects = objects }
	end

	return {
		get_map_id = get_map_id,
		get_player_xy = get_player_xy,
		get_map_dimensions = get_map_dimensions,
		get_warps = get_warps,
		get_signposts = get_signposts,
		get_objects = get_objects,
		is_warp_tile = is_warp_tile,
		is_hole_tile = is_hole_tile,
		read_block_at = read_block_at,
		get_map_name = function()
			local id = get_map_id()
			if id and type(env.get_map_name) == "function" then
				local ok, result = pcall(env.get_map_name, id)
				if ok and type(result) == "string" then
					return result
				end
				if console and console.writeline then
					console.writeline("[emerald_field] get_map_name failed: " .. tostring(result))
				end
			end
			if type(env.maps) == "table" and env.maps[id] then
				local n = env.maps[id]
				if type(env.format_names) == "function" then
					return env.format_names(n)
				end
				return tostring(n)
			end
			return message.translate("map") .. tostring(id)
		end,
		collect_map_objects = collect_map_objects,
		on_map = function()
			if type(env.can_auto_walk) == "function" then
				return env.can_auto_walk()
			end
			return true
		end,
	}
end
