-- Upstream pokemon-access hotkeys (M / J / K / L / T / P) for native emerald engine.

return function(deps)
	local voice = deps.voice
	local input_keys = deps.input_keys
	local map_nav = deps.map_nav
	local pathfind = deps.pathfind
	local auto_walk = deps.auto_walk
	local message = rawget(_G, "message")

	local last_pressed = {}
	local pathfind_hm_available = false
	local pathfind_hm_all = false

	local bindings = {
		{ combo = { "m" }, fn = function()
			map_nav.read_map_name()
		end },
		{ combo = { "j" }, fn = function()
			map_nav.read_previous_item()
		end },
		{ combo = { "k" }, fn = function()
			map_nav.read_current_item()
		end },
		{ combo = { "k", "shift" }, fn = function()
			if not map_nav.on_map() then
				voice.output(message and message.translate("not_map") or "Not on a map.")
				return
			end
			local obj = map_nav.get_current_object()
			if not obj or type(obj.x) ~= "number" or type(obj.y) ~= "number" then
				voice.output("当前项没有地图坐标，无法设为自动行走目标。")
				return
			end
			auto_walk.set_target(obj.x, obj.y, obj.name)
		end },
		{ combo = { "l" }, fn = function()
			map_nav.read_next_item()
		end },
		{ combo = { "j", "shift" }, fn = function()
			map_nav.previous_filter()
		end },
		{ combo = { "l", "shift" }, fn = function()
			map_nav.next_filter()
		end },
		{ combo = { "t" }, fn = function()
			voice.output("文本朗读（T）尚未移植到原生引擎；将对接 get_textbox / 窗口行读取。")
		end },
		{ combo = { "p" }, fn = function()
			pathfind.pathfind_to_selection()
		end },
		{ combo = { "p", "shift" }, fn = function()
			if not pathfind_hm_available and not pathfind_hm_all then
				pathfind_hm_available = true
				voice.output(message and message.translate("use_hm_available") or "Use available HMs")
			elseif pathfind_hm_available then
				pathfind_hm_available = false
				pathfind_hm_all = true
				voice.output(message and message.translate("use_hm_all") or "Use all HMs")
			else
				pathfind_hm_all = false
				voice.output(message and message.translate("not_use_hm") or "Do not use HMs")
			end
		end },
	}

	local M = {}

	function M.tick()
		local kbd = input.get and input.get() or {}
		local pressed = input_keys.sorted_pressed(kbd)
		if #pressed == 0 then
			last_pressed = pressed
			return
		end
		for _, bind in ipairs(bindings) do
			if input_keys.edge_combo(pressed, last_pressed, bind.combo) then
				if type(voice.silence) == "function" then
					voice.silence()
				end
				bind.fn()
				break
			end
		end
		last_pressed = pressed
	end

	function M.describe()
		local walk_key = "G"
		if auto_walk and type(auto_walk.describe_hotkeys) == "function" then
			local d = auto_walk.describe_hotkeys()
			local w = d:match("([^%s]+) 启动")
			if w then
				walk_key = w
			end
		end
		return table.concat({
			"上游热键：M 地图名，J/K/L 上一项/当前/下一项，Shift+J/L 切换列表筛选，",
			"Shift+K 将当前项设为自动行走目标，T 文本（待移植），P 播报路径，Shift+P 秘传模式。",
			"自动行走：" .. walk_key .. " 绕行启动，Shift+" .. walk_key .. " 允许经 NPC，O 状态，ESC 停止。",
		}, "")
	end

	return M
end
