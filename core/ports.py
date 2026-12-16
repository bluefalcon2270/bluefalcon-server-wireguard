"""Cross-tool UDP port conflict detection for BlueFalcon Server WireGuard."""

from __future__ import annotations

import shutil
import sqlite3
import subprocess
import sys
from pathlib import Path


def _read_sqlite_single(db_path: Path, query: str) -> tuple | None:
    if not db_path.is_file():
        return None
    try:
        conn = sqlite3.connect(str(db_path), timeout=2.0)
        row = conn.execute(query).fetchone()
        conn.close()
        return row
    except Exception:  # noqa: BLE001
        return None


def _is_listening_udp(port: int) -> bool:
    if not shutil.which("ss"):
        return False
    try:
        res = subprocess.run(
            ["ss", "-ulnH"], capture_output=True, text=True, timeout=2, check=False
        )
        for line in (res.stdout or "").splitlines():
            parts = line.split()
            if len(parts) < 4:
                continue
            if parts[3].endswith(f":{port}"):
                return True
    except Exception:  # noqa: BLE001
        pass
    return False


def _check_xui_udp_port(port: int, xui_db: Path = Path("/etc/x-ui/x-ui.db")) -> str | None:
    if not xui_db.is_file():
        return None
    try:
        conn = sqlite3.connect(str(xui_db), timeout=2.0)
        inb = conn.execute(
            "SELECT remark FROM inbounds WHERE enable = 1 AND port = ?",
            (int(port),),
        ).fetchone()
        conn.close()
        if inb:
            return f"Port {port}/udp is already in use by 3X-UI inbound '{inb[0]}'."
    except Exception:  # noqa: BLE001
        pass
    return None


def check_udp_port_conflict(
    port: int,
    modules_root: Path = Path("/opt/bluefalcon"),
    ignore_current_port: int | None = None,
) -> str | None:
    """Return a human-readable conflict description if `port/udp` is taken, else None."""
    if ignore_current_port is not None and int(ignore_current_port) == int(port):
        return None

    ovpn_row = _read_sqlite_single(
        modules_root / "openvpn" / "data" / "openvpn.db",
        "SELECT protocol, port, is_installed FROM settings WHERE id = 1",
    )
    if (
        ovpn_row
        and int(ovpn_row[2]) == 1
        and str(ovpn_row[0]).lower() == "udp"
        and int(ovpn_row[1]) == int(port)
    ):
        return f"Port {port}/udp is already in use by BlueFalcon Server OpenVPN."

    awg_row = _read_sqlite_single(
        modules_root / "amneziawg" / "data" / "amneziawg.db",
        "SELECT port, is_installed FROM settings WHERE id = 1",
    )
    if awg_row and int(awg_row[1]) == 1 and int(awg_row[0]) == int(port):
        return f"Port {port}/udp is already in use by BlueFalcon Server AmneziaWG."

    xui_conflict = _check_xui_udp_port(int(port))
    if xui_conflict:
        return xui_conflict

    if _is_listening_udp(int(port)):
        return f"Port {port}/udp is already in use by another running service."

    return None


def _cli_main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("Usage: python3 -m core.ports <port> [ignore_port]")
        return 2
    try:
        port = int(argv[1])
    except ValueError:
        print("Invalid port.")
        return 1
    ign_port = int(argv[2]) if len(argv) > 2 and argv[2].strip().isdigit() else None
    conflict = check_udp_port_conflict(port, ignore_current_port=ign_port)
    if conflict:
        print(conflict)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(_cli_main(sys.argv))
