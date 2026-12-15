# Changelog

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
- Initial repository scaffold for **BlueFalcon Server WireGuard** (Part of the [BlueFalcon Server Suite](https://github.com/bluefalcon2270/bluefalcon-server-suite)).
