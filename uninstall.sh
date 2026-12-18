#!/usr/bin/env bash
# ==============================================================================
# BlueFalcon WireGuard Server — Unified Uninstaller
# Version: v1.22
# Removes WireGuard (wg0), user configs, /opt/bluefalcon/wireguard & bf-wg
# while strictly preserving WARP (wgcf).
# ==============================================================================

set -uo pipefail

readonly INSTALL_DIR="/opt/bluefalcon/wireguard"
readonly BIN_CMD="/usr/local/bin/bf-wg"
readonly PANEL_SERVICE="bluefalcon-panel"

readonly GREEN='\033[0;32m'
readonly RED='\033[0;31m'
readonly BOLD_BLUE='\033[1;34m'
readonly NC='\033[0m'

WG_VERSION="v1.22"
[[ -f "${INSTALL_DIR}/VERSION" ]] && WG_VERSION="$(tr -d '[:space:]' < "${INSTALL_DIR}/VERSION")"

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

if [[ "${BF_NON_INTERACTIVE:-0}" != "1" ]] && has_tty; then
    clear
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo -e "${BOLD_BLUE}        Uninstall WireGuard Server (${WG_VERSION})        ${NC}"
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo ""
    echo -e "  Removes : WireGuard (wg0), user configs,"
    echo -e "            ${INSTALL_DIR} & bf-wg"
    echo -e "  Keeps   : WARP (wgcf) & all other BlueFalcon tools"
    echo ""
    ans=""
    read -rp "Uninstall BlueFalcon WireGuard Server? [y/N]: " ans </dev/tty || true
    case "${ans}" in
        [Yy]|[Yy][Ee][Ss]) ;;
        *) exit 0 ;;
    esac
fi

if [[ -x "${INSTALL_DIR}/core/peer_ops.sh" ]]; then
    bash "${INSTALL_DIR}/core/peer_ops.sh" purge_engine || true
fi

rm -f "${BIN_CMD}"
rm -rf "${INSTALL_DIR}"

if [[ "${BF_FROM_PANEL:-0}" != "1" ]] && command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet "${PANEL_SERVICE}" 2>/dev/null; then
    systemctl restart "${PANEL_SERVICE}" 2>/dev/null || true
fi

echo -e "\n${GREEN}[✔] BlueFalcon WireGuard Server uninstalled.${NC}\n"
