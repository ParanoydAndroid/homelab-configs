# Project Backlog

This backlog tracks pending architectural improvements, infrastructure tasks, and technical debt items for the homelab environment.

---

## Active Backlog Items

### [BACKLOG-001] Tailscale tmpfs Socket Optimization
* **Priority**: Medium
* **Category**: Infrastructure / Reliability
* **Component**: `tailscale/compose.yml`
* **Trigger**: Execute after the host RAID 5 rebuild / reshape finishes.

#### Description
Add a `tmpfs: [/tmp]` mount to the Tailscale subnet router service definition in `tailscale/compose.yml`.

#### Motivation & Context
Under heavy disk I/O (such as host storage array rebuilds or parity reshapes), filesystem write operations within the container's overlayfs layer experience severe latency. Because Tailscale's `containerboot` entrypoint polls for `/tmp/tailscaled.sock` during daemon initialization, disk latency can cause initialization to exceed startup timeouts (`timed out waiting for tailscaled socket`). Additionally, persisting container sockets on disk can cause benign `[warning] failed to symlink socket: file exists` messages across restarts.

Mounting a `tmpfs` on `/tmp` keeps the UNIX domain socket entirely in host memory (RAM), eliminating disk contention and guaranteeing no stale socket files survive container recreation.

#### Verification Criteria
1. `tailscale/compose.yml` defines `tmpfs: [/tmp]`.
2. Tailscale container starts cleanly without socket startup delays.
3. `docker exec tailscale tailscale status --json` reports `BackendState: "Running"`.
4. `./manage.sh test interconnect` passes with `test_interconnect_tailscale_backend_state` active.

---

### [BACKLOG-002] Volume-Tiering Skill: Single-Volume to Dual-Tier Storage Migration Runbook
* **Priority**: Low
* **Category**: Agent Skills / Storage Architecture
* **Component**: `.agents/skills/volume-tiering/SKILL.md`
* **Trigger**: On demand when users upgrade from single-pool storage to fast NVMe SSD (`DOCKER_DATA_DIR`) + bulk HDD array (`MEDIA_DIR`).

#### Description
Author a procedural operational runbook skill (`volume-tiering`) providing step-by-step guidance, validation commands, and automated data migration for separating container application data from bulk media storage.

#### Motivation & Context
Many initial homelab installations start with a single filesystem pool (e.g., `/volume1/docker` and `/volume1/media` on the same drive array). As users scale, migrating persistent container metadata, databases (PostgreSQL, SQLite), and caches to high-IOPS NVMe SSD storage while retaining multi-terabyte media libraries on bulk HDD RAID pools significantly boosts performance and reduces head thrashing. This skill will provide declarative guidance for updating root `.env` / stack `.env` variables, performing live or offline `rsync` transfers with ownership (`1000:100`) preservation, updating Restic snapshot configurations, and verifying database socket integrity post-migration.

#### Verification Criteria
1. Author `.agents/skills/volume-tiering/SKILL.md` adhering to skill format standards.
2. Include pre-flight storage capacity checks (`df -h`).
3. Detail safe `rsync -avhHAX --numeric-ids` staging commands with container stop/start sequences.
4. Include database post-migration integrity verification.

---

### [BACKLOG-004] Dynamic Tailscale Exit Node Forwarding Verification
* **Priority**: Medium
* **Category**: Quality Assurance / Network Testing
* **Component**: `.harness/suites/test_interconnect.sh`
* **Trigger**: Future network test architecture refactor.

#### Description
Design and implement an automated verification test for `vpn-bridge` that validates client internet egress and return-path routing through the Tailscale exit node without hardcoding magic routing table numbers (`52`, `51820`), rule priority values, or internal kernel policy constants.

#### Motivation & Context
The `vpn-bridge` stack co-locates `docker-wireguard-pia` with `tailscale` (exit node) inside a shared network namespace. Regressions can occur when WireGuard's default catch-all route intercepts return packets destined for Tailscale clients or when interface filter rules drop forwarded/input traffic.

Hardcoding table numbers (such as table `52` or table `51820`) or rule priorities (e.g. `5200`, `5205`, `5209`) in test assertions creates brittle coupling to implementation details and upstream package conventions. A deeper architectural solution should dynamically verify end-to-end egress and return connectivity (e.g., via non-disruptive client simulation, dynamic interface route discovery, or network namespace probes) that test the actual behavior rather than implementation constants.

