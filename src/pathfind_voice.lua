-- Speak BFS route to map list selection (upstream P / pathfind; does not inject joypad).

return function(deps)
	local voice = deps.voice
	local field = deps.field
	local map_nav = deps.map_nav
	local plan_steps = deps.plan_steps
	local message = deps.message or rawget(_G, "message")

	local KEY_TO_WORD = {
		Up = "up",
		Down = "down",
		Left = "left",
		Right = "right",
	}

	local M = {}

	function M.pathfind_to_selection()
		if not field.on_map() then
			voice.output(message.translate("not_map"))
			return
		end
		local obj = map_nav.get_current_object()
		if not obj or not obj.x or not obj.y then
			voice.output(message.translate("object_needed"))
			return
		end
		local px, py = field.get_player_xy()
		if not px or not py then
			voice.output(message.translate("not_map"))
			return
		end
		local steps, err = plan_steps(px, py, obj.x, obj.y)
		if not steps or #steps == 0 then
			voice.output(message.translate("no_path"))
			return
		end
		local parts = {}
		for _, step in ipairs(steps) do
			local word = KEY_TO_WORD[step.key] or string.lower(step.key or "")
			if word ~= "" then
				parts[#parts + 1] = message.translate(word)
			end
		end
		if #parts == 0 then
			voice.output(message.translate("no_path"))
			return
		end
		voice.output(table.concat(parts, ", "))
	end

	return M
end
