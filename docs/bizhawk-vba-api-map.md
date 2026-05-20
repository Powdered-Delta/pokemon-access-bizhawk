# VBA-rr Lua → BizHawk Lua mapping (Pokémon Access port)

Sources: calls under the data pack (default [`data/`](../data); override with `POKEMON_ACCESS_DATA_PATH`). BizHawk Lua / C# implementation lives in upstream [TASEmulators/BizHawk](https://github.com/TASEmulators/BizHawk) (for example `src/BizHawk.Client.Common/lua`, `Api/Classes/MemoryApi.cs`, and mGBA under `BizHawk.Emulation.Cores`).

In EmuHawk, open **[`pokemon.lua`](../pokemon.lua)** from this repo root (not a bare `data/pokemon.lua` without the launcher). That entry runs [`compat_bizhawk.lua`](../compat_bizhawk.lua), then selects engine by `POKEMON_ACCESS_ENGINE` (**default `native`** → `src/main.lua`; explicit `legacy` → [`data/pokemon.lua`](../data/pokemon.lua), optionally from `POKEMON_ACCESS_DATA_PATH`). Shims apply when BizHawk-style APIs exist and `memory.getregister` is missing (VBA-rr exposes registers on `memory`; BizHawk uses `emu`).

## Memory reads / writes

| VBA-rr / script usage | BizHawk | Notes |
|----------------------|---------|--------|
| `memory.readbyte(addr)` | `memory.readbyte(addr)` or `memory.read_u8(addr)` | BizHawk [`MemoryApi.cs`](https://github.com/TASEmulators/BizHawk/blob/master/src/BizHawk.Client.Common/Api/Classes/MemoryApi.cs) defaults the Lua `memory` domain to **System Bus** when the core exposes one (including mGBA), so flat addresses like `0x02000000` / `0x08000000` match VBA-style use. `compat_bizhawk.lua` calls `memory.usememorydomain("System Bus")` once on load. |
| `memory.readword(addr)` | `memory.read_u16_le(addr)` | Little-endian unsigned 16-bit. |
| `memory.readword` signed expectations | Prefer `memory.read_s16_le(addr)` if a game script relies on sign | Pokémon Access GBA paths mostly use unsigned `readword`. |
| `memory.readdword(addr)` | `memory.read_u32_le(addr)` | |
| `memory.readdwordsigned(addr)` | `memory.read_s32_le(addr)` | Used in [`gba.lua`](../data/gba.lua) for map connection offsets. |
| `memory.readbytesigned(addr)` | `memory.read_s8(addr)` | Used in [`game/common/rse.lua`](../data/game/common/rse.lua). |
| `memory.readbyteunsigned(addr)` | `memory.read_u8(addr)` | GB / common scripts. |
| `memory.readbyterange(addr, len)` | `memory.read_bytes_as_array(addr, len)` when available | VBA supplies **1-based** tables; BizHawk `read_bytes_as_array` is **1-based**. Deprecated `readbyterange` returns **0-based**; compat normalizes. |
| `memory.gbromreadbyte(addr)` | `memory.readbyte(addr, "ROM")` | GBHawk exposes domain `"ROM"` ([`GBHawk.IMemoryDomains.cs`](https://github.com/TASEmulators/BizHawk/blob/master/src/BizHawk.Emulation.Cores/Consoles/Nintendo/GBHawk/GBHawk.IMemoryDomains.cs)). |

## CPU registers (GBA)

| VBA-rr | BizHawk | Notes |
|--------|---------|--------|
| `memory.getregister("r0")` … `"r15"` | `emu.getregister("R0")` … `"R15"` | mGBA exposes `R0`–`R15`, `CPSR`, `SPSR`. Setters use case-insensitive names; compat uppercases `rNN` → `RNN`. |
| Dynamic `memory.getregister("r" .. n)` | Same after normalization | |

**GB / GBColor:** scripts in this repo do not call `getregister` on GB; Z80 register naming for Gambatte / GBHawk is **not** covered by `compat_bizhawk.lua` yet (add when hooking GB on BizHawk).

## Execution hooks

| VBA-rr | BizHawk | Notes |
|--------|---------|--------|
| `memory.registerexec(addr, func)` | `event.on_bus_exec(function(a,v,f) func() end, addr, name, "System Bus")` | Returns a GUID string; compat stores it per `addr` for unregister. |
| `memory.registerexec(addr, nil)` | `event.unregisterbyid(guid)` | Pokémon Access clears hooks by address in [`pokemon.lua`](../data/pokemon.lua) (`init_script`). |
| `memory.registerwrite(addr, func)` | `event.on_bus_write(function(a,v,f) func() end, addr, name, "System Bus")` | Only used for DMA in [`gba.lua`](../data/gba.lua) (`0x40000DC`). |

mGBA exposes memory callback scope **`"System Bus"`** only ([`MGBAMemoryCallbackSystem.cs`](https://github.com/TASEmulators/BizHawk/blob/master/src/BizHawk.Emulation.Cores/Consoles/Nintendo/GBA/MGBAMemoryCallbackSystem.cs)).

**Risk:** if a core does not implement execute/write callbacks, BizHawk returns an empty GUID and logs; GBA graphics tracing will not run.

## Emulator / input

| VBA-rr | BizHawk | Notes |
|--------|---------|--------|
| `emu.frameadvance()` | `emu.frameadvance()` | Same name. |
| `emu.platform()` → `0` GBA, `1` GB | `emu.getsystemid()` → `"GBA"`, `"GB"`, `"GBC"` | compat defines `emu.platform()` with this mapping for [`get_device()`](../data/pokemon.lua). |
| `input.read()` → table of keys / booleans | `input.get()` | Key **names and modifiers** differ between hosts; [`handle_user_actions()`](../data/pokemon.lua) expects entries like `"shift"`. compat forwards `get()` and nils `xmouse` / `ymouse`; **full keyboard parity is follow-up work** (map BizHawk names to VBA names or change `commands` keys). |

## FFI / native DLLs (BizHawk)

EmuHawk’s Lua is **not** LuaJIT: **`require("ffi")` will never work** by adding a DLL into the folder.

For BizHawk, [`pokemon.lua`](../pokemon.lua) registers **`package.preload["tolk"]`** to return a small table whose **`output` / `silence`** come from [`src/socket_voice.lua`](../src/socket_voice.lua) (**`comm.socketServerSendBytes`**, EmeraldAccess-style; no Tolk DLL). It registers **`win-controls`**, **`crc32`**, and **`encoding`** from **pure Lua** files in [`stubs/`](../stubs/) via `loadfile` next to the entry script (so EmuHawk’s cwd does not matter). The same launcher hooks **`package.loadlib`** for `audio.dll` / `luaopen_audio` so `audio.dll` is not required.

Screen reader, native dialogs, and WAV playback from `audio.dll` are degraded or no-ops until an **External Tool** (or similar) reimplements them.

VBA-rr originals (unchanged upstream):

- [`tolk.lua`](../data/tolk.lua) (Tolk + FFI)
- [`win-controls.lua`](../data/win-controls.lua)
- [`crc32.lua`](../data/crc32.lua) (DLL + FFI)
- [`encoding.lua`](../data/encoding.lua) (kernel32 string APIs)

## Large ROM reads

[`gba.lua`](../data/gba.lua) uses `memory.readbyterange(0x8000000, 0x2000000)` for checksum-style ROM reads. BizHawk may be slower or domain-specific; validate on mGBA + **System Bus** / **ROM** domain and adjust if needed.