#### Verification Criteria
1. The test verifies client traffic forwarding through `vpn-bridge` without hardcoding routing table IDs or priority numbers.
2. Does not mutate or destabilize the primary `homelab` subnet router (`tailscale`).
3. Does not rely on static rule priority numbering.
4. Integrates cleanly into `./manage.sh test interconnect`.

---

### [BACKLOG-005] Dedicated Tailscale + Caddy Ingress for Isolated External Media Streaming
* **Priority**: Medium
* **Category**: Mesh Networking / Ingress & Security
* **Component**: `media/compose.yml` (or dedicated stack) & Cloudflare DNS
* **Trigger**: Implementation when returning home.

#### Description
Deploy a decoupled Tailscale sidecar ingress stack (`media-share-tailscale` + `media-share-proxy`) to securely share Jellyfin media streaming with an external Tailscale user via a custom domain (`shared-media.kamakakai.com`) without Cloudflare TOS violations, exposing admin endpoints, or breaking TLS/HTTPS.

#### Motivation & Context
- Streaming media through Cloudflare Tunnels (`media.kamakakai.com`) violates Cloudflare Terms of Service (Section 2.8) for sustained or heavy bandwidth video delivery.
- Tailscale's standard node sharing suppresses advertised subnet routes (`192.168.0.0/24`) to external shared users, and subnet router SNAT masks client IPs, making Caddy host-level IP filtering brittle and ineffective.
- Exposing unencrypted HTTP (`:8096`) or self-signed certificates breaks mobile and smart TV Jellyfin apps that mandate valid TLS.
- **Architectural Design**:
  1. Dedicated Tailscale container (`media-share-tailscale`) joins the Tailnet as node `media-share` on the `homelab` bridge network.
  2. Caddy sidecar (`media-share-proxy`) sharing the network namespace (`network_mode: "service:media-share-tailscale"`) binds directly to port 443 inside that network stack.
  3. Caddy automatically provisions and renews a trusted Let's Encrypt TLS certificate for `shared-media.kamakakai.com` via Cloudflare DNS-01 API challenges.
  4. Public Cloudflare DNS record: `shared-media.kamakakai.com` `A` record points directly to the node's Tailscale `100.x.y.z` IP in **DNS-only (Grey Cloud)** mode, so zero video traffic touches Cloudflare.
  5. Caddy proxy rules forward exclusively to `jellyfin:8096` with zero virtual hosts or access to Radarr, Sonarr, Dockge, or NAS portals.
  6. Tailscale node sharing shares strictly the `media-share` node with the external user.

#### Verification Criteria
1. `media-share-tailscale` and `media-share-proxy` declared with persistent state volumes under `${DOCKER_DATA_DIR}/media-share/`.
2. Cloudflare DNS-only `A` record resolves `shared-media.kamakakai.com` to node's `100.x.y.z` Tailscale IP.
3. Caddy sidecar completes automated DNS-01 challenge and serves valid HTTPS certificate.
4. Node sharing in Tailscale Admin Console shares only `media-share` with external account.
5. External client accesses `https://shared-media.kamakakai.com` with valid TLS and streams media via direct WireGuard peer-to-peer.
6. Administrative endpoints (`radarr.kamaka.tech`, `dockge.kamaka.tech`, etc.) are completely unreachable through this ingress point.

---

---

## Completed Backlog Items

### [BACKLOG-003] E-Book & Web Serial Automation Stack (`books/compose.yml`)
* **Completed**: 2026-11-03
* **Category**: Service Stacks / Media & Productivity
* **Component**: `books/compose.yml`

#### Summary of Implementation
- Deployed Calibre-Web (`lscr.io/linuxserver/calibre-web:latest`) with `universal-calibre` format converters, authenticated OPDS endpoint for Boox e-ink readers (`https://books.kamaka.tech/opds`), and Send-to-Kindle integration.
- Deployed Readarr (`lscr.io/linuxserver/readarr:develop`) integrated with Prowlarr indexers, qBittorrent download client, and zero-copy atomic hardlinks on `${MEDIA_DIR}`.
- Deployed FanFicFare background scraping worker (`royalroad-sync`) with FlareSolverr anti-bot integration, automated chapter updates, and direct EPUB output to `/volume1/media/books/import/`.
- Configured Caddy reverse proxy routing with Let's Encrypt TLS certificates on `books.kamaka.tech` and `readarr.kamaka.tech`.
- Added 7 automated tests covering container health, virtual host routing, OPDS catalog feeds, Prowlarr/qBittorrent interconnections, and unauthenticated API rejection.
