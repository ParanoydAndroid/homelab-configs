# Active Context

## Current Focus
Active branch `feature/jellyfin-transcode-optimization`: migrated Jellyfin `/transcode` from 4 GiB RAM `tmpfs` to Btrfs No-CoW NVMe storage (`${DOCKER_DATA_DIR}/jellyfin/data/transcode`) with declarative storage/backup labels, applied QuickSync/throttling/tone-mapping settings via `POST /System/Configuration/encoding`, updated documentation, and added automated verification tests.

## Recent Changes
- (`feature/jellyfin-transcode-optimization`) Replaced Jellyfin 4 GiB `/transcode` `tmpfs` with NVMe bind mount (`${DOCKER_DATA_DIR}/jellyfin/data/transcode:/transcode`, Btrfs `+C`, `homelab.storage.btrfs=/transcode`, `homelab.backup.exclude=/transcode`), enabled throttling (`ThrottleDelaySeconds=180`), segment deletion (`SegmentKeepSeconds=300`), OpenCL/VPP HDR tone mapping, Intel low-power H.264/HEVC encoders, HEVC encoding, and VP9/AV1 hardware decode via Jellyfin's official encoding API; added `test_interconnect_jellyfin_transcoding_config` and extended `test_backup_declarative_exclusion_discovery`.
- Completed `2026.12.19`: Enabled Moonfin retro game emulation in Jellyfin (`/data/media/games/SNES`, Mixed Content `Games` library, self-hosted EmulatorJS `v4.2.3` cores, upgraded Moonbase `3.1.0.0` -> `3.2.0.0` restoring upstream SNES box art), documented catalog storage contracts, and added routing/interconnect smoke tests (83/83 passing).
- Realigned *The West Wing* Season 3 & `S00E01` (*Isaac and Ishmael*) media files: upgraded `Specials/S00E01` with the 1080p BluRay x265 release from `Season 3/`, removed the older HDTV `.mp4`, shifted `S03E02..S03E22` downward to `S03E01..S03E21`, and executed Sonarr's native `RescanSeries` + `RenameFiles` API pipeline (verified in both Sonarr and Jellyfin databases).
- Fixed remote SSH access to UGREEN NAS host (`192.168.0.3`) across Tailscale: resolved macvlan parent-child isolation by injecting a startup host route (`ip route replace 192.168.0.3/32 via 192.168.255.1`) via entrypoint in `mesh/compose.yml`. Extended `test_interconnect_tailscale_backend_state` to permanently verify host SSH reachability over the bridge (81/81 passing).
- Completed `[BACKLOG-001]`: Added `tmpfs: [/tmp]` to the primary `tailscale` subnet router service in `mesh/compose.yml` after verifying host RAID 5 rebuild is complete. Extended `test_interconnect_tailscale_backend_state` to permanently assert tmpfs presence (81/81 tests passing).
- Added `[BACKLOG-005]` to `BACKLOG.md` detailing the dedicated Tailscale + Caddy sidecar ingress architecture for isolated, TOS-compliant external media streaming via `shared-media.kamakakai.com`.
- Resolved Android Tailscale client DNS reachability warning when using `vpn-bridge` exit node: enabled forwarding and MASQUERADE for `tailscale+` to `eth0` across `LOCAL_NETWORK` (`192.168.0.0/16`) in `vpn-bridge-pia` (`mesh/compose.yml`), allowing exit node clients to resolve queries against internal LAN DNS (`192.168.0.2`). Added `test_interconnect_vpn_bridge_lan_forwarding` regression test (81/81 passing).
- Purged 30 lingering/completed e-book torrents and duplicate files from qBittorrent that predated Bindery's `remove_on_import` setting.
- Fixed `wireguard-pia` silent session stall in `torrent/compose.yml` (`KEEPALIVE: 25`, `RECONNECT: 1`, `ACTIVE_HEALTHCHECKS: 1`), corrected `PORT_SCRIPT` typo, cleared 139 blocklisted items across Radarr/Sonarr, and triggered automated re-searches.
- Fixed `vpn-bridge` exit node client return-path routing (priority 5205 for Tailscale route table 52, `tailscale+` INPUT/OUTPUT firewall rules, and TCP MSS clamping in `mesh/compose.yml`).
- Added `[BACKLOG-004]` to `BACKLOG.md` tracking dynamic end-to-end exit node forwarding verification without hardcoded routing table constants.
- Completed release `2026.11.6`.
- Adopted model-tiered subagents (`principal-reviewer` on `pro`, `grep-worker` and `diff-worker` on `flash_lite`) replacing `architect-critic` and `code-auditor`.
- Transitioned repository versioning policy to CalVer-first (`YYYY.M.D[.N]`), retiring SemVer minor/patch and reserving SemVer major exclusively for breaking changes.
- Embedded mandatory Pre-Tagging Proposal Packet human gate into `feature-completion/SKILL.md`.
- Added `test_git_hooks_installed` assertion to `.harness/suites/test_conventions.sh` (80/80 tests passing).
- Added `HOMELAB_SKIP_HOOK_TESTS=1` bypass to `manage.sh` git hooks for storage array maintenance.
- Adopted unconstrained substantive inquiry in `feature-initiation` skill and reference docs.
- Fixed ANSI C-quoting color escape codes in `manage.sh` and `.harness/lib/common.sh`.
- Added root privilege enforcement guard to `manage.sh snapshots`.

## Active Decisions
- Primary release tag is CalVer (`YYYY.M.D[.N]`), applied strictly where at least a SemVer minor was previously used (feature completions). SemVer (`vX.0.0`) is strictly reserved for breaking major releases.
- Routine patches, bug fixes, micro-commits, and documentation edits remain untagged commits on `main`.
- Keep monitored downloads clean via API manual imports when safety regex or release title mismatches prevent automatic *arr import.

## Immediate Next Steps
- Await further user instruction.
