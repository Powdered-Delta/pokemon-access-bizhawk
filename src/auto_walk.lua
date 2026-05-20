-- Native auto-walk controller (M3).
-- Provides one-key start/stop, map-grid planning (BFS), stuck detection and replanning.

return function(deps)
	local voice = assert(deps.voice, "auto_walk: deps.voice missing")
	local env = assert(deps.env, "auto_walk: deps.env missing")
	local movement = assert(deps.movement, "auto_walk: deps.movement missing")
	local opts = deps.opts or {}

	local M = {}
	local state = {
		active = false,
		target_x = nil,
		target_y = nil,
		strategy = "x_first", -- affects neighbor expansion priority
		stuck_frames = 0,
		replans = 0,
		last_x = nil,
		last_y = nil,
		start_map = nil,
		steps = nil,
		step_index = 1,
		expect_x = nil,
		expect_y = nil,
	}
	local last_hotkeys = {}
	local joypad_mode = nil

	local cfg = {
		start_key = tostring(opts.start_key or "P"),
		status_key = tostring(opts.status_key or "O"),
		stuck_threshold = tonumber(opts.stuck_threshold) or 20,
		max_replans = tonumber(opts.max_replans) or 4,
		allow_map_change = opts.allow_map_change == true,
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
			pref_h = DIRS[4] -- Right
		else
			pref_h = DIRS[3] -- Left
		end
		if dy >= 0 then
			pref_v = DIRS[2] -- Down
		else
			pref_v = DIRS[1] -- Up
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

	local function plan_steps(start_x, start_y, dest_x, dest_y)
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
						if not movement.is_transition_blocked(current_block, next_block) then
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

	local function start_or_replan(from_x, from_y)
		local steps, err = plan_steps(from_x, from_y, state.target_x, state.target_y)
		if not steps or #steps == 0 then
			return false, err or "no path"
		end
		state.steps = steps
		state.step_index = 1
		state.expect_x = nil
		state.expect_y = nil
		return true
	end

	local function stop(reason, spoken)
		state.active = false
		state.stuck_frames = 0
		state.replans = 0
		state.last_x = nil
		state.last_y = nil
		state.start_map = nil
		state.steps = nil
		state.step_index = 1
		state.expect_x = nil
		state.expect_y = nil
		joypad_set_raw({})
		if reason then
			console.writeline("[native:auto-walk] " .. reason)
		end
		if spoken then
			voice.output(spoken)
		end
	end

	local function start()
		local tx, ty = get_target()
		if tx == nil or ty == nil then
			voice.output(
				"未配置自动行走目标，请设置 POKEMON_ACCESS_NATIVE_OPTS.autowalk.target 或 POKEMON_ACCESS_AUTO_WALK_TARGET=x,y。"
			)
			return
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
		state.target_x = tx
		state.target_y = ty
		state.active = true
		state.strategy = "x_first"
		state.stuck_frames = 0
		state.replans = 0
		state.last_x = x
		state.last_y = y
		state.start_map = read_map_id()

		local ok, perr = start_or_replan(x, y)
		if not ok then
			stop("initial plan failed: " .. tostring(perr), "无法规划到目标的路径。")
			return
		end
		voice.output(string.format("自动行走启动，目标坐标 %d %d。", tx, ty))
	end

	local function status()
		local x, y = read_pos()
		if x == nil or y == nil then
			voice.output("当前位置读取失败。")
			return
		end
		local state_word = state.active and "进行中" or "未运行"
		local left = 0
		if state.steps then
			left = math.max(0, #state.steps - state.step_index + 1)
		end
		voice.output(
			string.format(
				"自动行走%s。当前位置 %d %d。目标 %s。剩余步数 %d。",
				state_word,
				x,
				y,
				(state.target_x and (state.target_x .. " " .. state.target_y) or "未设置"),
				left
			)
		)
	end

	function M.tick()
		local keys = normalize_keys(input.get and input.get() or {})

		if is_hotkey_edge(keys, cfg.start_key) then
			if state.active then
				stop("cancelled by user", "自动行走已取消。")
			else
				start()
			end
		end
		if is_hotkey_edge(keys, cfg.status_key) then
			status()
		end

		if not state.active then
			return
		end
		if in_battle() then
			stop("in battle", "进入战斗，自动行走已暂停。")
			return
		end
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
			return
		end

		if moved and state.expect_x and state.expect_y and (x ~= state.expect_x or y ~= state.expect_y) then
			state.replans = state.replans + 1
			state.strategy = (state.strategy == "x_first") and "y_first" or "x_first"
			local ok, perr = start_or_replan(x, y)
			if not ok then
				stop("off-path replan failed: " .. tostring(perr), "路径偏离且重规划失败，自动行走停止。")
				return
			end
			if state.replans > cfg.max_replans then
				stop("replan limit exceeded", "重规划次数超限，自动行走停止。")
				return
			end
			voice.output(string.format("路径偏离，重规划第 %d 次。", state.replans))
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
			state.replans = state.replans + 1
			state.stuck_frames = 0
			state.strategy = (state.strategy == "x_first") and "y_first" or "x_first"
			local ok, perr = start_or_replan(x, y)
			if not ok then
				stop("stuck replan failed: " .. tostring(perr), "检测到卡住且无法重规划，自动行走停止。")
				return
			end
			voice.output(string.format("检测到卡住，重规划第 %d 次。", state.replans))
			if state.replans > cfg.max_replans then
				stop("replan limit exceeded", "重规划次数超限，自动行走停止。")
			end
		end
	end

	function M.describe_hotkeys()
		return string.format(
			"自动行走热键：%s 启动或取消，%s 播报状态，ESC 强制停止（网格规划模式）。",
			cfg.start_key,
			cfg.status_key
		)
	end

	return M
end
