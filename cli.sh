#!/usr/bin/env bash
# ==============================================================================
# BlueFalcon Server WireGuard — Standalone CLI (bf-wg)
# Version: v1.2
# Install Path: /opt/bluefalcon/wireguard
# Global Shortcut: bf-wg
# ==============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
readonly SCRIPT_DIR
readonly INSTALL_DIR="/opt/bluefalcon/wireguard"
readonly PANEL_INSTALLER_URL="https://raw.githubusercontent.com/bluefalcon2270/bluefalcon-server-panel/main/install.sh"

if [[ -f "${SCRIPT_DIR}/VERSION" ]]; then
    WG_VERSION="$(tr -d '[:space:]' < "${SCRIPT_DIR}/VERSION")"
else
    WG_VERSION="v1.2"
fi
readonly WG_VERSION

readonly GREEN='\033[0;32m'
readonly RED='\033[0;31m'
readonly YELLOW='\033[1;33m'
readonly BOLD_BLUE='\033[1;34m'
readonly CYAN='\033[0;36m'
readonly DIM='\033[2m'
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
trap 'restore_tty; echo -e "\n${YELLOW}[!] Interrupted.${NC}\n"; exit 130' INT TERM

require_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        echo -e "${RED}[✖] Error: bf-wg requires root privileges. Run with sudo or as root.${NC}"
        exit 1
    fi
}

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

pause_prompt() {
    restore_tty
    echo ""
    if has_tty; then
        read -n 1 -s -r -p "Press any key to continue..." </dev/tty || true
    else
        read -n 1 -s -r -p "Press any key to continue..." || true
    fi
    echo ""
}

db_get() {
    local key="$1"
    (cd "${SCRIPT_DIR}" && python3 -m core.db get "${key}" 2>/dev/null) || echo ""
}

is_engine_installed() {
    [[ "$(db_get is_installed)" == "1" ]] && [[ -f /etc/wireguard/wg0.conf ]]
}

is_wg_up() {
    command -v ip >/dev/null 2>&1 && ip link show wg0 >/dev/null 2>&1
}

print_status_summary() {
    if is_engine_installed; then
        local port st_out
        port="$(db_get port)"
        if is_wg_up; then
            st_out="${GREEN}● Active (wg0)${NC}"
        else
            st_out="${RED}○ Stopped (wg0)${NC}"
        fi
        echo -e "  Engine Status : ${st_out}"
        echo -e "  Listen Port   : ${BOLD}UDP / ${port}${NC}"
    else
        echo -e "  Engine Status : ${YELLOW}○ Not Installed${NC}"
    fi
}

cli_install_engine() {
    echo ""
    echo -e "${BOLD_BLUE}--- Deploy Dual-Stack WireGuard Server (wg0) ---${NC}"
    local port="" dns1="" dns2=""
    read_tty "UDP Listening Port [1-65535] (default 51820): " port
    port="${port:-51820}"
    read_tty "Primary DNS (default 1.1.1.1): " dns1
    dns1="${dns1:-1.1.1.1}"
    read_tty "Secondary DNS (default 8.8.8.8): " dns2
    dns2="${dns2:-8.8.8.8}"

    echo ""
    bash "${SCRIPT_DIR}/core/setup_server.sh" "${port}" "${dns1}" "${dns2}"
    pause_prompt
}

cli_add_peer() {
    if ! is_engine_installed; then
        echo -e "\n${RED}[✖] WireGuard server is not installed yet. Run Option 1 first.${NC}"
        pause_prompt
        return
    fi
    echo ""
    local name="" exp=""
    read_tty "Peer Name (e.g. phone_1): " name
    read_tty "Expiry Days (0 = Unlimited): " exp
    exp="${exp:-0}"

    if [[ -z "${name}" ]]; then
        echo -e "${RED}[✖] Peer name is required.${NC}"
        pause_prompt
        return
    fi

    local meta sys_name ip4 ip6
    meta="$(cd "${SCRIPT_DIR}" && python3 -c "
import sys
from core.db import add_peer
p = add_peer(sys.argv[1], exp_days=int(sys.argv[2]))
print(p['system_name'], p['ip_v4'], p['ip_v6'])
" "${name}" "${exp}")" || {
        echo -e "${RED}[✖] Failed to register peer in database.${NC}"
        pause_prompt
        return
    }
    read -r sys_name ip4 ip6 <<< "${meta}"

    local out pub
    out="$(bash "${SCRIPT_DIR}/core/peer_ops.sh" add_peer "${sys_name}" "${ip4}" "${ip6}")" || {
        (cd "${SCRIPT_DIR}" && python3 -c "import sys; from core.db import delete_peer; delete_peer(sys.argv[1])" "${sys_name}") || true
        echo -e "${RED}[✖] Failed to configure WireGuard peer.${NC}"
        pause_prompt
        return
    }
    pub="$(printf '%s\n' "${out}" | awk -F= '$1=="PUBKEY"{print $2; exit}')"
    (cd "${SCRIPT_DIR}" && python3 -c "import sys; from core.db import set_peer_pub_key; set_peer_pub_key(sys.argv[1], sys.argv[2])" "${sys_name}" "${pub}")

    local conf_file="${SCRIPT_DIR}/configs/${sys_name}.conf"
    echo ""
    echo -e "${GREEN}[✔]${NC} Peer '${sys_name}' created (${ip4}, ${ip6})."
    echo -e "    Config path: ${CYAN}${conf_file}${NC}"
    if command -v qrencode >/dev/null 2>&1 && [[ -f "${conf_file}" ]]; then
        echo ""
        qrencode -t ansiutf8 < "${conf_file}"
    fi
    pause_prompt
}

