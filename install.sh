#!/usr/bin/env bash
# ==============================================================================
# BlueFalcon WireGuard Server — Unified Installer
# Version: v1.20
# Install Path: /opt/bluefalcon/wireguard
# Global Shortcut: bf-wg
# ==============================================================================

set -uo pipefail

readonly WG_REPO="https://github.com/bluefalcon2270/bluefalcon-wireguard-server.git"
readonly WG_VERSION_URL="https://raw.githubusercontent.com/bluefalcon2270/bluefalcon-wireguard-server/main/VERSION"
readonly INSTALL_DIR="/opt/bluefalcon/wireguard"
readonly BIN_CMD="/usr/local/bin/bf-wg"
readonly PANEL_SERVICE="bluefalcon-panel"
readonly FALLBACK_VERSION="v1.20"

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
trap 'restore_tty; echo -e "\n${YELLOW}[!] Cancelled.${NC}"; exit 130' INT TERM

if [[ "${EUID}" -ne 0 ]]; then
    echo -e "${RED}[✖] This installer must be run as root (use sudo or log in as root).${NC}"
    exit 1
fi

read_tty() {
    local prompt="$1"
    local __var="$2"
    local input=""
    if has_tty; then
        read -rp "${prompt}" input </dev/tty || true
    else
        read -rp "${prompt}" input || true
    fi
    printf -v "${__var}" '%s' "${input}"
}

fetch_latest_version() {
    local remote=""
    if command -v curl >/dev/null 2>&1; then
        remote="$(curl -fsSL --max-time 6 "${WG_VERSION_URL}" 2>/dev/null | tr -d '[:space:]' || true)"
    fi
    echo "${remote:-${FALLBACK_VERSION}}"
}

get_local_version() {
    if [[ -f "${INSTALL_DIR}/VERSION" ]]; then
        tr -d '[:space:]' < "${INSTALL_DIR}/VERSION"
    else
        echo ""
    fi
}

