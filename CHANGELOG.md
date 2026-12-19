# Changelog

## [v1.25] - 2026-12-19
### Changed
- **Unified Server Suite Compatibility:** Updated Web Panel DB lookups (`core/service.py`), test imports, and README links to use the unified **BlueFalcon Server Suite v10.0** (`/opt/bluefalcon/suite`, with `/opt/bluefalcon/panel` fallback).

## [v1.24] - 2026-12-19
### Changed
- **Shared VPN UI Macros (`panel_plugin/templates/wireguard.html`):** Migrated the bulk actions dropdown, user search/filter bar, 9-column table header, and bulk value prompt modal to Panel Core's shared `partials/vpn_macros.html` and semantic `.bf-btn-*` classes.

## [v1.23] - 2026-12-19
### Added
- **User Search & Quick Filters (`panel_plugin/templates/wireguard.html`):** Added a compact search box (username or IP) and `All` / `Online` / `Paused` filter pills above the WireGuard users table (works on desktop and mobile cards and stays synced with live status polling).
- **Read-Only User Status Page (`panel_plugin/routes.py`, `wireguard.html`):** Added a public read-only `/wireguard/status/<token>` page showing remaining data, traffic bar, days left, scannable App QR, and 1-click `.conf` download (24h token TTL) with a **Status Link** copy button inside Config Manager.

## [v1.22] - 2026-12-19
### Fixed
- **Truncated `PUBKEY=` Bug Breaking Live Traffic & Status (`install.sh`, `cli.sh`, `core/db.py`, `core/service.py`, `core/expiry.py`):** Replaced `awk -F=` (which stripped the trailing `=` from 44-char base64 WireGuard public keys on bulk-installed and CLI-created users, causing `Status` to stay `Offline` and `Traffic` to stay `0 B`) with `sed -n 's/^PUBKEY=//p'`, added automatic DB self-healing for already-created peers in `init_db()`, and added regression test `test_wg_truncated_pub_key_auto_heal_and_traffic_match`.