cli_manage_peers() {
    if ! is_engine_installed; then
        echo -e "\n${RED}[✖] WireGuard server is not installed yet.${NC}"
        pause_prompt
        return
    fi

    while true; do
        clear
        echo -e "${BOLD_BLUE}==============================================================${NC}"
        echo -e "${BOLD_BLUE}                    WireGuard Peers                           ${NC}"
        echo -e "${BOLD_BLUE}==============================================================${NC}"
        echo ""
        (cd "${SCRIPT_DIR}" && python3 -c "
from core.db import list_peers
peers = list_peers()
if not peers:
    print('  No peers created yet.')
else:
    print(f'  {\"#\":<3} {\"Peer\":<16} {\"IPv4\":<14} {\"Status\":<10}')
    print('  ' + '-' * 50)
    for i, p in enumerate(peers, 1):
        print(f'  {i:<3} {p[\"system_name\"]:<16} {p[\"ip_v4\"]:<14} {p[\"status\"]:<10}')
")
        echo ""
        echo -e "  ${CYAN}1.${NC} Show Terminal QR Code for a Peer"
        echo -e "  ${CYAN}2.${NC} Pause / Resume a Peer"
        echo -e "  ${CYAN}3.${NC} Delete / Revoke a Peer"
        echo -e "  ${CYAN}0.${NC} Back"
        echo ""
        local sub=""
        read_tty "Select option: " sub
        case "${sub}" in
            1)
                local target=""
                read_tty "Enter peer name: " target
                local cf="${SCRIPT_DIR}/configs/${target}.conf"
                if [[ -f "${cf}" ]] && command -v qrencode >/dev/null 2>&1; then
                    echo ""
                    qrencode -t ansiutf8 < "${cf}"
                else
                    echo -e "${RED}[✖] Config not found or qrencode missing.${NC}"
                fi
                pause_prompt
                ;;
            2)
                local target=""
                read_tty "Enter peer name to toggle: " target
                if [[ -n "${target}" ]]; then
                    local res new_st pub ip4 ip6
                    res="$(cd "${SCRIPT_DIR}" && python3 -c "
import sys
from core.db import get_peer, toggle_peer_status
p = get_peer(sys.argv[1])
if not p:
    sys.exit(1)
st = toggle_peer_status(sys.argv[1])
print(st, p['pub_key'], p['ip_v4'], p['ip_v6'])
" "${target}")" || { echo -e "${RED}[✖] Peer not found.${NC}"; pause_prompt; continue; }
                    read -r new_st pub ip4 ip6 <<< "${res}"
                    if [[ "${new_st}" == "paused" ]]; then
                        bash "${SCRIPT_DIR}/core/peer_ops.sh" pause_peer "${pub}"
                    else
                        bash "${SCRIPT_DIR}/core/peer_ops.sh" resume_peer "${target}" "${pub}" "${ip4}" "${ip6}"
                    fi
                    echo -e "${GREEN}[✔]${NC} Peer '${target}' is now ${new_st}."
                fi
                pause_prompt
                ;;
            3)
                local target=""
                read_tty "Enter peer name to delete: " target
                if [[ -n "${target}" ]]; then
                    local pub
                    pub="$(cd "${SCRIPT_DIR}" && python3 -c "
import sys
from core.db import get_peer, delete_peer
p = get_peer(sys.argv[1])
if not p:
    sys.exit(1)
print(p['pub_key'])
delete_peer(sys.argv[1])
" "${target}")" || { echo -e "${RED}[✖] Peer not found.${NC}"; pause_prompt; continue; }
                    bash "${SCRIPT_DIR}/core/peer_ops.sh" delete_peer "${target}" "${pub}"
                fi
                pause_prompt
                ;;
            0|"") return ;;
            *) echo -e "\n${RED}[✖] Invalid option.${NC}"; sleep 1 ;;
        esac
    done
}