is_valid_ipv4() {
    local ip="$1"
    [[ "${ip}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
    local IFS='.'
    local -a octs=()
    read -ra octs <<< "${ip}"
    local o
    for o in "${octs[@]}"; do
        (( o >= 0 && o <= 255 )) || return 1
    done
    return 0
}

check_wg_port_conflict() {
    local port="$1"
    if [[ -f /opt/bluefalcon/openvpn/data/openvpn.db ]] && command -v python3 >/dev/null 2>&1; then
        local ovpn_match
        ovpn_match="$(python3 -c "import sqlite3,sys; c=sqlite3.connect('/opt/bluefalcon/openvpn/data/openvpn.db'); r=c.execute('SELECT protocol,port,is_installed FROM settings WHERE id=1').fetchone(); print('1' if (r and r[2]==1 and str(r[0]).lower()=='udp' and str(r[1])==sys.argv[1]) else '0')" "${port}" 2>/dev/null || echo '0')"
        if [[ "${ovpn_match}" == "1" ]]; then
            echo "Port ${port}/udp is already in use by BlueFalcon OpenVPN Server."
            return 1
        fi
    fi
    if [[ -f /etc/x-ui/x-ui.db ]] && command -v python3 >/dev/null 2>&1; then
        local xui_u
        xui_u="$(python3 -c "import sqlite3,sys; c=sqlite3.connect('/etc/x-ui/x-ui.db'); i=c.execute('SELECT remark FROM inbounds WHERE enable=1 AND port=?',(int(sys.argv[1]),)).fetchone(); print('1' if i else '0')" "${port}" 2>/dev/null || echo '0')"
        if [[ "${xui_u}" == "1" ]]; then
            echo "Port ${port}/udp is already in use by 3X-UI (Xray Server)."
            return 1
        fi
    fi
    if command -v ss >/dev/null 2>&1 && ss -ulnH 2>/dev/null | awk '{print $4}' | grep -qE ":${port}$"; then
        echo "Port ${port}/udp is already in use by another running service."
        return 1
    fi
    return 0
}

check_os() {
    if [[ ! -f /etc/os-release ]]; then
        echo -e "${RED}[✖] Cannot detect OS (/etc/os-release missing).${NC}"
        exit 1
    fi
    # shellcheck disable=SC1091
    . /etc/os-release
    if [[ "${ID:-}" == "ubuntu" && ("${VERSION_ID:-}" == "22.04" || "${VERSION_ID:-}" == "24.04") ]] || \
       [[ "${ID:-}" == "debian" && ("${VERSION_ID:-}" == "11" || "${VERSION_ID:-}" == "12" || "${VERSION_ID:-}" == "13") ]]; then
        echo -e "${GREEN}[✔]${NC} ${PRETTY_NAME:-${ID} ${VERSION_ID}}"
    else
        echo -e "${YELLOW}[!] Officially supported: Ubuntu 22.04/24.04 & Debian 11/12/13. Continuing...${NC}"
    fi
}

install_deps() {
    local missing=()
    command -v git >/dev/null 2>&1 || missing+=("git")
    command -v curl >/dev/null 2>&1 || missing+=("curl")
    command -v python3 >/dev/null 2>&1 || missing+=("python3")
    if (( ${#missing[@]} > 0 )); then
        echo -e "${CYAN}[*]${NC} Installing dependencies (${missing[*]})..."
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -y
        apt-get install -y "${missing[@]}"
    else
        echo -e "${GREEN}[✔]${NC} Core dependencies ready (git, curl, python3)."
    fi
}

sync_repo() {
    mkdir -p /opt/bluefalcon
    if [[ -d "${INSTALL_DIR}/.git" ]]; then
        echo -e "${CYAN}[*]${NC} Updating ${INSTALL_DIR}..."
        git -C "${INSTALL_DIR}" remote set-url origin "${WG_REPO}" 2>/dev/null || true
        git -C "${INSTALL_DIR}" fetch --all --prune
        git -C "${INSTALL_DIR}" reset --hard origin/main
    else
        [[ -d "${INSTALL_DIR}" ]] && rm -rf "${INSTALL_DIR}"
        echo -e "${CYAN}[*]${NC} Installing to ${INSTALL_DIR}..."
        git clone "${WG_REPO}" "${INSTALL_DIR}"
    fi
    mkdir -p "${INSTALL_DIR}/data" "${INSTALL_DIR}/configs" "${INSTALL_DIR}/keys"
}

configure_shortcuts_and_panel() {
    chmod +x "${INSTALL_DIR}/install.sh" "${INSTALL_DIR}/cli.sh" "${INSTALL_DIR}/uninstall.sh" \
        "${INSTALL_DIR}/core/setup_server.sh" "${INSTALL_DIR}/core/peer_ops.sh"
    ln -sf "${INSTALL_DIR}/cli.sh" "${BIN_CMD}"

    (cd "${INSTALL_DIR}" && python3 -m core.db get is_installed >/dev/null 2>&1) || true

    # Upgrade existing wg0.conf in-place with FwMark = 51820 for WARP coexistence
    if [[ -f /etc/wireguard/wg0.conf ]] && ! grep -qiE '^\s*FwMark\s*=' /etc/wireguard/wg0.conf; then
        sed -i '/^\[Interface\]/a FwMark = 51820' /etc/wireguard/wg0.conf 2>/dev/null || true
        wg set wg0 fwmark 51820 2>/dev/null || true
    fi

    # Rule 9: Reload unified Web Panel when installed from CLI (Panel Core handles its own reload when BF_FROM_PANEL=1)
    if [[ "${BF_FROM_PANEL:-0}" != "1" ]] && command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet "${PANEL_SERVICE}" 2>/dev/null; then
        echo -e "${CYAN}[*]${NC} Active BlueFalcon Web Panel detected — reloading to mount WireGuard tab..."
        systemctl restart "${PANEL_SERVICE}" 2>/dev/null || true
    fi
}

launch_cli() {
    if [[ "${BF_NO_LAUNCH:-0}" == "1" || "${BF_NON_INTERACTIVE:-0}" == "1" ]]; then
        return 0
    fi
    if has_tty; then
        exec "${BIN_CMD}" </dev/tty
    fi
}

collect_wg_config() {
    local ver="$1"

    # Step 1: Port (1-65535)
    clear
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo -e "${BOLD_BLUE}       🦅 BlueFalcon WireGuard Server (${ver})       ${NC}"
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo ""
    local def_port=""
    def_port="$(python3 -c "import secrets; p=10000+secrets.randbelow(50001); print(p+100 if 51820<=p<=51830 else p)" 2>/dev/null || echo 45678)"
    local port_in="" port_err=""
    while true; do
        read_tty "Enter WireGuard Port (1-65535) [default: ${def_port}]: " port_in
        port_in="${port_in:-${def_port}}"
        if [[ "${port_in}" =~ ^[0-9]+$ ]] && (( port_in >= 1 && port_in <= 65535 )); then
            if ! port_err="$(check_wg_port_conflict "${port_in}")"; then
                echo -e "${RED}[✖] ${port_err} Choose another port.${NC}"
                continue
            fi
            CFG_PORT="${port_in}"
            break
        fi
        echo -e "${RED}[✖] Invalid port. Must be between 1 and 65535.${NC}"
    done

    # Step 2: DNS
    clear
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo -e "${BOLD_BLUE}       🦅 BlueFalcon WireGuard Server (${ver})       ${NC}"
    echo -e "${BOLD_BLUE}==================================================${NC}"
    echo ""
    echo -e "  ${CYAN}1.${NC} Cloudflare  (1.1.1.1 / 1.0.0.1)"
    echo -e "  ${CYAN}2.${NC} Google      (8.8.8.8 / 8.8.4.4)"
    echo -e "  ${CYAN}3.${NC} Quad9       (9.9.9.9 / 149.112.112.112)"
    echo -e "  ${CYAN}4.${NC} OpenDNS     (208.67.222.222 / 208.67.220.220)"
    echo -e "  ${CYAN}5.${NC} AdGuard     (94.140.14.14 / 94.140.15.15)"
    echo -e "  ${CYAN}6.${NC} Custom DNS"
    echo ""
    local d_choice=""
    while true; do
        read_tty "Select DNS [default: 1]: " d_choice
        case "${d_choice:-1}" in
            1) CFG_DNS1="1.1.1.1"; CFG_DNS2="1.0.0.1"; break ;;
            2) CFG_DNS1="8.8.8.8"; CFG_DNS2="8.8.4.4"; break ;;
            3) CFG_DNS1="9.9.9.9"; CFG_DNS2="149.112.112.112"; break ;;
            4) CFG_DNS1="208.67.222.222"; CFG_DNS2="208.67.220.220"; break ;;
            5) CFG_DNS1="94.140.14.14"; CFG_DNS2="94.140.15.15"; break ;;
            6)
                echo ""
                local c1="" c2=""
                while true; do
                    read_tty "Enter Primary DNS IP: " c1
                    if is_valid_ipv4 "${c1}"; then
                        CFG_DNS1="${c1}"
                        break
                    fi
                    echo -e "${RED}[✖] Invalid IPv4 address.${NC}"
                done
                while true; do
                    read_tty "Enter Secondary DNS IP [Enter to skip]: " c2
                    if [[ -z "${c2}" ]]; then
                        CFG_DNS2="None"
                        break
                    elif is_valid_ipv4 "${c2}"; then
                        CFG_DNS2="${c2}"
                        break
                    fi
                    echo -e "${RED}[✖] Invalid IPv4 address (or press Enter to skip).${NC}"
                done
                break
                ;;
            *) echo -e "${RED}[✖] Invalid option. Choose 1–6.${NC}" ;;
        esac
    done
}

