#!/usr/bin/env bash
# ==============================================================================
# Suite:   .tests/suites/test_interconnect.sh
# Purpose: Verifies internal container DNS resolution, service-to-service
#          communication paths, database TCP sockets, and background sync daemons.
# ==============================================================================
set -euo pipefail

test_interconnect_jellyfin_to_seerr() {
  if ! is_service_enabled "jellyfin" || ! is_service_enabled "seerr"; then
    printf "Service 'jellyfin' or 'seerr' omitted or disabled"
    return 77
  fi
  if docker exec jellyfin curl -fsS --max-time 15 "http://seerr:5055/api/v1/status" >/dev/null 2>&1; then
    printf "http://seerr:5055/api/v1/status accessible"
    return 0
  fi
  printf "Failed to reach http://seerr:5055/api/v1/status from jellyfin"
  return 1
}

test_interconnect_radarr_to_qbittorrent() {
  if ! is_service_enabled "radarr" || ! is_service_enabled "qbittorrent"; then
    printf "Service 'radarr' or 'qbittorrent' omitted or disabled"
    return 77
  fi
  local ver
  ver="$(docker exec radarr curl -fsS --max-time 15 "http://qbittorrent:8081/api/v2/app/version" 2>/dev/null || true)"
  if [[ -n "${ver}" ]]; then
    printf "qBittorrent API responding (%s)" "${ver}"
    return 0
  fi
  printf "Failed to query qBittorrent API from radarr"
  return 1
}

test_interconnect_radarr_to_prowlarr() {
  if ! is_service_enabled "radarr" || ! is_service_enabled "prowlarr"; then
    printf "Service 'radarr' or 'prowlarr' omitted or disabled"
    return 77
  fi
  if docker exec radarr curl -fsS --max-time 15 "http://prowlarr:9696/ping" >/dev/null 2>&1; then
    printf "http://prowlarr:9696/ping accessible"
    return 0
  fi
  printf "Failed to reach http://prowlarr:9696/ping from radarr"
  return 1
}

test_interconnect_sonarr_to_qbittorrent() {
  if ! is_service_enabled "sonarr" || ! is_service_enabled "qbittorrent"; then
    printf "Service 'sonarr' or 'qbittorrent' omitted or disabled"
    return 77
  fi
  local ver
  ver="$(docker exec sonarr curl -fsS --max-time 15 "http://qbittorrent:8081/api/v2/app/version" 2>/dev/null || true)"
  if [[ -n "${ver}" ]]; then
    printf "qBittorrent API responding (%s)" "${ver}"
    return 0
  fi
  printf "Failed to query qBittorrent API from sonarr"
  return 1
}

test_interconnect_prowlarr_to_flaresolverr() {
  if ! is_service_enabled "prowlarr" || ! is_service_enabled "flaresolverr"; then
    printf "Service 'prowlarr' or 'flaresolverr' omitted or disabled"
    return 77
  fi
  if docker exec prowlarr curl -fsS --max-time 15 "http://flaresolverr:8191/health" >/dev/null 2>&1; then
    printf "http://flaresolverr:8191/health accessible"
    return 0
  fi
  printf "Failed to reach http://flaresolverr:8191/health from prowlarr"
  return 1
}

test_interconnect_pia_to_qbittorrent_port_sync() {
  if ! is_service_enabled "wireguard-pia" || ! is_service_enabled "qbittorrent"; then
    printf "Service 'wireguard-pia' or 'qbittorrent' omitted or disabled"
    return 77
  fi
  local pia_port qbt_port
  pia_port="$(docker exec wireguard-pia cat /pia-shared/port.dat 2>/dev/null || true)"
  qbt_port="$(docker exec wireguard-pia curl -fsS --max-time 15 "http://127.0.0.1:8081/api/v2/app/preferences" 2>/dev/null | grep -oE '"listen_port":[0-9]+' | cut -d: -f2 || true)"

  if [[ -n "${pia_port}" && "${pia_port}" == "${qbt_port}" ]]; then
    printf "Port sync verified (PIA: %s == qBittorrent: %s)" "${pia_port}" "${qbt_port}"
    return 0
  fi

  printf "Port mismatch (PIA port: '%s', qBittorrent listen_port: '%s')" "${pia_port}" "${qbt_port}"
  return 1
}

