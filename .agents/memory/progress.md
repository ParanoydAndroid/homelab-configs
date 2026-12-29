# Project Progress & Milestones

## Completed Capabilities
- [x] Baseline homelab infrastructure operational: 20 active container services managed via Dockge.
- [x] Dual-homed Caddy reverse proxy on `external_npm` macvlan (`192.168.0.4`) with automated TLS (`*.kamaka.tech`).
- [x] Zero-downtime Restic backup automation with online database staging and retention pruning.
- [x] Automated smoke, routing, interconnect, direct admin, and security test suites.
- [x] Dual-tagging release model (SemVer + CalVer) and changelog governance.
- [x] Modern multi-agent harness aligned with `ParanoydAndroid/coding-agent`.
  - [x] Architectural plan drafted, executed, and archived.
  - [x] Session memory bank established (`.agents/memory/`).
  - [x] Invocable subagents authored and tiered (`principal-reviewer` on `pro`, `grep-worker` and `diff-worker` on `flash_lite`).
  - [x] Modular scoped rules authored (`.agents/rules/`).
  - [x] Canonical root `AGENTS.md` and ecosystem symlinks converged.
  - [x] Test harness migrated to `.harness/` with new `conventions` suite.
  - [x] Unified `manage.sh` master entrypoint implemented.
  - [x] GitHub Actions CI workflow authored (`.github/workflows/ci.yml`).
  - [x] Git hooks guarding `main` installed and hardened with `test all`.
  - [x] Legacy `.tests/` directory and symlink decommissioned.
  - [x] Comprehensive repository-wide documentation and link audit completed (129/129 valid).
  - [x] Tracked and host systemd unit files updated to `manage.sh`.
  - [x] Legacy `homelab.sh` fully decommissioned.
  - [x] Codified CalVer-first release governance (CalVer tags applied strictly where SemVer minor was used before; routine patches remain untagged commits on main; SemVer major reserved for breaking changes).
  - [x] Release `2026.11.6` completed and verified.
- [x] Enabled Moonfin retro game emulation in Jellyfin (`/data/media/games/SNES`, Moonbase `3.2.0.0`, self-hosted offline EmulatorJS `v4.2.3` cores, and NVMe save-state persistence) with automated routing and interconnect test assertions.
- [x] Release `2026.12.19` completed and verified.
- [x] Migrated Jellyfin `/transcode` scratch storage to Btrfs No-CoW NVMe with declarative storage/backup labels and enabled QuickSync throttling, segment deletion, HDR tone mapping, low-power H.264/HEVC encoding, and VP9/AV1 hardware decoding.
- [x] Release `2026.12.29` completed and verified.

## Verification Status
- Automated test suite: 84/84 passing (`./manage.sh test all`).
- Codebase & infrastructure audit: Clean, zero issues (`./manage.sh audit`).
- Markdown link audit: 129/129 links valid across 43 files.
- Active containers: 20/20 running and healthy.
- Active release: `2026.12.29`.

## Recent Fixes
- [x] Realigned *The West Wing* Season 3 & `S00E01` (*Isaac and Ishmael*) media files: upgraded `S00E01` in `Specials/` to the 1080p BluRay x265 copy, shifted `S03E02..S03E22` to `S03E01..S03E21`, and renamed all 22 files via Sonarr's `RescanSeries` and `RenameFiles` APIs.
- [x] Implemented `[BACKLOG-001]`: Added `tmpfs: [/tmp]` to primary `tailscale` subnet router in `mesh/compose.yml` to eliminate overlayfs socket contention, confirmed RAID 5 rebuild is complete, and extended test harness assertions.
- [x] Corrected ANSI C-quoting escape sequences (`$'\033[...m'`) in `manage.sh` and `.harness/lib/common.sh` so help heredocs render colors across terminals (including mobile Termux/SSH).
- [x] Added root privilege check to `manage.sh snapshots` to properly inform non-root users when repository keys require elevated permissions.

## Known Issues / Backlog
- None.