## [v1.21] - 2026-12-17
### Changed
- **Local Workspace Layout:** Updated `.agents/AGENTS.md` and `tests/test_wireguard_plugin.py` sibling repository paths (`Panel`, `Essentials`, `WARP`, `OpenVPN`, `AmneziaWG`, `Xray`) to match `d:\Dev\Github\BlueFalcon\10- Server Suite\`.

## [v1.20] - 2026-12-17
### Added
- **Multi-Select & Bulk Actions (`panel_plugin/routes.py`, `wireguard.html`):** Added row checkboxes, select-all toggle, `Actions` glass dropdown menu, and `POST /wireguard/api/peers/batch` supporting Enable, Disable, Add Traffic (+GB), Set Traffic Limit, Set Expiry (Days), Reset Traffic, and Delete Selected.
- **Unified Config Manager & Edit User Modals:** Added App QR / Download QR tabs (via temporary `/api/qr-dl-info` + `/qr-dl/<token>`), Copy Link, and Download `.conf` in one Config Manager modal, plus limits/reset/delete in one Edit User modal.
- **Total/Remaining Duration (`core/db.py`):** Added `total_days` column and automatic migration so the `Time` column displays `remaining/total` (e.g. `29/30d`).
### Changed
- **9-Column Users Table & Right-Aligned Info Icon:** Adopted balanced 9-column layout (`Check`, `Config`, `Edit`, `User`, `Enabled`, `Status`, `Traffic`, `Time`, `Speed`) with zero clipping and moved the desktop hero info icon to the right of metadata chips.
- **Ecosystem Rename:** Renamed repository, folder, and display name to **BlueFalcon WireGuard Server** (`bluefalcon-wireguard-server`).
## [v1.19] - 2026-12-17
### Changed
- **Zero-Shift Fixed Users Table & Sanaei-Style Traffic Capsule (`panel_plugin/templates/wireguard.html`):** Switched the Users table to `.bf-users-table` (`table-layout: fixed` with locked `<colgroup>` widths), uniform-width `.bf-online-pill` and `.bf-speed-pill` badges (eliminating column jitter during live 2s polling), and the sleek single-row `.bf-traffic-pill` (`used` | smooth 8 px green/amber/red progress bar | `limit`).

## [v1.18] - 2026-12-17
### Added
- **Per-User Data Limits & 1-Minute Enforcer (`core/db.py`, `core/expiry.py`, `core/service.py`, `core/setup_server.sh`, `install.sh`, `panel_plugin/routes.py`):** Added `data_limit_bytes`, live byte checkpoints (`live_rx`/`live_tx`), and `pause_reason` columns with automatic SQLite migration, `BF_BULK_DATA_GB` initial bulk support, `POST /wireguard/api/peers/<name>/limits` & `/reset-traffic` endpoints, and a 1-minute cron enforcer that pauses users on expiry or quota exhaustion (3X-UI style) with `Quota Reached` / `Expired` badges.

### Changed
- **Single-Line `Users` Header, `Bulk Create` Toggle & Consistent Terminology (`panel_plugin/templates/wireguard.html`):** Fixed mobile header wrapping via `.bf-card-row-head` (`Users (N)` + `+ Add User` always on one line), replaced the 2-tab Single/Bulk switch with a clean **Bulk Create** toggle inside the Add User popup (plus `Data Limit (GB)` field), added traffic quota progress bars + **Edit Limits** / **Reset Traffic** row actions, and standardized all `Client` labels to `User` / `Users`.

## [v1.17] - 2026-12-17
### Added
- **Service Start/Stop & Bulk User Creation API (`core/service.py`, `panel_plugin/routes.py`):** Added live `wg-quick@wg0` status detection, `POST /wireguard/api/service`, and `POST /wireguard/api/peers/bulk` to batch-create 1–100 peers anytime after installation.

### Changed
- **Unified Living Status Pill, Settings Popup & `+ Add Users` Popup (`panel_plugin/templates/wireguard.html`):** Combined service status and Start/Stop into one pulsing pill beside a `⚙` Settings modal (including Danger Zone `Remove WireGuard`), and replaced the permanent inline Add User box with a `+ Add Users` popup supporting both Single and Bulk creation.

## [v1.16] - 2026-12-17
### Fixed
- **WARP Coexistence (`core/setup_server.sh`, `install.sh`):** Added `FwMark = 51820` to `/etc/wireguard/wg0.conf` (and auto-patched existing installs + live `wg0` sockets on update) so WireGuard handshakes reply cleanly over native `eth0` while client internet traffic exits through Cloudflare WARP.
- **Strict Client-Safe `.conf` Filenames (`core/service.py`, `panel_plugin/routes.py`, `core/share_server.py`):** Added `build_safe_conf_filename()` generating strictly lowercase `[a-z0-9_-]` filenames with stems `<= 15` characters (e.g., `riga2-user1.conf`) so official WireGuard clients on Windows, Android, iOS, macOS, and Linux import downloads directly without renaming.

## [v1.15] - 2026-12-17
### Changed
- **Mobile-Polished Top Card & Action Buttons (`panel_plugin/templates/wireguard.html`):** Anchored `ⓘ` cleanly in the mobile card header above the 2-column `.bf-meta-strip` stat grid, wired `WireGuard Settings` and `Remove WireGuard` into the global `.bf-action-bar` previewer, and made `Add User` full-width centered on mobile.

## [v1.14] - 2026-12-17
### Changed
- **Grouped Top Summary Chips & Full-Width Layout (`panel_plugin/templates/wireguard.html`):** Separated `Interface`, `Port`, `DNS`, and `Users` into distinct `.bf-meta-chip` pills inside a full-width glass header card and moved the settings helper note into a clean `ⓘ` info popover.

## [v1.13] - 2026-12-17
### Changed
- **Integrated Inside-Box Port Randomizer (`panel_plugin/templates/wireguard.html`):** Moved the random-port refresh SVG icon inside the right edge of both deploy and settings port inputs (`.bf-port-wrap` / `.bf-port-roll`) with smooth spin feedback.

## [v1.12] - 2026-12-17
### Changed
- **3X-UI–Style Client Management Table (`panel_plugin/templates/wireguard.html`):** Upgraded the Users table to match 3X-UI (`Actions` icon buttons on left, `Enabled` toggle, `Online` pill, `Client`, `Traffic`, `Speed` badge, and `Duration` pill `∞`/`30d`), added `ⓘ` info popover, and routed alerts through global floating toasts.

## [v1.11] - 2026-12-16
### Changed
- **Random Free UDP Port Default (`core/ports.py`, `install.sh`, `panel_plugin/routes.py`, `panel_plugin/templates/wireguard.html`):** Pre-fills a real conflict-free random UDP port (`10000–60000`, avoiding `51820–51830`) with a `↻` re-roll button instead of fixed `51820` (still editable to any port).

## [v1.10] - 2026-12-16
### Added
- **AmneziaWG UDP Port-Conflict Guard (`core/ports.py`):** Checks `/opt/bluefalcon/amneziawg/data/amneziawg.db` so WireGuard UDP port selection never collides with BlueFalcon AmneziaWG Server.
- Expanded ecosystem integration test (`tests/test_wireguard_plugin.py`) to verify all **6** BlueFalcon plugins (`essentials`, `warp`, `openvpn`, `wireguard`, `amneziawg`, `xray`) mount side-by-side cleanly with zero collisions.

## [v1.9] - 2026-12-15
### Added
- **3X-UI / Server Xray UDP Port-Conflict Guard (`core/ports.py` & `install.sh`):** Checks `/etc/x-ui/x-ui.db` active inbounds (such as Hysteria2) so WireGuard UDP port selection never collides with Xray.
- Expanded ecosystem integration test (`tests/test_wireguard_plugin.py`) to verify all **5** BlueFalcon plugins (`essentials`, `warp`, `openvpn`, `wireguard`, `xray`) mount side-by-side cleanly with zero collisions.

## [v1.8] - 2026-12-15
### Changed
- Upgraded **Download Configs** (`cli.sh`) to support single (`1`), multi-select (`1,2`), or all (`A`) selections and display each user's download link + QR code inside its own clearly bordered `[pos/total] Username` card so users are visually separated and never confused.

## [v1.7] - 2026-12-15
### Added
- Added optional bulk initial-user creation in `install.sh` (`BF_BULK_USERS=1`, `BF_BULK_PREFIX`, `BF_BULK_DAYS`, `BF_BULK_COUNT`) so enabling **Create Initial Users** in the Web Panel `+ Add Module` tab automatically provisions numbered users (`<Prefix>1..<Prefix>N`) live on `wg0` and generates their `.conf` configs immediately after deployment.

## [v1.6] - 2026-12-15
### Added
- **One-Step Web Panel Install:** `install.sh` honors `BF_AUTO_SETUP=1` (`BF_WG_PORT`, `BF_WG_DNS1`, `BF_WG_DNS2`) so installing from the Panel `+ Add Module` modal deploys `wg0` immediately in one step.

### Changed
- Enlarged the Web Panel WireGuard QR code modal from `240×240px` to `up to 420×420px` with crisp SVG edges (`shape-rendering="crispEdges"`) and larger white quiet-zone padding for instant mobile scanning.
- Moved **2. Download Configs** to the `bf-wg` Main Menu (`cli.sh`) matching OpenVPN and simplified `WireGuard User Manager` to `1. Add User`, `2. Show Direct QR Code`, `3. Enable / Disable User`, `4. Delete User`.

## [v1.5] - 2026-12-15
### Added
- **Cross-Tool UDP Port-Conflict Guard (`core/ports.py`):** Blocks picking a UDP port already used by OpenVPN (when running on UDP) or any live UDP socket across `install.sh`, `cli.sh`, `core/setup_server.sh`, and Web Panel `/wireguard/api/install` (returns HTTP `409`).
- **Web Panel Parity:** Standardized all UI text to `User`, displayed port cleanly (`51820` without `/UDP`), prefilled default usernames (`User1`, `User2`, ...) with strict input validation, added all 6 DNS presets + Custom DNS (optional secondary), and added an inline **WireGuard Settings** editor on the installed view.

### Fixed
- Fixed `core/setup_server.sh` DNS2 sanitization so `"None"` (when secondary DNS is skipped) is preserved cleanly instead of being stripped to `"e"`.

## [v1.4] - 2026-12-15
### Added
- Added **2. Download Configs** to `WireGuard User Manager` (`cli.sh` + `core/share_server.py`) launching a temporary tokenized Python HTTP server with automatic UFW port cleanup, listing unique `.conf` download links for every user, and supporting single-user (`#`) or all-user (`A`) download QR codes alongside **3. Show Direct QR Code**.
- Added automated HTTP download server tests in `tests/test_wireguard_plugin.py`.

