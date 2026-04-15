# BizHawk development entry (self-contained)

This repository is **standalone**: the same Lua game tree that VBA-rr loads lives here under [`pokemon-access/`](pokemon-access/) (vendored copy). Sync or replace that folder when you pull updates from the main **pokemon-access** project.

## What to open in EmuHawk

**Lua script file:** [`pokemon.lua`](pokemon.lua) in the repo root (`pokemon-access-bizhawk/pokemon.lua` when checked out inside a monorepo).

**Important:** use **File → Open Script** and pick this `pokemon.lua` on disk. If you paste the script into the console, Lua reports source `[string "main"]` (no path), so the launcher falls back to probing from EmuHawk’s **current directory** (usually `…\BizHawk-2.11-win-x64\`). It then looks for `..\pokemon-access-bizhawk\`. If your layout differs, set before running:

`POKEMON_ACCESS_BIZHAWK_ROOT = [[D:\path\to\pokemon-access-bizhawk]]` (with or without trailing `\`).

That launcher:

1. Registers **`package.preload`** for `tolk`, `win-controls`, `crc32`, and `encoding`, each `loadfile`’d from [`stubs/`](stubs/) next to this script (EmuHawk’s **cwd is not** the script folder, so relying on `package.path` alone can still load upstream FFI files — preload fixes that). Hooks **`package.loadlib`** for `audio.dll` / `luaopen_audio` (no native DLL).
2. Runs [`compat_bizhawk.lua`](compat_bizhawk.lua) (VBA-style `memory.getregister`, `memory.registerexec`, etc.).
3. Replaces global **`bit`** with a small Lua 5.4 implementation so EmuHawk’s built-in `bit.*` wrappers do not **spam deprecation lines** every frame.
4. `dofile`s [`pokemon-access/pokemon.lua`](pokemon-access/pokemon.lua) from **this** repo (not a sibling folder).

Portable Lua 5.4 fixes (for example `require "a-star"`) live in the vendored `pokemon-access/` tree.

## Layout

| Path | Role |
|------|------|
| `pokemon.lua` | EmuHawk entry |
| `compat_bizhawk.lua` | Host-specific shims |
| `stubs/*.lua` | Pure-Lua `tolk`, `win-controls`, `crc32`, `encoding`; no FFI |
| `stubs/tolk.lua` (Windows) | **Default:** if `POKEMON_ACCESS_TTS_URL` is set (global or env), each line is POSTed as `payload=<urlencoded>` to that URL via **`start /B` + `%SystemRoot%\System32\curl.exe`** (non-blocking). Run a small local HTTP TTS service that accepts that form (same field name as BizHawk `comm.httpPost`). Optional: `POKEMON_ACCESS_TTS_USE_COMM = true` tries `comm.httpPost` first (blocking; EmuHawk needs `--url-post` / `--url-get`). **Legacy:** `POKEMON_ACCESS_SPEECH_POWERSHELL = true` restores PowerShell + System.Speech. `POKEMON_ACCESS_SPEECH = false` disables all voice backends (console only). `POKEMON_ACCESS_SPEECH_DEBUG = true` logs spawn lines. |
| `pokemon-access/` | Vendored game logic, messages, sounds (same layout as VBA-rr upstream) |
| `docs/` | Notes: [bizhawk-vba-api-map.md](docs/bizhawk-vba-api-map.md), [paths.md](docs/paths.md) |

## Offline TTS (Piper)

1. Download **Piper** for Windows from [rhasspy/piper releases](https://github.com/rhasspy/piper/releases) and unpack `piper.exe` plus its DLLs.
2. Download a **voice** (`.onnx` + `.onnx.json` in the same folder), e.g. from [rhasspy/piper-voices](https://huggingface.co/rhasspy/piper-voices) (look under `zh/zh_CN` for Chinese).
3. Start the helper (stdlib Python only):

   `python scripts\piper_tts_server.py --piper D:\path\piper.exe --model D:\path\zh_CN-huayan-medium.onnx --host 127.0.0.1 --port 8787`

   Or set env: `PIPER_EXE`, `PIPER_MODEL`, optional `PIPER_TTS_HOST` / `PIPER_TTS_PORT`.

4. In Lua (before the game script consumes `tolk`), set:

   `POKEMON_ACCESS_TTS_URL = "http://127.0.0.1:8787/speak"`

`GET /health` returns plain text `piper-tts ok` for a quick check. Speech requests are serialized with a lock so overlapping lines do not fight over the speaker.

## Backlog / follow-ups

### 自动行走（Auto-walk）

Current **P** pathfind only **speaks** step instructions (`speak_path` → `tolk.output`); it does **not** drive the player. VBA upstream also has **no `joypad`** usage.

**Future idea:** optional BizHawk-only mode that executes a computed path by injecting input (e.g. **`joypad.set`** per frame / burst + `emu.frameadvance()`), with guards for menus, battles, text boxes, and user interrupt. Implement outside or beside `speak_path`, gated by a flag (e.g. `POKEMON_ACCESS_AUTO_WALK` or a dedicated hotkey), so default behaviour stays “audio only” for accessibility parity with VBA.
