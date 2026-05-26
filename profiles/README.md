# ROM profiles (TOML)

Per-ROM configuration: metadata, data pack paths, optional `RAM_*` overrides for hacks.

## Layout

```text
profiles/
  gen3/emerald/original/<rom_sha1>.toml
  gen3/emerald/original/<rom_sha1>/     # optional: maps.lua, chars.lua, …
  gen3/emerald/modded/<rom_sha1>.toml
  gen3/emerald/original/default.toml      # fallback when SHA1 file missing
```

`rom_sha1` is lowercase hex from BizHawk `gameinfo.getromhash()` (40 chars).

## External repository

Point the engine at another tree:

`POKEMON_ACCESS_ROM_PROFILES_PATH = [[C:\path\to\pokemon-access-profiles]]`

Same directory layout as above.

## Schema

See [docs/rom-profiles-schema.md](../docs/rom-profiles-schema.md).

## Tools

```text
python tools\profile_validate.py --profile profiles\gen3\emerald\original\default.toml
python tools\profile_init.py --gen gen3 --game emerald --kind modded --sha1 abc123...
```