## [v1.3] - 2026-12-15
### Changed
- Unified WireGuard install and uninstall: `install.sh` guides through Port (`1–65535`) and 6 DNS presets (including Custom DNS with required primary and optional secondary), deploys `wg0` immediately, and auto-opens `bf-wg`; `uninstall.sh` removes `wg0` and CLI together while strictly preserving WARP (`wgcf`).
- Redesigned `bf-wg` (`cli.sh`) to the unified 50-char layout (`Port : 51820`), consistent `User` terminology, `User Manager` (auto-defaulting `User1`, `User2`, ..., QR code display, row-number or username selection, and `Ctrl+C` canceling only the active sub-action).
- Updated `core/setup_server.sh` and `core/peer_ops.sh` (`rebuild_peer`) to preserve existing users in `wg0.conf` and automatically regenerate all `.conf` files when WireGuard Settings (Port/DNS) change.

## [v1.2] - 2026-12-15
### Fixed
- Guarded `systemctl restart bluefalcon-panel` in `install.sh` and `uninstall.sh` with `BF_FROM_PANEL != 1` so installing or uninstalling from the Web Panel `+ Add Module` store completes cleanly with exit code `0` instead of receiving `SIGTERM` mid-script.

## [v1.1] - 2026-12-15
### Added
- Built isolated SQLite database layer (`core/db.py`) with collision-free dual-stack peer IP allocation, `wg show wg0 dump` live traffic/speed/handshake parser & SVG QR helper (`core/service.py`), and hourly expiry enforcer (`core/expiry.py`).
- Built dual-stack WireGuard server installer (`core/setup_server.sh`) with `MTU 1280`, WARP-compatible subnet NAT (`10.7.0.0/24` + `fd42:42:42:43::/64`), UFW rules, and live peer management scripts (`core/peer_ops.sh`) that strictly preserve WARP's `wgcf.conf`.
- Built standalone `install.sh`, interactive `cli.sh` (`bf-wg` with terminal QR codes and Option 6 Web Panel delegation to `bf-panel`), and `uninstall.sh` with automatic `bluefalcon-panel` reload hooks.
- Added drop-in `panel_plugin/` (`manifest.json`, `routes.py`, `templates/wireguard.html`) with Sanaie peer table, iOS pause/resume toggles, inline SVG QR modal, live per-peer speeds, and `ServerName - ClientName.conf` downloads.
- Added unit and full 4-plugin side-by-side Panel Core integration tests (`tests/test_wireguard_plugin.py`).

## [v1.0] - 2026-12-15
### Added
- Initial repository scaffold for **BlueFalcon WireGuard Server** (Part of the [BlueFalcon Server Suite](https://github.com/bluefalcon2270/bluefalcon-server-suite)).