# Rule 9: Lightweight Web Panel delegation
menu_web_panel() {
    if command -v bf-panel >/dev/null 2>&1; then
        if has_tty; then
            bf-panel </dev/tty
        else
            bf-panel
        fi
        restore_tty
        return
    fi

    echo ""
    echo -e "${YELLOW}[i] The unified BlueFalcon Web Panel (bf-panel) is not installed yet.${NC}"
    local ans=""
    read_tty "Install BlueFalcon Server Panel now? [Y/n]: " ans
    case "${ans:-Y}" in
        [Nn]*) return ;;
        *)
            local tmp
            tmp="$(mktemp /tmp/bf-panel-XXXXXX.sh)"
            if curl -fsSL --max-time 20 "${PANEL_INSTALLER_URL}" -o "${tmp}"; then
                chmod +x "${tmp}"
                if has_tty; then
                    bash "${tmp}" </dev/tty
                else
                    bash "${tmp}"
                fi
                rm -f "${tmp}"
                restore_tty
            else
                rm -f "${tmp}"
                echo -e "${RED}[✖] Failed to download Web Panel installer.${NC}"
                pause_prompt
            fi
            ;;
    esac
}

show_help() {
    echo "BlueFalcon Server WireGuard CLI (${WG_VERSION})"
    echo ""
    echo "Usage: bf-wg [command]"
    echo ""
    echo "Commands:"
    echo "  (no args)   Open interactive WireGuard management menu"
    echo "  status      Show WireGuard engine status & port"
    echo "  version     Show installed version"
    echo "  help        Show this help message"
}

show_main_menu() {
    clear
    echo -e "${BOLD_BLUE}==============================================================${NC}"
    echo -e "${BOLD_BLUE}        🦅 BlueFalcon Server WireGuard (${WG_VERSION})          ${NC}"
    echo -e "${BOLD_BLUE}==============================================================${NC}"
    echo ""
    print_status_summary
    echo ""
    echo -e "  ${DIM}--------------------------------------------------------------${NC}"
    echo -e "  ${CYAN}1.${NC} Install / Reconfigure WireGuard Server (wg0)"
    echo -e "  ${CYAN}2.${NC} Add Peer (with QR Code)"
    echo -e "  ${CYAN}3.${NC} Manage Peers (List / QR / Pause / Delete)"
    echo -e "  ${CYAN}4.${NC} Restart WireGuard Service"
    echo -e "  ${CYAN}5.${NC} Remove WireGuard Server Engine"
    echo -e "  ${DIM}--------------------------------------------------------------${NC}"
    echo -e "  ${CYAN}6.${NC} Web Panel (${CYAN}bf-panel${NC})"
    echo -e "  ${CYAN}7.${NC} Update Server WireGuard"
    echo -e "  ${CYAN}8.${NC} Uninstall Server WireGuard"
    echo -e "  ${CYAN}0.${NC} Exit"
    echo ""
}

main() {
    case "${1:-}" in
        version|-v|--version)
            echo "BlueFalcon Server WireGuard ${WG_VERSION}"
            exit 0
            ;;
        help|-h|--help)
            show_help
            exit 0
            ;;
        status)
            echo ""
            echo -e "${BOLD_BLUE}BlueFalcon Server WireGuard (${WG_VERSION}) — Status${NC}"
            echo ""
            print_status_summary
            echo ""
            exit 0
            ;;
        "") ;;
        *)
            echo -e "${RED}[✖] Unknown command: $1${NC}"
            show_help
            exit 1
            ;;
    esac

    require_root

    while true; do
        show_main_menu
        local choice=""
        read_tty "Select option [0-8]: " choice
        case "${choice}" in
            1) cli_install_engine ;;
            2) cli_add_peer ;;
            3) cli_manage_peers ;;
            4)
                systemctl restart wg-quick@wg0 2>/dev/null || true
                echo -e "\n${GREEN}[✔]${NC} WireGuard service restarted."
                pause_prompt
                ;;
            5)
                local c=""
                read_tty "Remove WireGuard server (wg0) and all peer configs? [y/N]: " c
                case "${c}" in
                    [Yy]|[Yy][Ee][Ss]) bash "${SCRIPT_DIR}/core/peer_ops.sh" purge_engine ;;
                    *) echo -e "${CYAN}[i]${NC} Cancelled." ;;
                esac
                pause_prompt
                ;;
            6) menu_web_panel ;;
            7)
                echo ""
                BF_NO_LAUNCH=1 BF_NON_INTERACTIVE=1 bash "${INSTALL_DIR}/install.sh"
                pause_prompt
                ;;
            8)
                if [[ -x "${INSTALL_DIR}/uninstall.sh" ]]; then
                    if has_tty; then
                        bash "${INSTALL_DIR}/uninstall.sh" </dev/tty
                    else
                        bash "${INSTALL_DIR}/uninstall.sh"
                    fi
                    [[ ! -d "${INSTALL_DIR}" ]] && exit 0
                else
                    echo -e "${RED}[✖] Uninstaller not found.${NC}"
                    pause_prompt
                fi
                ;;
            0)
                echo -e "\n${GREEN}[✔]${NC} Exiting bf-wg.\n"
                exit 0
                ;;
            *)
                echo -e "\n${RED}[✖] Invalid option.${NC}"
                sleep 1
                ;;
        esac
    done
}

main "$@"
