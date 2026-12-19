<div align="center">

# 🦅 BlueFalcon WireGuard Server

**Dedicated dual-stack WireGuard server installer, CLI manager, QR generator, and drop-in Web Panel plugin for Linux VPS. Part of BlueFalcon Server Suite.**

![Platform](https://img.shields.io/badge/Platform-Linux-FCC624?style=flat-square&logo=linux&logoColor=black)
![Version](https://img.shields.io/badge/Version-v1.25-007AFF?style=flat-square)
[![Suite](https://img.shields.io/badge/Part%20of-BlueFalcon%20Server%20Suite-0ea5e9?style=flat-square)](https://github.com/bluefalcon2270/bluefalcon-server-suite)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg?style=flat-square)](LICENSE)

</div>

<br>

## 📖 About
Dedicated dual-stack WireGuard (`wg0`) server deployment and peer management suite featuring IPv4 (`10.7.0.0/24`) + IPv6 ULA (`fd42:42:42:43::/64`) tunneling, `MTU 1280` & subnet-based WARP-compatible NAT, instant mobile QR codes (terminal ANSI + Web Panel SVG modal), live pause/resume without interface restart, automatic hourly expiry enforcement, isolated SQLite storage (`data/wireguard.db`), and a drop-in Web Panel plugin.

> Part of the **[BlueFalcon Server Suite](https://github.com/bluefalcon2270/bluefalcon-server-suite)** ecosystem. Installs cleanly under `/opt/bluefalcon/wireguard` with global command `bf-wg`, and automatically registers its **WireGuard** tab in **[BlueFalcon Server Suite Web Panel](https://github.com/bluefalcon2270/bluefalcon-server-suite)** when installed.

## 🚀 Quick Install
```bash
bash <(curl -Ls https://raw.githubusercontent.com/bluefalcon2270/bluefalcon-wireguard-server/main/install.sh)
```

### CLI Commands (`bf-wg`)
```bash
bf-wg          # Open interactive WireGuard management menu
bf-wg status   # Print WireGuard wg0 status & UDP listening port
bf-wg version  # Print installed version
bf-wg help     # Show usage help
```

## ✨ Features
- **Dual-Stack & WARP-Compatible NAT:** IPv4 (`10.7.0.1/24`) + IPv6 ULA (`fd42:42:42:43::1/64`), `MTU = 1280`, subnet-based MASQUERADE (bridges seamlessly through `wgcf` when WARP is enabled), `rp_filter=2`, and `accept_ra=2`.
- **Isolated Database (`data/wireguard.db`):** Collision-free peer IP allocation (`10.7.0.2..254`) completely isolated from Panel Core and other modules; engine purge never touches WARP's `wgcf.conf`.
- **Instant QR Codes & Live Controls:** Terminal ANSI QR codes in `bf-wg`, inline SVG QR modal in the Web Panel, `ServerName - ClientName.conf` downloads, live `wg set` pause/resume, and real-time `wg show wg0 dump` speed & handshake monitoring.
- **Unified Web Panel Plugin (`panel_plugin/`):** Automatically adds the Sanaie-styled **WireGuard** tab to `BlueFalcon Server Suite Web Panel`, plus **Option 6: Web Panel** in `bf-wg`.

## 💻 Supported Systems
| Operating System | Compatibility |
| :--- | :---: |
| **Ubuntu 22.04 / 24.04 LTS** | ✅ |
| **Debian 11 / 12 / 13** | ✅ |

---
<div align="center">
<i>Created by BlueFalcon</i>
</div>