main() {
    local latest_ver local_ver is_installed=0
    CFG_PORT="" CFG_DNS1="" CFG_DNS2=""
    latest_ver="$(fetch_latest_version)"
    local_ver="$(get_local_version)"
    if [[ -d "${INSTALL_DIR}/.git" && -x "${INSTALL_DIR}/cli.sh" ]]; then
        is_installed=1
    fi

    # Non-interactive path (Web Panel + Store / Update Components)
    if [[ "${BF_NON_INTERACTIVE:-0}" == "1" ]] || ! has_tty; then
        check_os
        install_deps
        sync_repo
        configure_shortcuts_and_panel
        if [[ "${is_installed}" -eq 1 ]] && command -v crontab >/dev/null 2>&1; then
            (crontab -l 2>/dev/null | grep -v "bluefalcon/wireguard" || true; \
             echo "* * * * * cd ${INSTALL_DIR} && python3 -m core.expiry >/dev/null 2>&1") | crontab - || true
        fi
        if [[ "${BF_AUTO_SETUP:-0}" == "1" ]]; then
            echo ""
            bash "${INSTALL_DIR}/core/setup_server.sh" \
                "${BF_WG_PORT:-51820}" \
                "${BF_WG_DNS1:-1.1.1.1}" \
                "${BF_WG_DNS2:-1.0.0.1}" || return $?

            if [[ "${BF_BULK_USERS:-0}" == "1" ]]; then
                local b_prefix="${BF_BULK_PREFIX:-User}"
                local b_days="${BF_BULK_DAYS:-30}"
                local b_count="${BF_BULK_COUNT:-5}"
                local b_gb="${BF_BULK_DATA_GB:-0}"
                echo ""
                echo -e "${CYAN}[*]${NC} Creating ${b_count} initial WireGuard user(s) (${b_prefix}1..${b_prefix}${b_count}, ${b_days}d, ${b_gb} GB)..."
                local i uname meta sys_name ip4 ip6 out pub
                for (( i = 1; i <= b_count; i++ )); do
                    uname="${b_prefix}${i}"
                    meta="$(cd "${INSTALL_DIR}" && python3 -c "
import sys
from core.db import add_peer, get_peer
u, d, g = sys.argv[1], int(sys.argv[2]), float(sys.argv[3])
if get_peer(u):
    print('exists')
else:
    p = add_peer(u, exp_days=d, data_limit_gb=g)
    print(p['system_name'], p['ip_v4'], p['ip_v6'])
" "${uname}" "${b_days}" "${b_gb}")" || continue
                    if [[ "${meta}" == "exists" ]]; then
                        echo -e "  ${YELLOW}[!]${NC} Skipped '${uname}' (already exists)."
                    else
                        read -r sys_name ip4 ip6 <<< "${meta}"
                        if out="$(bash "${INSTALL_DIR}/core/peer_ops.sh" add_peer "${sys_name}" "${ip4}" "${ip6}")"; then
                            pub="$(printf '%s\n' "${out}" | awk -F= '$1=="PUBKEY"{print $2; exit}')"
                            (cd "${INSTALL_DIR}" && python3 -c "import sys; from core.db import set_peer_pub_key; set_peer_pub_key(sys.argv[1], sys.argv[2])" "${sys_name}" "${pub}") || true
                            echo -e "  ${GREEN}[✔]${NC} Created user '${sys_name}' (${ip4})."
                        else
                            (cd "${INSTALL_DIR}" && python3 -c "import sys; from core.db import delete_peer; delete_peer(sys.argv[1])" "${sys_name}") || true
                            echo -e "  ${RED}[✖]${NC} Failed to provision '${sys_name}'."
                        fi
                    fi
                done
            fi
        fi
        echo -e "${GREEN}[✔]${NC} BlueFalcon WireGuard Server ($(get_local_version)) ready. Command: ${CYAN}bf-wg${NC}"
        return 0
    fi

    if [[ "${is_installed}" -eq 1 ]]; then
        # Case 1C: Already on latest version -> open Main Menu directly
        if [[ -n "${local_ver}" && "${local_ver}" == "${latest_ver}" ]]; then
            configure_shortcuts_and_panel
            launch_cli
            return 0
        fi

        # Case 1B: Newer version available
        clear
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo -e "${BOLD_BLUE}       🦅 BlueFalcon WireGuard Server (${local_ver:-unknown})       ${NC}"
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo ""
        echo -e "  Status          : ${GREEN}Already installed${NC}"
        echo -e "  Current Version : ${BOLD}${local_ver:-unknown}${NC}"
        echo -e "  Latest Version  : ${CYAN}${BOLD}${latest_ver}${NC}"
        echo ""

        local upd=""
        read_tty "Update BlueFalcon WireGuard Server to ${latest_ver}? [Y/n]: " upd
        case "${upd:-Y}" in
            [Nn]*)
                launch_cli
                return 0
                ;;
        esac
    else
        # Case 1A: Fresh unified install (CLI + WireGuard wg0)
        clear
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo -e "${BOLD_BLUE}       🦅 BlueFalcon WireGuard Server (${latest_ver})       ${NC}"
        echo -e "${BOLD_BLUE}==================================================${NC}"
        echo ""
        echo -e "  Dual-Stack WireGuard Server & User Manager"
        echo -e "  Command : ${CYAN}bf-wg${NC}"
        echo -e "  Path    : ${INSTALL_DIR}"
        echo ""

        local ans=""
        read_tty "Install BlueFalcon WireGuard Server (${latest_ver})? [Y/n]: " ans
        case "${ans:-Y}" in
            [Nn]*)
                echo -e "\nCancelled."
                exit 0
                ;;
        esac

        collect_wg_config "${latest_ver}"
    fi

    echo ""
    check_os
    install_deps
    sync_repo
    configure_shortcuts_and_panel

    # Fresh interactive install deploys wg0 immediately
    if [[ "${is_installed}" -eq 0 && -n "${CFG_PORT}" ]]; then
        echo ""
        bash "${INSTALL_DIR}/core/setup_server.sh" "${CFG_PORT}" "${CFG_DNS1}" "${CFG_DNS2}" || true
    fi

    echo -e "\n${GREEN}[✔]${NC} BlueFalcon WireGuard Server ($(get_local_version)) ready! Use '${CYAN}bf-wg${NC}' anytime."
    sleep 1
    launch_cli
}

main "$@"
