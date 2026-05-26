-- Map object list navigation (upstream J / K / L and Shift+J / Shift+L filters).

return function(deps)
	local voice = deps.voice
	local field = deps.field
	local message = deps.message or rawget(_G, "message")

	local FILTER_ALL = 1
	local FILTER_WARPS = 2
	local FILTER_CONNECTIONS = 3
	local FILTER_SIGNPOSTS = 4
	local FILTER_OBJECTS = 5

	local state = {
		current_item = 1,
		current_map = nil,
		current_item_filter = FILTER_ALL,
	}

	local function reset_index(info)
		if info.mapid ~= state.current_map then
			state.current_item = 1
			state.current_map = info.mapid
		elseif info.objects[state.current_item] == nil then
			state.current_item = 1
		end
	end

	local function direction_text(x, y, destx, desty)
		local s = ""
		if y > desty then
			s = (y - desty) .. " " .. message.translate("up")
		elseif y < desty then
			s = (desty - y) .. " " .. message.translate("down")
		end
		if x > destx then
			s = s .. " " .. (x - destx) .. " " .. message.translate("left")
		elseif x < destx then
			s = s .. " " .. (destx - x) .. " " .. message.translate("right")
		end
		return s
	end

	local function read_item(item)
		local px, py = field.get_player_xy()
		local mapid = field.get_map_id()
		local s = item.name or item.id or "?"
		if item.x and px and py then
			s = s .. ": " .. direction_text(px, py, item.x, item.y) .. "; "
		end
		if item.facing then
			s = s .. string.format(message.translate("facing"), tostring(item.facing))
		end
		voice.output(s)
	end

	local function read_current()
		local info = field.collect_map_objects(state.current_item_filter)
		reset_index(info)
		local item = info.objects[state.current_item]
		if item then
			read_item(item)
		else
			voice.output(message.translate("empty_list"))
		end
	end

	local M = {}

	function M.read_map_name()
		voice.output(field.get_map_name())
	end

	function M.read_current_item()
		if not field.on_map() then
			voice.output(message.translate("not_map"))
			return
		end
		read_current()
	end

	function M.read_next_item()
		if not field.on_map() then
			voice.output(message.translate("not_map"))
			return
		end
		local info = field.collect_map_objects(state.current_item_filter)
		reset_index(info)
		state.current_item = state.current_item + 1
		if state.current_item > #info.objects then
			state.current_item = 1
		end
		read_current()
	end

	function M.read_previous_item()
		if not field.on_map() then
			voice.output(message.translate("not_map"))
			return
		end
		local info = field.collect_map_objects(state.current_item_filter)
		reset_index(info)
		state.current_item = state.current_item - 1
		if state.current_item == 0 or state.current_item > #info.objects then
			state.current_item = #info.objects
		end
		if state.current_item < 1 then
			state.current_item = 1
		end
		read_current()
	end

	local function filter_label()
		if state.current_item_filter == FILTER_WARPS then
			return message.translate("warps")
		elseif state.current_item_filter == FILTER_CONNECTIONS then
			return message.translate("connections")
		elseif state.current_item_filter == FILTER_SIGNPOSTS then
			return message.translate("signposts")
		elseif state.current_item_filter == FILTER_OBJECTS then
			return message.translate("objects")
		end
		return message.translate("all")
	end

	function M.read_current_filter()
		voice.output(filter_label())
		state.current_item = 1
		read_current()
	end

	function M.next_filter()
		state.current_item_filter = state.current_item_filter + 1
		if state.current_item_filter > FILTER_OBJECTS then
			state.current_item_filter = FILTER_ALL
		end
		M.read_current_filter()
	end

	function M.previous_filter()
		state.current_item_filter = state.current_item_filter - 1
		if state.current_item_filter < FILTER_ALL then
			state.current_item_filter = FILTER_OBJECTS
		end
		M.read_current_filter()
	end

	function M.get_current_object()
		local info = field.collect_map_objects(state.current_item_filter)
		reset_index(info)
		return info.objects[state.current_item]
	end

	function M.on_map()
		return field.on_map()
	end

	return M
end