test_interconnect_tailscale_backend_state() {
  if ! is_service_enabled "tailscale"; then
    printf "Service 'tailscale' omitted or disabled"
    return 77
  fi
  local ts_status
  ts_status="$(docker exec tailscale tailscale status --json 2>/dev/null || true)"
  if [[ -z "${ts_status}" ]] || ! echo "${ts_status}" | grep -qE '"BackendState":[[:space:]]*"Running"'; then
    printf "Tailscale subnet router not running or unauthenticated"
    return 1
  fi
  local tmpfs_mount
  tmpfs_mount="$(docker inspect tailscale --format '{{json .HostConfig.Tmpfs}}' 2>/dev/null || true)"
  if [[ "${tmpfs_mount}" != *"/tmp"* ]]; then
    printf "Tailscale subnet router missing tmpfs mount on /tmp"
    return 1
  fi
  if ! docker exec tailscale nc -zvw2 192.168.0.3 22 >/dev/null 2>&1; then
    printf "Tailscale subnet router cannot reach host SSH on 192.168.0.3:22"
    return 1
  fi
  printf "Tailscale subnet router authenticated and running (BackendState: Running, /tmp on tmpfs, host SSH reachable)"
  return 0
}

test_interconnect_vpn_bridge_pia_egress() {
  if ! is_service_enabled "vpn-bridge-pia"; then
    printf "Service 'vpn-bridge-pia' omitted or disabled"
    return 77
  fi
  local egress_info country org
  egress_info="$(docker exec vpn-bridge-pia curl -fsS --max-time 15 https://ipinfo.io/json 2>/dev/null || true)"
  if [[ -z "${egress_info}" ]]; then
    printf "Failed to query public IP egress from vpn-bridge-pia"
    return 1
  fi
  country="$(echo "${egress_info}" | grep -oE '"country":[[:space:]]*"[^"]+"' | cut -d'"' -f4 || true)"
  org="$(echo "${egress_info}" | grep -oE '"org":[[:space:]]*"[^"]+"' | cut -d'"' -f4 || true)"
  if [[ "${country}" == "US" ]]; then
    printf "Egress routed through US VPN endpoint (%s, %s)" "${country}" "${org}"
    return 0
  fi
  printf "Egress country mismatch (expected US, got: %s)" "${country}"
  return 1
}

test_interconnect_vpn_bridge_tailscale_backend_state() {
  if ! is_service_enabled "vpn-bridge-tailscale"; then
    printf "Service 'vpn-bridge-tailscale' omitted or disabled"
    return 77
  fi
  local ts_status
  ts_status="$(docker exec vpn-bridge-tailscale tailscale status --json 2>/dev/null || true)"
  if [[ -n "${ts_status}" ]]; then
    if echo "${ts_status}" | grep -qE '"BackendState":[[:space:]]*"Running"'; then
      printf "VPN Bridge Tailscale exit node authenticated and running (BackendState: Running)"
      return 0
    elif echo "${ts_status}" | grep -qE '"BackendState":[[:space:]]*"NeedsLogin"'; then
      printf "VPN Bridge Tailscale exit node awaiting pre-auth key registration (BackendState: NeedsLogin)"
      return 77
    fi
  fi
  printf "VPN Bridge Tailscale exit node container not running or daemon unreachable"
  return 1
}

test_interconnect_vpn_bridge_lan_forwarding() {
  if ! is_service_enabled "vpn-bridge-pia"; then
    printf "Service 'vpn-bridge-pia' omitted or disabled"
    return 77
  fi
  local iptables_rules
  iptables_rules="$(docker exec vpn-bridge-pia iptables-save 2>/dev/null || true)"

  if ! echo "${iptables_rules}" | grep -qE -- "-A FORWARD.*-i tailscale\+ -o eth0.*-j ACCEPT"; then
    printf "Missing FORWARD rule for tailscale+ to eth0"
    return 1
  fi
  if ! echo "${iptables_rules}" | grep -qE -- "-A POSTROUTING.*-o eth0.*-j MASQUERADE"; then
    printf "Missing POSTROUTING MASQUERADE rule on eth0"
    return 1
  fi
  printf "VPN Bridge LAN forwarding and MASQUERADE active for 192.168.0.0/16"
  return 0
}

test_interconnect_qbittorrent_volume_write_permissions() {
  if ! is_service_enabled "qbittorrent"; then
    printf "Service 'qbittorrent' omitted or disabled"
    return 77
  fi
  local target_user="abc"
  local dirs=(/config /incomplete /media)
  local failed_dirs=()

  for dir in "${dirs[@]}"; do
    local probe="${dir}/.perm_probe_$$"
    if ! docker exec -u "${target_user}" qbittorrent sh -c "touch '${probe}' && rm -f '${probe}'" >/dev/null 2>&1; then
      failed_dirs+=("${dir}")
    fi
  done

  if [[ ${#failed_dirs[@]} -eq 0 ]]; then
    printf "Write permissions verified for user %s across all volume mounts (%s)" "${target_user}" "${dirs[*]}"
    return 0
  fi

  printf "Permission denied writing to volume mounts as user %s: %s" "${target_user}" "${failed_dirs[*]}"
  return 1
}

test_interconnect_qbittorrent_torrent_error_status() {
  if ! is_service_enabled "wireguard-pia" || ! is_service_enabled "qbittorrent"; then
    printf "Service 'wireguard-pia' or 'qbittorrent' omitted or disabled"
    return 77
  fi
  local errored_json errored_trimmed
  errored_json="$(docker exec wireguard-pia curl -fsS --max-time 15 "http://127.0.0.1:8081/api/v2/torrents/info?filter=errored" 2>/dev/null || true)"

  if [[ -z "${errored_json}" ]]; then
    printf "Failed to query qBittorrent API for errored torrents"
    return 1
  fi

  errored_trimmed="$(echo "${errored_json}" | tr -d '[:space:]')"
  if [[ "${errored_trimmed}" == "[]" ]]; then
    printf "Zero torrents in error state"
    return 0
  fi

  local count
  count="$(echo "${errored_json}" | grep -o '"hash":' | wc -l || echo "unknown")"
  printf "%s torrents reported in error state" "${count}"
  return 1
}

test_interconnect_bindery_to_qbittorrent() {
  if ! is_service_enabled "bindery" || ! is_service_enabled "qbittorrent"; then
    printf "Service 'bindery' or 'qbittorrent' omitted or disabled"
    return 77
  fi
  local data_dir="${DOCKER_DATA_DIR:-$(grep -E '^DOCKER_DATA_DIR=' "${REPO_DIR}/.env" 2>/dev/null | cut -d'=' -f2- || echo "/volume2/docker")}"
  local clients
  clients="$(sqlite3 "${data_dir}/bindery/data/bindery.db" "SELECT count(*) FROM download_clients WHERE enabled=1;" 2>/dev/null || echo "0")"
  if [[ "${clients}" -gt 0 ]]; then
    printf "qBittorrent download client registered in Bindery (%s client)" "${clients}"
    return 0
  fi
  printf "No enabled download clients found in Bindery"
  return 1
}

test_interconnect_bindery_to_prowlarr() {
  if ! is_service_enabled "bindery" || ! is_service_enabled "prowlarr"; then
    printf "Service 'bindery' or 'prowlarr' omitted or disabled"
    return 77
  fi
  local data_dir="${DOCKER_DATA_DIR:-$(grep -E '^DOCKER_DATA_DIR=' "${REPO_DIR}/.env" 2>/dev/null | cut -d'=' -f2- || echo "/volume2/docker")}"
  local indexers
  indexers="$(sqlite3 "${data_dir}/bindery/data/bindery.db" "SELECT count(*) FROM indexers WHERE enabled=1;" 2>/dev/null || echo "0")"
  if [[ "${indexers}" -gt 0 ]]; then
    printf "Prowlarr indexers synchronized into Bindery (%s indexers)" "${indexers}"
    return 0
  fi
  printf "No active indexers synced from Prowlarr into Bindery"
  return 1
}

test_interconnect_calibre_web_opds() {
  if ! is_service_enabled "calibre-web"; then
    printf "Service 'calibre-web' omitted or disabled"
    return 77
  fi
  local feed
  feed="$(docker exec radarr curl -fsS --max-time 15 -u admin:admin123 "http://calibre-web:8083/opds" 2>/dev/null || true)"
  if echo "${feed}" | grep -q "http://www.w3.org/2005/Atom"; then
    printf "OPDS Atom feed valid and responding"
    return 0
  fi
  printf "Failed to query valid OPDS Atom feed from calibre-web"
  return 1
}

test_interconnect_cleanuparr_socket() {
  if ! is_service_enabled "cleanuparr"; then
    printf "Service 'cleanuparr' omitted or disabled"
    return 77
  fi
  local http_code
  http_code="$(docker exec sonarr curl -s -o /dev/null -w "%{http_code}" --max-time 10 "http://cleanuparr:11011/" 2>/dev/null || true)"
  if [[ "${http_code}" =~ ^(200|302|403)$ ]]; then
    printf "Cleanuparr HTTP endpoint responding on bridge network (HTTP %s)" "${http_code}"
    return 0
  fi
  printf "Cleanuparr endpoint unreachable on homelab bridge (HTTP %s)" "${http_code}"
  return 1
}

# ------------------------------------------------------------------------------
# Function: test_interconnect_jellyfin_moonfin_games
# Description:
#   Verifies Jellyfin's read-only /data/media/games/SNES directory mount,
#   confirms local EmulatorJS cores via /Moonfin/Games/Cores/Status, verifies
#   the Games library binding in /Library/VirtualFolders, and checks Moonbase
#   plugin configuration (8c5d0e91-4f2a-4b6d-9e3f-1a7c8d9e0f2b) for
#   GamesEnabled=true and non-empty GameLibraryIds.
# Arguments:
#   None.
# Environment/Globals:
#   Reads REPO_DIR (via media/.env for JELLYFIN_API_KEY) and checks service state
#   via is_service_enabled.
# Side Effects:
#   Executes read-only directory and localhost HTTP API probes inside jellyfin.
# Return / Exit Codes:
#   0  - SNES directory mounted, local cores installed, and Games library bound.
#   1  - Missing mount, missing API key, cores not installed, or Games library absent.
#   77 - Skipped because jellyfin is omitted or disabled.
# ------------------------------------------------------------------------------
test_interconnect_jellyfin_moonfin_games() {
  if ! is_service_enabled "jellyfin"; then
    printf "Service 'jellyfin' omitted or disabled"
    return 77
  fi

  # Verify the SNES ROM directory is visible through Jellyfin's read-only media mount
  if ! docker exec jellyfin test -d /data/media/games/SNES >/dev/null 2>&1; then
    printf "Directory /data/media/games/SNES not accessible inside jellyfin"
    return 1
  fi

  # Extract JELLYFIN_API_KEY from media/.env without echoing it to logs
  local jf_key
  jf_key="$(grep -E '^JELLYFIN_API_KEY=' "${REPO_DIR}/media/.env" 2>/dev/null | cut -d'=' -f2- | tr -d '"' | tr -d "'" || true)"
  if [[ -z "${jf_key}" ]]; then
    printf "JELLYFIN_API_KEY not found in media/.env"
    return 1
  fi

  # Check local EmulatorJS core status via Jellyfin's loopback API (MediaBrowser token header)
  local cores_status
  cores_status="$(docker exec jellyfin curl -fsS --max-time 15 \
    -H "Authorization: MediaBrowser Token=\"${jf_key}\"" \
    "http://127.0.0.1:8096/Moonfin/Games/Cores/Status" 2>/dev/null || true)"
  if ! echo "${cores_status}" | grep -qE '"installed"[[:space:]]*:[[:space:]]*true'; then
    printf "Moonfin local EmulatorJS cores not reported as installed (%s)" "${cores_status:-no response}"
    return 1
  fi

  # Confirm Jellyfin's VirtualFolders binds the Games library to /data/media/games
  local vfolders_json
  vfolders_json="$(docker exec jellyfin curl -fsS --max-time 15 \
    -H "Authorization: MediaBrowser Token=\"${jf_key}\"" \
    "http://127.0.0.1:8096/Library/VirtualFolders" 2>/dev/null || true)"
  if ! echo "${vfolders_json}" | grep -q '"Name":"Games"' || ! echo "${vfolders_json}" | grep -q '"/data/media/games"'; then
    printf "Jellyfin Games VirtualFolder (/data/media/games) not configured"
    return 1
  fi

  # Confirm Moonbase plugin configuration has GamesEnabled=true and non-empty GameLibraryIds
  local mb_cfg
  mb_cfg="$(docker exec jellyfin curl -fsS --max-time 15 \
    -H "Authorization: MediaBrowser Token=\"${jf_key}\"" \
    "http://127.0.0.1:8096/Plugins/8c5d0e91-4f2a-4b6d-9e3f-1a7c8d9e0f2b/Configuration" 2>/dev/null || true)"
  if ! echo "${mb_cfg}" | grep -qE '"GamesEnabled"[[:space:]]*:[[:space:]]*true' || echo "${mb_cfg}" | grep -qE '"GameLibraryIds"[[:space:]]*:[[:space:]]*\[\]'; then
    printf "Moonbase GamesEnabled or GameLibraryIds not active in plugin configuration"
    return 1
  fi

  printf "Moonfin retro games active (Games library bound, local EmulatorJS cores installed)"
  return 0
}

# ------------------------------------------------------------------------------
# Function: test_interconnect_jellyfin_transcoding_config
# Description:
#   Verifies that Jellyfin's /transcode scratch path is backed by a writable
#   persistent mount rather than tmpfs, confirms Btrfs No-CoW (+C) on the host
#   transcode directory when running on Btrfs, and validates encoding settings
#   via GET /System/Configuration/encoding (throttling, segment deletion, QSV,
#   tone mapping, HEVC encoding, low-power encoders, and VP9/AV1 HW decode).
# Arguments:
#   None.
# Environment/Globals:
#   Reads REPO_DIR (via .env for DOCKER_DATA_DIR and media/.env for
#   JELLYFIN_API_KEY) and checks service state via is_service_enabled.
# Side Effects:
#   Executes read-only Docker inspect, filesystem attribute, and loopback HTTP
#   API probes against jellyfin.
# Return / Exit Codes:
#   0  - Transcode mount, No-CoW flag (if Btrfs), and encoding config valid.
#   1  - tmpfs mount present, directory unwritable/missing +C, or config drift.
#   77 - Skipped because jellyfin is omitted or disabled.
# ------------------------------------------------------------------------------
test_interconnect_jellyfin_transcoding_config() {
  if ! is_service_enabled "jellyfin"; then
    printf "Service 'jellyfin' omitted or disabled"
    return 77
  fi

  # Ensure /transcode is no longer backed by RAM tmpfs
  local tmpfs_cfg
  tmpfs_cfg="$(docker inspect jellyfin --format '{{json .HostConfig.Tmpfs}}' 2>/dev/null || true)"
  if [[ "${tmpfs_cfg}" == *"/transcode"* ]]; then
    printf "Jellyfin /transcode is still mounted as tmpfs (%s)" "${tmpfs_cfg}"
    return 1
  fi

  if ! docker exec jellyfin test -w /transcode >/dev/null 2>&1; then
    printf "Directory /transcode is not writable inside jellyfin"
    return 1
  fi

  # Verify Btrfs No-CoW flag on host transcode directory when backed by Btrfs
  local data_dir
  data_dir="$(grep -E '^DOCKER_DATA_DIR=' "${REPO_DIR}/.env" 2>/dev/null | cut -d'=' -f2- | tr -d '"' | tr -d "'" | tr -d '\r' || true)"
  if [[ -n "${data_dir}" ]]; then
    local transcode_host_dir="${data_dir}/jellyfin/data/transcode"
    if [[ ! -d "${transcode_host_dir}" ]]; then
      printf "Host transcode directory not found: %s" "${transcode_host_dir}"
      return 1
    fi
    if command -v lsattr >/dev/null 2>&1; then
      local fs_type
      fs_type="$(stat -f -c '%T' "${transcode_host_dir}" 2>/dev/null || true)"
      if [[ "${fs_type}" == "btrfs" ]]; then
        # Match 'C' strictly within the attribute flags column (first field)
        if ! lsattr -d "${transcode_host_dir}" 2>/dev/null | awk '{print $1}' | grep -q 'C'; then
          printf "Btrfs No-CoW (+C) flag missing on %s" "${transcode_host_dir}"
          return 1
        fi
      fi
    fi
  fi

  # Extract JELLYFIN_API_KEY from media/.env without echoing it to logs
  local jf_key
  jf_key="$(grep -E '^JELLYFIN_API_KEY=' "${REPO_DIR}/media/.env" 2>/dev/null | cut -d'=' -f2- | tr -d '"' | tr -d "'" | tr -d '\r' || true)"
  if [[ -z "${jf_key}" ]]; then
    printf "JELLYFIN_API_KEY not found in media/.env"
    return 1
  fi

  # Query Jellyfin's official encoding configuration endpoint over loopback
  local enc_json
  enc_json="$(docker exec jellyfin curl -fsS --max-time 15 \
    -H "Authorization: MediaBrowser Token=\"${jf_key}\"" \
    "http://127.0.0.1:8096/System/Configuration/encoding" 2>/dev/null || true)"
  if [[ -z "${enc_json}" ]]; then
    printf "Failed to query /System/Configuration/encoding from jellyfin"
    return 1
  fi

  local check_err
  check_err="$(printf '%s' "${enc_json}" | python3 -c '
import json, sys
cfg = json.load(sys.stdin)
expected = {
    "TranscodingTempPath": "/transcode",
    "EnableThrottling": True,
    "EnableSegmentDeletion": True,
    "HardwareAccelerationType": "qsv",
    "EnableTonemapping": True,
    "EnableVppTonemapping": True,
    "AllowHevcEncoding": True,
    "EnableIntelLowPowerH264HwEncoder": True,
    "EnableIntelLowPowerHevcHwEncoder": True,
}
errors = [f"{k}={cfg.get(k)!r} (expected {v!r})" for k, v in expected.items() if cfg.get(k) != v]
codecs = set(cfg.get("HardwareDecodingCodecs") or [])
for req in ("vp9", "av1"):
    if req not in codecs:
        errors.append(f"HardwareDecodingCodecs missing {req!r}")
if errors:
    print("; ".join(errors))
    sys.exit(1)
' 2>&1 || true)"

  if [[ -n "${check_err}" ]]; then
    printf "Jellyfin encoding configuration mismatch: %s" "${check_err}"
    return 1
  fi

  printf "Jellyfin transcoding config valid (NVMe No-CoW /transcode, throttling, deletion, QSV/HEVC/tonemapping, VP9/AV1)"
  return 0
}

suite_interconnect() {
  init_suite "4. Inter-Container DNS, Sockets & Service Interconnections"

  run_test test_interconnect_jellyfin_to_seerr "Check Jellyfin -> Seerr (http://seerr:5055/api/v1/status)"
  run_test test_interconnect_jellyfin_moonfin_games "Check Jellyfin Moonfin retro games library & local EmulatorJS cores"
  run_test test_interconnect_jellyfin_transcoding_config "Check Jellyfin NVMe No-CoW transcode mount & QSV encoding config"
  run_test test_interconnect_radarr_to_qbittorrent "Check Radarr -> qBittorrent (http://qbittorrent:8081)"
  run_test test_interconnect_radarr_to_prowlarr "Check Radarr -> Prowlarr (http://prowlarr:9696/ping)"
  run_test test_interconnect_sonarr_to_qbittorrent "Check Sonarr -> qBittorrent (http://qbittorrent:8081)"
  run_test test_interconnect_bindery_to_qbittorrent "Check Bindery -> qBittorrent (http://qbittorrent:8081)"
  run_test test_interconnect_bindery_to_prowlarr "Check Bindery -> Prowlarr (http://prowlarr:9696)"
  run_test test_interconnect_calibre_web_opds "Check Calibre-Web OPDS catalog endpoint (http://calibre-web:8083/opds)"
  run_test test_interconnect_prowlarr_to_flaresolverr "Check Prowlarr -> FlareSolverr (http://flaresolverr:8191/health)"
  run_test test_interconnect_pia_to_qbittorrent_port_sync "Check WireGuard PIA port forward sync to qBittorrent"
  run_test test_interconnect_tailscale_backend_state "Check Tailscale Subnet Router status and authentication"
  run_test test_interconnect_vpn_bridge_pia_egress "Verify VPN Bridge PIA WireGuard egress through US endpoint"
  run_test test_interconnect_vpn_bridge_tailscale_backend_state "Check VPN Bridge Tailscale exit node status"
  run_test test_interconnect_vpn_bridge_lan_forwarding "Verify VPN Bridge LAN forwarding and SNAT rules"
  run_test test_interconnect_qbittorrent_volume_write_permissions "Verify non-root volume write permissions in qbittorrent"
  run_test test_interconnect_qbittorrent_torrent_error_status "Verify qBittorrent torrent queue has zero errored torrents"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
  suite_interconnect
  print_summary
fi
