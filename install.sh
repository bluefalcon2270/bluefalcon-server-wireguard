#!/usr/bin/env bash
# ==============================================================================
# BlueFalcon Server WireGuard — Installer
# Version: v1.2
# Install Path: /opt/bluefalcon/wireguard
# Global Shortcut: bf-wg
# ==============================================================================

set -uo pipefail

readonly WG_REPO="https://github.com/bluefalcon2270/bluefalcon-server-wireguard.git"
readonly INSTALL_DIR="/opt/bluefalcon/wireguard"
readonly BIN_CMD="/usr/local/bin/bf-wg"
readonly PANEL_SERVICE="bluefalcon-panel"
readonly FALLBACK_VERSION="v1.2"

readonly GREEN='\033[0;32m'
readonly RED='\033[0;31m'
readonly YELLOW='\033[1;33m'
readonly BOLD_BLUE='\033[1;34m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m'

has_tty() {
    ( exec 3<>/dev/tty ) 2>/dev/null
}

restore_tty() {
    tput cnorm 2>/dev/null || true
    { stty sane </dev/tty; } 2>/dev/null || true
}
trap restore_tty EXIT
trap 'restore_tty; echo -e "\n${YELLOW}[!] Installation cancelled.${NC}"; exit 130' INT TERM

if [[ "${EUID}" -ne 0 ]]; then
    echo -e "${RED}[✖] This installer must be run as root (use sudo or log in as root).${NC}"
    exit 1
fi

check_os() {
    if [[ ! -f /etc/os-release ]]; then
        echo -e "${RED}[✖] Cannot detect OS (/etc/os-release missing).${NC}"
        exit 1
    fi
    # shellcheck disable=SC1091
    . /etc/os-release
    if [[ "${ID:-}" == "ubuntu" && ("${VERSION_ID:-}" == "22.04" || "${VERSION_ID:-}" == "24.04") ]] || \
       [[ "${ID:-}" == "debian" && ("${VERSION_ID:-}" == "11" || "${VERSION_ID:-}" == "12" || "${VERSION_ID:-}" == "13") ]]; then
        echo -e "${GREEN}[✔]${NC} Detected supported OS: ${BOLD}${PRETTY_NAME:-${ID} ${VERSION_ID}}${NC}"
    else
        echo -e "${YELLOW}[!] Warning: Officially supported systems are Ubuntu 22.04/24.04 and Debian 11/12/13.${NC}"
        echo -e "${YELLOW}    Detected: ${PRETTY_NAME:-Unknown}. Continuing anyway...${NC}"
    fi
}

install_deps() {
    local missing=()
    command -v git >/dev/null 2>&1 || missing+=("git")
    command -v curl >/dev/null 2>&1 || missing+=("curl")
    command -v python3 >/dev/null 2>&1 || missing+=("python3")
    if (( ${#missing[@]} > 0 )); then
        echo -e "${CYAN}[*]${NC} Installing required packages (${missing[*]})..."
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -y
        apt-get install -y "${missing[@]}"
    else
        echo -e "${GREEN}[✔]${NC} Core dependencies (git, curl, python3) already installed."
    fi
}

sync_repo() {
    mkdir -p /opt/bluefalcon
    if [[ -d "${INSTALL_DIR}/.git" ]]; then
        echo -e "${CYAN}[*]${NC} Existing BlueFalcon Server WireGuard detected at ${INSTALL_DIR}. Updating..."
        git -C "${INSTALL_DIR}" fetch --all --prune
        git -C "${INSTALL_DIR}" reset --hard origin/main
    else
        if [[ -d "${INSTALL_DIR}" ]]; then
            rm -rf "${INSTALL_DIR}"
        fi
        echo -e "${CYAN}[*]${NC} Cloning BlueFalcon Server WireGuard into ${INSTALL_DIR}..."
        git clone "${WG_REPO}" "${INSTALL_DIR}"
    fi
    mkdir -p "${INSTALL_DIR}/data" "${INSTALL_DIR}/configs" "${INSTALL_DIR}/keys"
}

configure_shortcuts_and_panel() {
    chmod +x "${INSTALL_DIR}/install.sh" "${INSTALL_DIR}/cli.sh" "${INSTALL_DIR}/uninstall.sh" \
        "${INSTALL_DIR}/core/setup_server.sh" "${INSTALL_DIR}/core/peer_ops.sh"
    ln -sf "${INSTALL_DIR}/cli.sh" "${BIN_CMD}"

    (cd "${INSTALL_DIR}" && python3 -m core.db get is_installed >/dev/null 2>&1) || true

    # Rule 9: Reload unified Web Panel when installed from CLI (Panel Core handles its own reload when BF_FROM_PANEL=1)
    if [[ "${BF_FROM_PANEL:-0}" != "1" ]] && command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet "${PANEL_SERVICE}" 2>/dev/null; then
        echo -e "${CYAN}[*]${NC} Active BlueFalcon Web Panel detected — reloading to mount WireGuard tab..."
        systemctl restart "${PANEL_SERVICE}" 2>/dev/null || true
    fi
}

main() {
    echo ""
    echo -e "${BOLD_BLUE}========================================================${NC}"
    echo -e "${BOLD_BLUE}     🦅 BlueFalcon Server WireGuard — Installer         ${NC}"
    echo -e "${BOLD_BLUE}========================================================${NC}"
    echo ""

    check_os
    install_deps
    sync_repo
    configure_shortcuts_and_panel

    local ver="${FALLBACK_VERSION}"
    [[ -f "${INSTALL_DIR}/VERSION" ]] && ver="$(tr -d '[:space:]' < "${INSTALL_DIR}/VERSION")"

    echo ""
    echo -e "${GREEN}========================================================${NC}"
    echo -e "${GREEN}  ✔ BlueFalcon Server WireGuard (${ver}) installed!${NC}"
    echo -e "${GREEN}========================================================${NC}"
    echo -e "  Install path   : ${BOLD}${INSTALL_DIR}${NC}"
    echo -e "  Global command : ${BOLD}${CYAN}bf-wg${NC}"
    echo ""

    if [[ "${BF_NO_LAUNCH:-0}" == "1" || "${BF_NON_INTERACTIVE:-0}" == "1" ]]; then
        return 0
    fi

    if has_tty; then
        local ans=""
        read -rp "Launch BlueFalcon Server WireGuard now? [Y/n]: " ans </dev/tty || true
        case "${ans:-Y}" in
            [Nn]*) echo -e "\nRun ${BOLD}${CYAN}bf-wg${NC} anytime.\n" ;;
            *) exec "${BIN_CMD}" </dev/tty ;;
        esac
    fi
}

main "$@"
