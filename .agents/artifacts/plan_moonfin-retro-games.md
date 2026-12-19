# Architectural Plan: Moonfin Retro Game Emulation (`feature/moonfin-retro-games`)

## Overview

Enable retro console emulation inside Jellyfin using the installed `Moonbase 3.1.0.0` plugin (`8c5d0e91-4f2a-4b6d-9e3f-1a7c8d9e0f2b`) for Moonfin Web and native clients, starting with Super Nintendo (`SNES`) and self-hosted offline EmulatorJS `v4.2.3` cores.

## Container and Network Posture

- **Service**: Uses the existing `jellyfin` container defined in `media/compose.yml` on the `homelab` Docker bridge (`jellyfin:8096`).
- **Reverse Proxy**: Uses the existing Caddy virtual hosts (`jellyfin.kamaka.tech`, `media.kamaka.tech`, `jellyfin.kamakakai.com`, `media.kamakakai.com`).
- **Changes Required**: Zero Compose modifications, zero new containers, zero new host ports, and zero Caddyfile modifications. The plugin routes (`/Moonfin/Web/`, `/Moonfin/Games/*`, `/Moonfin/Games/Saves/*`, and `/Moonfin/EmulatorJS/*`) already pass `cloudflare_tls` and `jellyfin_hardening`.

## Storage and Backup Contract

- **Bulk ROM Storage**: `${MEDIA_DIR}/games/<SYSTEM>` (`/volume1/media/games/SNES`), exposed read-only to `jellyfin` through the existing `${MEDIA_DIR}:/data/media:ro` mount.
- **Test ROM**: Stage an MIT-licensed SNES homebrew ROM (`Gothicvania (Homebrew).sfc` from `donth77/snes-homebrew` `v1.0.0`) under `/volume1/media/games/SNES/` to verify indexing and playback.
- **Application State**: Self-hosted EmulatorJS cores (`emulatorjs/data/`), cached libretro `.rdb` and LaunchBox metadata, artwork thumbnails, and per-user save states (`saves/<userId>/<gameId>.state` and `.srm`) reside on NVMe under `${DOCKER_DATA_DIR}/jellyfin/data/config/plugins/configurations/Moonfin/`. This path is already covered by `manage.sh backup` Restic snapshots without matching `RESTIC_EXCLUDES`.

## Runtime Configuration Steps

1. Create `/volume1/media/games/SNES` and stage `Gothicvania (Homebrew).sfc` (`chmod 644`).
2. Create a Jellyfin Mixed Movies and Shows library named `Games` pointing to `/data/media/games` via `POST /Library/VirtualFolders?name=Games&refreshLibrary=true`, with video metadata fetchers, image extractors, trickplay, chapter extraction, and automatic refreshes disabled.
3. Update Moonbase plugin configuration via `POST /Plugins/8c5d0e91-4f2a-4b6d-9e3f-1a7c8d9e0f2b/Configuration` with `GamesEnabled: true`, `GameLibraryIds: ["<Games-ItemId>"]`, `GamesMetadataEnabled: true`, `GamesLaunchBoxEnabled: true`, and `GamesIsolateWebApp: false`.
4. Download EmulatorJS `v4.2.3` (`4.2.3.7z`), extract `data/`, repack it as a zip containing `data/`, upload it to `POST /Moonfin/Games/Cores/Upload`, and remove temporary files from `/tmp/emulatorjs-install`.
5. Verify `/Moonfin/Games/Cores/Status`, `/Moonfin/EmulatorJS/data/loader.js`, `/Moonfin/Games/Libraries`, `/Moonfin/Games/<libraryId>/Systems`, and `/Moonfin/Games/<libraryId>/Games`.

## Documentation and Test Coverage

- **Documentation**: Update the `Jellyfin` entry in `.docs/service-catalog.md` to document Moonbase web/retro emulation endpoints, read-only `/data/media/games/<SYSTEM>` ROM layout, and NVMe persistence for cores and save states.
- **Routing Smoke Test**: Add `test_vhost_moonfin_emulatorjs_internal` in `.harness/suites/test_routing.sh` verifying `https://jellyfin.kamaka.tech/Moonfin/EmulatorJS/data/loader.js` returns HTTP `200` via Caddy.
- **Interconnect & Plugin Test**: Add `test_interconnect_jellyfin_moonfin_games` in `.harness/suites/test_interconnect.sh` verifying `/data/media/games/SNES` exists inside `jellyfin`, local EmulatorJS cores report `"installed":true`, and the `Games` library is returned by `/Moonfin/Games/Libraries`.
