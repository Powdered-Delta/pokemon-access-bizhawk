# ROM profile TOML schema (v1)

Profiles describe **which data pack to load** and **optional RAM overrides** for a specific ROM hash.

## File location

```text
<profiles_root>/gen3/<game>/<kind>/<sha1>.toml
```

| Field | Meaning |
|-------|---------|
| `profiles_root` | `POKEMON_ACCESS_ROM_PROFILES_PATH` or `profiles/` in bundle |
| `gen` | e.g. `gen3` |
| `game` | e.g. `emerald`, `firered` |
| `kind` | `original` (retail / pret-aligned) or `modded` (hack / expansion-based) |
| `sha1` | `gameinfo.getromhash()` lowercase, no spaces |

Lookup order: `modded/<sha1>.toml` → `original/<sha1>.toml` → `original/default.toml`.

## `[meta]`

| Key | Type | Required | Description |
|-----|------|----------|-------------|
| `schema_version` | int | yes | Currently `1` |
| `platform` | string | yes | `gba` or `gb` |
| `game` | string | yes | Data pack folder name under `game/` |
| `language` | string | yes | Language subfolder (`en`, `es`, …) |
| `kind` | string | yes | `original` or `modded` |
| `title` | string | no | Human label for logs / TTS |

## `[data]`

| Key | Type | Required | Description |
|-----|------|----------|-------------|
| `root` | string | yes | Data pack root **relative to bundle root** (usually `data`) |
| `game` | string | no | Overrides `meta.game` for loader |
| `lang` | string | no | Overrides `meta.language` |

The loader runs [`rom_pack_loader.lua`](../src/rom_pack_loader.lua) on `bundle/<root>/` with the same file order as legacy pokemon-access.

## `[load]`

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `required_files` | array of string | `["chars.lua","memory.lua"]` | GBA; GB adds `fonts.lua` |
| `expansion_files` | array of string | `[]` | Names under `game/expansion/<game>/` |

## `[ram]`

Optional flat keys matching globals in `memory.lua` (e.g. `RAM_SAVEBLOCK1_POINTER = 0x3005d8c`).

Values: decimal or `0x` hex integers. Applied **after** Lua tables load; use for hack ROM offset drift.

Do not duplicate large tables (`maps.lua`, `WATER_TILES`) here — keep those in Lua beside the profile or in `data/`.

## `[movement]`

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `require_badges` | bool | `true` | Native `movement_rules` HM gating |

## Optional profile directory

```text
gen3/emerald/original/<sha1>/
  chars.lua
  memory.lua
  maps.lua
  sprites.lua
```

Future: loader may prefer `profile_dir/<sha1>/` over `data/game/...` when present. **v1** still uses `data/` paths from `[data]`; sidecar Lua is for packaging only.

## Example

See [`profiles/gen3/emerald/original/default.toml`](../profiles/gen3/emerald/original/default.toml).

## External repo

Publish profiles in a separate git repository; set `POKEMON_ACCESS_ROM_PROFILES_PATH` to its clone path. License recommendation: MIT or CC0.
