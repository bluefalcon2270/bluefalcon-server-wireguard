#!/usr/bin/env bash
# ==============================================================================
# BlueFalcon Server WireGuard — Uninstaller
# Version: v1.2
# ==============================================================================

set -uo pipefail

readonly INSTALL_DIR="/opt/bluefalcon/wireguard"
readonly BIN_CMD="/usr/local/bin/bf-wg"
readonly PANEL_SERVICE="bluefalcon-panel"

readonly GREEN='\033[0;32m'
readonly RED='\033[0;31m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

has_tty() {
    ( exec 3<>/dev/tty ) 2>/dev/null
}

restore_tty() {
    tput cnorm 2>/dev/null || true
    { stty sane </dev/tty; } 2>/dev/null || true
}
trap restore_tty EXIT

if [[ "${EUID}" -ne 0 ]]; then
    echo -e "${RED}[✖] Uninstaller must be run as root.${NC}"
    exit 1
fi

PURGE_ENGINE=0
if [[ "${BF_NON_INTERACTIVE:-0}" != "1" ]] && has_tty; then
    echo ""
    echo -e "${YELLOW}[!] WARNING: This will uninstall BlueFalcon Server WireGuard (${INSTALL_DIR}).${NC}"
    ans=""
    read -rp "Uninstall BlueFalcon Server WireGuard? [y/N]: " ans </dev/tty || true
    case "${ans}" in
        [Yy]|[Yy][Ee][Ss]) ;;
        *)
            echo -e "${CYAN}[i]${NC} Uninstall cancelled."
            exit 0
            ;;
    esac
    if [[ -f /etc/wireguard/wg0.conf ]]; then
        p_ans=""
        read -rp "Also stop & remove WireGuard wg0 and all peer configs? (WARP wgcf is preserved) [y/N]: " p_ans </dev/tty || true
        case "${p_ans}" in
            [Yy]|[Yy][Ee][Ss]) PURGE_ENGINE=1 ;;
        esac
    fi
else
    [[ -f /etc/wireguard/wg0.conf ]] && PURGE_ENGINE=1
fi

if [[ "${PURGE_ENGINE}" -eq 1 && -x "${INSTALL_DIR}/core/peer_ops.sh" ]]; then
    bash "${INSTALL_DIR}/core/peer_ops.sh" purge_engine || true
fi

rm -f "${BIN_CMD}"
rm -rf "${INSTALL_DIR}"

if [[ "${BF_FROM_PANEL:-0}" != "1" ]] && command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet "${PANEL_SERVICE}" 2>/dev/null; then
    systemctl restart "${PANEL_SERVICE}" 2>/dev/null || true
fi

echo -e "${GREEN}[✔] BlueFalcon Server WireGuard uninstalled cleanly.${NC}"
