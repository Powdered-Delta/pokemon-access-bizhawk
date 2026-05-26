-- Native auto-walk controller (M3).
-- Grid BFS planning, scene pause/resume, stuck replan, manual interrupt.

return function(deps)
	local voice = assert(deps.voice, "auto_walk: deps.voice missing")
	local env = assert(deps.env, "auto_walk: deps.env missing")
	local movement = assert(deps.movement, "auto_walk: deps.movement missing")
	local map_nav = deps.map_nav
	local path_grid = deps.path_grid
	local opts = deps.opts or {}

	local M = {}
	local PHASE_IDLE = "idle"
	local PHASE_WALKING = "walking"
	local PHASE_PAUSED = "paused"

	local state = {
		phase = PHASE_IDLE,
		target_x = nil,
		target_y = nil,
		strategy = "x_first",
		stuck_frames = 0,
		replans = 0,
		last_x = nil,
		last_y = nil,
		start_map = nil,
		steps = nil,
		step_index = 1,
		expect_x = nil,
		expect_y = nil,
		pause_reason = nil,
		pause_announced = false,
		npc_policy = "avoid",
	}
	local pending_npc_policy = nil
	local last_hotkeys = {}
	local joypad_mode = nil

	local cfg = {
		start_key = tostring(opts.start_key or "G"),
		status_key = tostring(opts.status_key or "O"),
		stuck_threshold = tonumber(opts.stuck_threshold) or 20,
		max_replans = tonumber(opts.max_replans) or 4,
		allow_map_change = opts.allow_map_change == true,
		pause_on_scene = opts.pause_on_scene ~= false,
		resume_after_scene = opts.resume_after_scene ~= false,
		npc_policy = (opts.npc_policy == "allow_battle") and "allow_battle" or "avoid",
		battle_start_combo = opts.battle_start_combo ~= false,
	}
	local DIRS = {
		{ key = "Up", dx = 0, dy = -1 },
		{ key = "Down", dx = 0, dy = 1 },
		{ key = "Left", dx = -1, dy = 0 },
		{ key = "Right", dx = 1, dy = 0 },
	}

	local function get_target()
		local t = opts.target
		if type(t) == "table" and type(t.x) == "number" and type(t.y) == "number" then
			return math.floor(t.x), math.floor(t.y)
		end
		local s = rawget(_G, "POKEMON_ACCESS_AUTO_WALK_TARGET") or os.getenv("POKEMON_ACCESS_AUTO_WALK_TARGET")
		if type(s) == "string" then
			local sx, sy = s:match("^%s*(-?%d+)%s*,%s*(-?%d+)%s*$")
			if sx and sy then
				return tonumber(sx), tonumber(sy)
			end
		end
		return nil, nil
	end

	local function target_from_map_list()
		if type(map_nav) ~= "table" or type(map_nav.get_current_object) ~= "function" then
			return nil, nil
		end
		if type(map_nav.on_map) == "function" and not map_nav.on_map() then
			return nil, nil
		end
		local obj = map_nav.get_current_object()
		if obj and type(obj.x) == "number" and type(obj.y) == "number" then
			return math.floor(obj.x), math.floor(obj.y)
		end
		return nil, nil
	end

	--- Configured target, else current J/K/L list item with x,y.
	local function resolve_target()
		local tx, ty = get_target()
		if tx ~= nil and ty ~= nil then
			return tx, ty, false
		end
		tx, ty = target_from_map_list()
		if tx ~= nil and ty ~= nil then
			return tx, ty, true
		end
		return nil, nil, false
	end

	local function persist_target(tx, ty)
		opts.target = { x = tx, y = ty }
		rawset(_G, "POKEMON_ACCESS_AUTO_WALK_TARGET", string.format("%d,%d", tx, ty))
	end

	local function normalize_keys(kbd)
		local out = {}
		for k, v in pairs(kbd or {}) do
			if v then
				out[string.lower(tostring(k))] = true
			end
		end
		return out
	end

	local function key_pressed_now(keys, key)
		return keys[string.lower(key)] == true
	end

	local function is_hotkey_edge(keys, key)
		local kk = string.lower(key)
		local now = keys[kk] == true
		local before = last_hotkeys[kk] == true
		last_hotkeys[kk] = now
		return now and not before
	end

	local function read_pos()
		if type(env.RAM_SAVEBLOCK1_POINTER) ~= "number" then
			return nil, nil
		end
		local save1 = memory.readdword(env.RAM_SAVEBLOCK1_POINTER)
		if not save1 or save1 == 0 then
			return nil, nil
		end
		local x = memory.readword(save1 + (env.RAM_PLAYER_X or 0))
		local y = memory.readword(save1 + (env.RAM_PLAYER_Y or 2))
		return x, y
	end

	local function read_map_id()
		if type(env.RAM_SAVEBLOCK1_POINTER) ~= "number" then
			return nil
		end
		local save1 = memory.readdword(env.RAM_SAVEBLOCK1_POINTER)
		if not save1 or save1 == 0 then
			return nil
		end
		local group = memory.readbyte(save1 + (env.RAM_MAP_GROUP or 4))
		local number = memory.readbyte(save1 + (env.RAM_MAP_NUMBER or 5))
		return group * 256 + number
	end

	local function in_battle()
		if type(env.RAM_IN_BATTLE) ~= "number" then
			return false
		end
		return memory.readbyte(env.RAM_IN_BATTLE) ~= 0
	end

	local function in_overworld_callbacks()
		if type(env.RAM_CALLBACK1) == "number" and type(env.ROM_CB_OVERWORLD) == "number" then
			if memory.readdword(env.RAM_CALLBACK1) ~= env.ROM_CB_OVERWORLD then
				return false
			end
		end
		if type(env.RAM_CALLBACK2) == "number" and type(env.ROM_CB_OVERWORLD_BASIC) == "number" then
			if memory.readdword(env.RAM_CALLBACK2) ~= env.ROM_CB_OVERWORLD_BASIC then
				return false
			end
		end
		return true
	end

	local function can_control_avatar()
		if type(env.can_auto_walk) == "function" then
			local ok, result = pcall(env.can_auto_walk)
			if ok then
				return result == true
			end
		end
		if in_battle() then
			return false
		end
		return in_overworld_callbacks()
	end

	local function scene_block_reason()
		if in_battle() then
			return "battle"
		end
		if not in_overworld_callbacks() then
			return "scene"
		end
		if not can_control_avatar() then
			return "dialog"
		end
		return nil
	end

	local function joypad_set_raw(payload)
		if joypad_mode == 1 then
			return pcall(joypad.set, payload)
		elseif joypad_mode == 2 then
			return pcall(joypad.set, 1, payload)
		elseif joypad_mode == 3 then
			return pcall(joypad.set, payload, 1)
		end
		local ok = pcall(joypad.set, payload)
		if ok then
			joypad_mode = 1
			return true
		end
		ok = pcall(joypad.set, 1, payload)
		if ok then
			joypad_mode = 2
			return true
		end
		ok = pcall(joypad.set, payload, 1)
		if ok then
			joypad_mode = 3
			return true
		end
		return false
	end

	local function clear_joypad()
		joypad_set_raw({})
	end

	local function press_direction(dir)
		if not dir then
			return
		end
		joypad_set_raw({ [dir] = true })
	end

	local function read_map_dimensions()
		if type(env.RAM_MAP_LAYOUT) ~= "number" then
			return nil
		end
		local width = memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_WIDTH or 0))
		local height = memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_HEIGHT or 4))
		if not width or not height or width <= 0 or height <= 0 then
			return nil, nil
		end
		return width, height
	end

	local function read_map_block_pointer()
		if type(env.RAM_MAP_LAYOUT) ~= "number" then
			return nil
		end
		return memory.readdword(env.RAM_MAP_LAYOUT + (env.RAM_MAP_BLOCKS or 8))
	end

	local function map_read_block(ptr, width, x, y)
		if not ptr or ptr == 0 then
			return nil
		end
		local offset = ((y + 7) * (width * 2)) + ((x + 7) * 2)
		return memory.readword(ptr + offset)
	end

	local function dir_priority(x, y)
		local dx = state.target_x - x
		local dy = state.target_y - y
		local pref_h
		local pref_v
		if dx >= 0 then
			pref_h = DIRS[4]
		else
			pref_h = DIRS[3]
		end
		if dy >= 0 then
			pref_v = DIRS[2]
		else
			pref_v = DIRS[1]
		end

		local rev_h = (pref_h == DIRS[4]) and DIRS[3] or DIRS[4]
		local rev_v = (pref_v == DIRS[2]) and DIRS[1] or DIRS[2]
		if state.strategy == "x_first" then
			return { pref_h, pref_v, rev_h, rev_v }
		end
		return { pref_v, pref_h, rev_v, rev_h }
	end

	local function build_steps(parent, width, start_x, start_y, dest_x, dest_y)
		local function idx(x, y)
			return y * width + x
		end
		local rev = {}
		local x, y = dest_x, dest_y
		while not (x == start_x and y == start_y) do
			local p = parent[idx(x, y)]
			if not p then
				return nil
			end
			table.insert(rev, { key = p.key, x = x, y = y })
			x, y = p.x, p.y
		end
		local steps = {}
		for i = #rev, 1, -1 do
			steps[#steps + 1] = rev[i]
		end
		return steps
	end

	local function plan_steps(start_x, start_y, dest_x, dest_y, npc_policy)
		local width, height = read_map_dimensions()
		local ptr = read_map_block_pointer()
		if not width or not height or not ptr or ptr == 0 then
			return nil, "map layout unavailable"
		end
		if start_x < 0 or start_y < 0 or start_x >= width or start_y >= height then
			return nil, "start out of map bounds"
		end
		if dest_x < 0 or dest_y < 0 or dest_x >= width or dest_y >= height then
			return nil, "target out of map bounds"
		end

		local policy = (npc_policy == "allow_battle") and "allow_battle" or state.npc_policy or cfg.npc_policy
		local hazard_ctx = nil
		if path_grid and type(path_grid.new_context) == "function" then
			hazard_ctx = path_grid.new_context(start_x, start_y, dest_x, dest_y, policy)
		end

		local function idx(x, y)
			return y * width + x
		end
		local visited = {}
		local parent = {}
		local qx = { start_x }
		local qy = { start_y }
		local head = 1
		local tail = 1
		visited[idx(start_x, start_y)] = true

		while head <= tail do
			local x = qx[head]
			local y = qy[head]
			head = head + 1
			if x == dest_x and y == dest_y then
				return build_steps(parent, width, start_x, start_y, dest_x, dest_y), nil
			end

			local current_block = map_read_block(ptr, width, x, y)
			for _, dir in ipairs(dir_priority(x, y)) do
				local nx = x + dir.dx
				local ny = y + dir.dy
				if nx >= 0 and ny >= 0 and nx < width and ny < height then
					local nidx = idx(nx, ny)
					if not visited[nidx] then
						local next_block = map_read_block(ptr, width, nx, ny)
						local blocked = movement.is_transition_blocked(current_block, next_block)
						if not blocked and hazard_ctx and path_grid.is_hazard_blocked then
							if path_grid.is_hazard_blocked(hazard_ctx, nx, ny, next_block) then
								blocked = true
							end
						end
						if not blocked then
							visited[nidx] = true
							parent[nidx] = { x = x, y = y, key = dir.key }
							tail = tail + 1
							qx[tail] = nx
							qy[tail] = ny
						end
					end
				end
			end
		end
		return nil, "no path found"
	end

	local function plan_failure_message(err)
		if err == "no path found" and state.npc_policy == "avoid" then
			return "无法绕行到达目标。可按 Shift+G 尝试允许经过 NPC（可能进战斗）。"
		end
		if err == "no path found" then
			return "无法规划到目标的路径。"
		end
		return "无法规划到目标的路径。"
	end

	local function start_or_replan(from_x, from_y)
		local steps, err = plan_steps(from_x, from_y, state.target_x, state.target_y, state.npc_policy)
		if not steps or #steps == 0 then
			return false, err or "no path"
		end
		state.steps = steps
		state.step_index = 1
		state.expect_x = nil
		state.expect_y = nil
		return true
	end

	local function reset_session_fields()
		state.target_x = nil
		state.target_y = nil
		state.strategy = "x_first"
		state.stuck_frames = 0
		state.replans = 0
		state.last_x = nil
		state.last_y = nil
		state.start_map = nil
		state.steps = nil
		state.step_index = 1
		state.expect_x = nil
		state.expect_y = nil
		state.pause_reason = nil
		state.pause_announced = false
	end

	local function stop(reason, spoken)
		state.phase = PHASE_IDLE
		reset_session_fields()
		clear_joypad()
		if reason then
			console.writeline("[native:auto-walk] " .. reason)
		end
		if spoken then
			voice.output(spoken)
		end
	end

	local PAUSE_MESSAGES = {
		battle = "进入战斗，自动行走已暂停。",
		scene = "当前无法自由移动，自动行走已暂停。",
		dialog = "对话或菜单中，自动行走已暂停。",
	}

	local function enter_pause(reason)
		if state.phase ~= PHASE_WALKING and state.phase ~= PHASE_PAUSED then
			return
		end
		state.phase = PHASE_PAUSED
		state.pause_reason = reason or "scene"
		clear_joypad()
		state.stuck_frames = 0
		state.expect_x = nil
		state.expect_y = nil
		if state.pause_announced and state.pause_reason == reason then
			return
		end
		state.pause_announced = true
		local msg = PAUSE_MESSAGES[reason] or PAUSE_MESSAGES.scene
		voice.output(msg)
		console.writeline("[native:auto-walk] paused: " .. tostring(reason))
	end

	local function try_resume()
		if state.phase ~= PHASE_PAUSED then
			return
		end
		if not cfg.resume_after_scene then
			return
		end
		if scene_block_reason() then
			return
		end

		local x, y = read_pos()
		if x == nil or y == nil then
			stop("coordinate read failed on resume", "坐标读取失败，自动行走停止。")
			return
		end
		if x == state.target_x and y == state.target_y then
			stop("target reached after pause", "已到达目标地点。")
			return
		end

		local ok, perr = start_or_replan(x, y)
		if not ok then
			stop("resume replan failed: " .. tostring(perr), "无法继续规划路径，自动行走停止。")
			return
		end

		state.phase = PHASE_WALKING
		state.pause_reason = nil
		state.pause_announced = false
		state.stuck_frames = 0
		state.last_x, state.last_y = x, y
		voice.output("自动行走继续。")
		console.writeline("[native:auto-walk] resumed")
	end

	local function policy_announce()
		if path_grid and type(path_grid.describe_policy) == "function" then
			return path_grid.describe_policy(state.npc_policy)
		end
		if state.npc_policy == "allow_battle" then
			return "避开传送点与楼梯；NPC：可能进战斗"
		end
		return "避开传送点、楼梯与 NPC 占格"
	end

	local function start_with_policy(npc_policy)
		pending_npc_policy = (npc_policy == "allow_battle") and "allow_battle" or "avoid"
		start()
	end

	local function start()
		if pending_npc_policy then
			state.npc_policy = pending_npc_policy
			pending_npc_policy = nil
		else
			state.npc_policy = cfg.npc_policy
		end
		local tx, ty, from_list = resolve_target()
		if tx == nil or ty == nil then
			voice.output(
				"未设置自动行走目标。请先在地图上按 Shift+K 将当前列表项设为目标，"
					.. "或用 J、K、L 选中带坐标的项后直接按 G；"
					.. "也可在配置里设置 autowalk.target 或 POKEMON_ACCESS_AUTO_WALK_TARGET=x,y。"
					.. "注意：BizHawk 默认 F6 为读档槽 6，本功能请用 G 键。"
			)
			return
		end
		if from_list then
			persist_target(tx, ty)
		end
		local x, y = read_pos()
		if x == nil or y == nil then
			voice.output("无法读取玩家坐标，自动行走未启动。")
			return
		end
		if x == tx and y == ty then
			voice.output("当前位置已是目标地点。")
			return
		end

		reset_session_fields()
		state.target_x = tx
		state.target_y = ty
		state.last_x = x
		state.last_y = y
		state.start_map = read_map_id()

		local block = scene_block_reason()
		if block and cfg.pause_on_scene then
			state.phase = PHASE_PAUSED
			state.pause_reason = block
			state.pause_announced = false
			enter_pause(block)
			voice.output(string.format("自动行走已设定目标 %d %d，等待场景就绪后继续。", tx, ty))
			return
		end

		local ok, perr = start_or_replan(x, y)
		if not ok then
			stop("initial plan failed: " .. tostring(perr), plan_failure_message(perr))
			return
		end
		state.phase = PHASE_WALKING
		local prefix = from_list and "使用当前列表项，" or ""
		voice.output(string.format("%s自动行走启动，目标 %d %d。%s。", prefix, tx, ty, policy_announce()))
	end

	local function status()
		local x, y = read_pos()
		if x == nil or y == nil then
			voice.output("当前位置读取失败。")
			return
		end
		local phase_word = "未运行"
		if state.phase == PHASE_WALKING then
			phase_word = "进行中"
		elseif state.phase == PHASE_PAUSED then
			phase_word = "已暂停"
		end
		local left = 0
		if state.steps then
			left = math.max(0, #state.steps - state.step_index + 1)
		end
		voice.output(
			string.format(
				"自动行走%s。当前位置 %d %d。目标 %s。剩余步数 %d。重规划 %d 次。",
				phase_word,
				x,
				y,
				(state.target_x and (state.target_x .. " " .. state.target_y) or "未设置"),
				left,
				state.replans
			)
		)
	end

	local function tick_walking(keys)
		if key_pressed_now(keys, "escape") then
			stop("stopped by ESC", "检测到 ESC，自动行走停止。")
			return
		end
		if key_pressed_now(keys, "up")
			or key_pressed_now(keys, "down")
			or key_pressed_now(keys, "left")
			or key_pressed_now(keys, "right") then
			stop("manual direction takeover", "检测到手动方向键输入，自动行走已停止。")
			return
		end

		local block = scene_block_reason()
		if block and cfg.pause_on_scene then
			enter_pause(block)
			return
		end

		local x, y = read_pos()
		if x == nil or y == nil then
			stop("coordinate read failed", "坐标读取失败，自动行走停止。")
			return
		end
		local moved = not (state.last_x == x and state.last_y == y)

		if not cfg.allow_map_change then
			local map_id = read_map_id()
			if state.start_map and map_id and map_id ~= state.start_map then
				stop("map changed", "地图已切换，自动行走停止。")
				return
			end
		end

		if x == state.target_x and y == state.target_y then
			stop("target reached", "已到达目标地点。")
			return
		end

		if not state.steps or state.step_index > #state.steps then
			local ok, perr = start_or_replan(x, y)
			if not ok then
				stop("replan failed: " .. tostring(perr), "无法继续规划路径，自动行走停止。")
				return
			end
		end

		local step = state.steps[state.step_index]
		if not step then
			stop("missing step", "路径执行异常，自动行走停止。")
			return
		end

		if x == step.x and y == step.y then
			state.step_index = state.step_index + 1
			state.expect_x = nil
			state.expect_y = nil
			state.stuck_frames = 0
			state.last_x, state.last_y = x, y
			clear_joypad()
			return
		end

		if moved and state.expect_x and state.expect_y and (x ~= state.expect_x or y ~= state.expect_y) then
			if state.replans >= cfg.max_replans then
				stop("replan limit exceeded", "重规划次数超限，自动行走停止。")
				return
			end
			state.replans = state.replans + 1
			state.strategy = (state.strategy == "x_first") and "y_first" or "x_first"
			local ok, perr = start_or_replan(x, y)
			if not ok then
				stop("off-path replan failed: " .. tostring(perr), "路径偏离且重规划失败，自动行走停止。")
				return
			end
			voice.output(string.format("路径偏离，重规划第 %d 次。", state.replans))
			state.stuck_frames = 0
			return
		end

		press_direction(step.key)
		state.expect_x = step.x
		state.expect_y = step.y

		if state.last_x == x and state.last_y == y then
			state.stuck_frames = state.stuck_frames + 1
		else
			state.stuck_frames = 0
		end
		state.last_x, state.last_y = x, y

		if state.stuck_frames >= cfg.stuck_threshold then
			if state.replans >= cfg.max_replans then
				stop("replan limit exceeded", "重规划次数超限，自动行走停止。")
				return
			end
			state.replans = state.replans + 1
			state.stuck_frames = 0
			state.strategy = (state.strategy == "x_first") and "y_first" or "x_first"
			local ok, perr = start_or_replan(x, y)
			if not ok then
				stop("stuck replan failed: " .. tostring(perr), "检测到卡住且无法重规划，自动行走停止。")
				return
			end
			voice.output(string.format("检测到卡住，重规划第 %d 次。", state.replans))
		end
	end

	function M.tick()
		local keys = normalize_keys(input.get and input.get() or {})

		if is_hotkey_edge(keys, cfg.start_key) then
			if cfg.battle_start_combo and keys.shift == true then
				pending_npc_policy = "allow_battle"
			else
				pending_npc_policy = "avoid"
			end
			if state.phase ~= PHASE_IDLE then
				stop("cancelled by user", "自动行走已取消。")
			else
				start()
			end
		end
		if is_hotkey_edge(keys, cfg.status_key) then
			status()
		end

		if state.phase == PHASE_IDLE then
			return
		end

		if state.phase == PHASE_PAUSED then
			clear_joypad()
			local block = scene_block_reason()
			if block then
				if state.pause_reason ~= block then
					state.pause_announced = false
					enter_pause(block)
				end
				return
			end
			try_resume()
			return
		end

		if state.phase == PHASE_WALKING then
			tick_walking(keys)
		end
	end

	function M.describe_hotkeys()
		return string.format(
			"自动行走：%s 绕行 NPC 启动或取消，Shift+%s 允许经过 NPC，%s 播报状态，ESC 或方向键停止。",
			cfg.start_key,
			cfg.start_key,
			cfg.status_key
		)
	end

	function M.start_with_policy(npc_policy)
		start_with_policy(npc_policy)
	end

	function M.get_phase()
		return state.phase
	end

	--- Set walk target from map list selection (Shift+K). Does not start walking.
	function M.set_target(x, y, label)
		if type(x) ~= "number" or type(y) ~= "number" then
			voice.output("无法设定目标：坐标无效。")
			return false
		end
		x, y = math.floor(x), math.floor(y)
		persist_target(x, y)
		local msg = string.format("已设自动行走目标 %d %d。", x, y)
		if type(label) == "string" and label ~= "" then
			msg = msg .. " " .. label
		end
		voice.output(msg)
		console.writeline("[native:auto-walk] target set: " .. x .. "," .. y)
		return true
	end

	function M.get_target_coords()
		return get_target()
	end

	--- Plan grid steps without starting walk (for upstream P / pathfind voice).
	function M.plan_route(start_x, start_y, dest_x, dest_y)
		if type(start_x) ~= "number" or type(start_y) ~= "number" then
			return nil, "invalid start"
		end
		if type(dest_x) ~= "number" or type(dest_y) ~= "number" then
			return nil, "invalid dest"
		end
		local tx, ty = state.target_x, state.target_y
		state.target_x = math.floor(dest_x)
		state.target_y = math.floor(dest_y)
		local policy = cfg.npc_policy
		if state.phase ~= PHASE_IDLE and state.npc_policy then
			policy = state.npc_policy
		end
		local steps, err = plan_steps(math.floor(start_x), math.floor(start_y), state.target_x, state.target_y, policy)
		state.target_x, state.target_y = tx, ty
		return steps, err
	end

	return M
end
