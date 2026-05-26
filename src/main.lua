-- BizHawk native engine entry (loaded only from pokemon.lua).
-- Architecture aligned with PokemonEmeraldAccess: ROM/logic in Lua, speech via comm.socketServerSendBytes
-- to an external process (see their .bat + sound controller), not Tolk / not HTTP stub.
--
-- Prerequisites (launcher already set these):
--   POKEMON_ACCESS_BUNDLE_ROOT, POKEMON_ACCESS_DATA_ROOT
-- Recommended: launch EmuHawk with e.g. --socket_ip=127.0.0.1 --socket_port=12345 and run a compatible receiver.

local sep = package.config:sub(1, 1)
local bundle = rawget(_G, "POKEMON_ACCESS_BUNDLE_ROOT")
local data_root = rawget(_G, "POKEMON_ACCESS_DATA_ROOT")
assert(type(bundle) == "string" and bundle ~= "", "POKEMON_ACCESS_BUNDLE_ROOT missing")
assert(type(data_root) == "string" and data_root ~= "", "POKEMON_ACCESS_DATA_ROOT missing")

local socket_voice = assert(loadfile(bundle .. "src" .. sep .. "socket_voice.lua"))()
local profile_loader = assert(loadfile(bundle .. "src" .. sep .. "profile_loader.lua"))()
local movement_rules_factory = assert(loadfile(bundle .. "src" .. sep .. "movement_rules.lua"))()
local auto_walk_factory = assert(loadfile(bundle .. "src" .. sep .. "auto_walk.lua"))()
local emerald_field_factory = assert(loadfile(bundle .. "src" .. sep .. "emerald_field.lua"))()
local map_navigation_factory = assert(loadfile(bundle .. "src" .. sep .. "map_navigation.lua"))()
local path_grid_factory = assert(loadfile(bundle .. "src" .. sep .. "path_grid.lua"))()
local pathfind_voice_factory = assert(loadfile(bundle .. "src" .. sep .. "pathfind_voice.lua"))()
local hotkeys_factory = assert(loadfile(bundle .. "src" .. sep .. "hotkeys.lua"))()
local input_keys = assert(loadfile(bundle .. "src" .. sep .. "input_keys.lua"))()

local opts = rawget(_G, "POKEMON_ACCESS_NATIVE_OPTS")
if type(opts) ~= "table" then
	opts = {
		game = "emerald",
		data = "en",
		required_files = { "chars.lua", "memory.lua" },
		expansion_files = nil,
		autowalk = {
			target = nil, -- {x=.., y=..}
			capabilities = {
				surf = false,
				dive = false,
				waterfall = false,
				whirlpool = false,
				cut = false,
			},
			start_key = "G",
			status_key = "O",
			stuck_threshold = 20,
			max_replans = 4,
			allow_map_change = false,
			pause_on_scene = true,
			resume_after_scene = true,
			npc_policy = "avoid",
		},
	}
end

local ok, env, profile, err = profile_loader.load(opts, data_root)
if not ok then
	error("[native] profile load failed: " .. tostring(err))
end

local sha1 = profile.sha1 or profile_loader.get_rom_sha1() or "unknown"
socket_voice.output(
	"Pokemon Access BizHawk：已加载 profile "
		.. tostring(profile.game)
		.. "/"
		.. tostring(profile.lang)
		.. "（"
		.. tostring(profile.title or profile.profile_kind or "profile")
		.. "，SHA1 "
		.. tostring(sha1):sub(1, 8)
		.. "…）"
)
if env.RAM_PLAYER_X ~= nil then
	socket_voice.output("示例常量 RAM_PLAYER_X = " .. tostring(env.RAM_PLAYER_X))
end
if not socket_voice.connected() then
	socket_voice.output(
		"提示：未连接 socket 服务端。请用 --socket_ip 与 --socket_port 启动 EmuHawk，并运行与 PokemonEmeraldAccess 兼容的接收端（仅控制台仍会显示全文）。"
	)
end

local movement_rules = movement_rules_factory({
	env = env,
	opts = opts.movement or opts.autowalk or {},
})
local field = emerald_field_factory({
	env = env,
	message = rawget(_G, "message"),
})
local map_nav = map_navigation_factory({
	voice = socket_voice,
	field = field,
	message = rawget(_G, "message"),
})
local path_grid = path_grid_factory({
	env = env,
	field = field,
	movement = movement_rules,
})
local auto_walk = auto_walk_factory({
	voice = socket_voice,
	env = env,
	movement = movement_rules,
	map_nav = map_nav,
	path_grid = path_grid,
	opts = opts.autowalk or {},
})
local pathfind = pathfind_voice_factory({
	voice = socket_voice,
	field = field,
	map_nav = map_nav,
	message = rawget(_G, "message"),
	plan_steps = function(px, py, dx, dy)
		return auto_walk.plan_route(px, py, dx, dy)
	end,
})
local hotkeys = hotkeys_factory({
	voice = socket_voice,
	input_keys = input_keys,
	map_nav = map_nav,
	pathfind = pathfind,
	auto_walk = auto_walk,
})
socket_voice.output(hotkeys.describe())
socket_voice.output(movement_rules.describe())

if rawget(_G, "POKEMON_ACCESS_TEST_LOAD") then
	socket_voice.output("[test_load] PASS profile + auto_walk module loaded")
	return
end

while true do
	hotkeys.tick()
	auto_walk.tick()
	emu.frameadvance()
end
