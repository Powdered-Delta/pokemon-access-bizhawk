-- Inject globals expected by data/game/common/rse.lua (and similar) when running without
-- upstream data/pokemon.lua + data/gba.lua. Called from profile_loader after rom_pack_loader.

return function(env)
	if type(env) ~= "table" then
		return
	end

	env.names = env.names or {}
	if type(env.maps) ~= "table" then
		env.maps = {}
	end

	local CHAR_NAME_END = 0xFF

	if type(env.translate) ~= "function" then
		function env.translate(char)
			if type(env.chars) == "table" and env.chars[char] then
				return env.chars[char]
			end
			return " "
		end
	end

	if type(env.get_custom_name) ~= "function" then
		function env.get_custom_name(name_offset)
			local name = ""
			local i = 0
			local char = memory.readbyte(name_offset + i)
			while char ~= CHAR_NAME_END do
				name = name .. env.translate(char)
				i = i + 1
				char = memory.readbyte(name_offset + i)
			end
			return name
		end
	end

	-- GBA window / UI helpers (full impl in upstream gba.lua; stubs for native hotkeys path).
	if type(env.check_window_present) ~= "function" then
		function env.check_window_present()
			return false
		end
	end
	if type(env.window_is_empty) ~= "function" then
		function env.window_is_empty()
			return true
		end
	end
	if type(env.get_window) ~= "function" then
		function env.get_window()
			return { lines = {}, tile_lines = {} }
		end
	end
	if type(env.get_screen_starting_position) ~= "function" then
		function env.get_screen_starting_position()
			return 0, 0
		end
	end
	if type(env.get_window_screen) ~= "function" then
		function env.get_window_screen()
			return { lines = {}, tile_lines = {} }
		end
	end
	if type(env.read_window) ~= "function" then
		function env.read_window()
		end
	end
	if type(env.get_window_tilelines) ~= "function" then
		function env.get_window_tilelines()
			return {}
		end
	end
	if type(env.get_window_text) ~= "function" then
		function env.get_window_text()
			return {}
		end
	end
	if type(env.get_window_pixel_address) ~= "function" then
		function env.get_window_pixel_address()
			return 0
		end
	end
	if type(env.get_map_blocks) ~= "function" then
		function env.get_map_blocks()
			return {}
		end
	end

	if env.fake_textbox == nil then
		env.fake_textbox = nil
	end

	-- Harden format_names (calls get_custom_name; used by get_map_name on M).
	if type(env.format_names) == "function" then
		local upstream_format = env.format_names
		function env.format_names(name)
			if type(name) ~= "string" then
				return tostring(name or "")
			end
			if name:match("%[player]") then
				local player = "Player"
				if type(env.get_custom_name) == "function" and type(env.RAM_SAVEBLOCK2_POINTER) == "number" then
					local sb2 = memory.readdword(env.RAM_SAVEBLOCK2_POINTER)
					if sb2 and sb2 ~= 0 then
						local ok, custom = pcall(env.get_custom_name, sb2 + (env.RAM_PLAYER_NAME or 0))
						if ok and type(custom) == "string" and custom ~= "" then
							player = custom
						end
					end
				end
				name = string.gsub(name, "%[player]", player)
			end
			if name:match("%[pyramid_floor]") then
				local floor = "?"
				if type(env.RAM_SAVEBLOCK2_POINTER) == "number" then
					local sb2 = memory.readdword(env.RAM_SAVEBLOCK2_POINTER)
					if sb2 and sb2 ~= 0 and type(env.RAM_FRONTIER_CHALLENGE_NUM) == "number" then
						floor = tostring(memory.readword(sb2 + env.RAM_FRONTIER_CHALLENGE_NUM) + 1)
					end
				end
				name = string.gsub(name, "%[pyramid_floor]", floor)
			end
			return name
		end
	end

	-- Safe handle_fake_textbox for can_auto_walk.
	if type(env.handle_fake_textbox) == "function" then
		local upstream_fake = env.handle_fake_textbox
		function env.handle_fake_textbox()
			local ok, err = pcall(upstream_fake)
			if not ok then
				env.fake_textbox = nil
				if console and console.writeline then
					console.writeline("[rom_env_bootstrap] handle_fake_textbox: " .. tostring(err))
				end
			end
		end
	end

	return env
end
