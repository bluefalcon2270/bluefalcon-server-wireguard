"""Isolated SQLite database layer for BlueFalcon Server WireGuard (/opt/bluefalcon/wireguard/data/wireguard.db)."""

from __future__ import annotations

import os
import re
import sqlite3
import sys
import time
from pathlib import Path
from typing import Any

MODULE_DIR = Path(__file__).resolve().parent.parent
DEFAULT_DB_PATH = Path(
    os.environ.get("BF_WG_DB_PATH", str(MODULE_DIR / "data" / "wireguard.db"))
)

VALID_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]{0,31}$")


def next_default_username(db_path: Path = DEFAULT_DB_PATH) -> str:
    """Return the first unused default username: User1, User2, User3, ..."""
    init_db(db_path)
    existing = {p["system_name"].lower() for p in list_peers(db_path)}
    idx = 1
    while f"user{idx}" in existing:
        idx += 1
    return f"User{idx}"


def sanitize_peer_name(raw: str) -> str:
    cleaned = re.sub(r"[^A-Za-z0-9_.-]", "_", raw.strip())
    cleaned = cleaned.lstrip("._-")[:32]
    if not cleaned or not VALID_NAME_RE.match(cleaned):
        raise ValueError("Peer name must start with a letter or digit (1-32 safe characters).")
    return cleaned


def get_connection(db_path: Path = DEFAULT_DB_PATH) -> sqlite3.Connection:
    db_path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(db_path), timeout=5.0)
    conn.row_factory = sqlite3.Row
    return conn


def init_db(db_path: Path = DEFAULT_DB_PATH) -> None:
    conn = get_connection(db_path)
    try:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS settings (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                port INTEGER NOT NULL DEFAULT 51820,
                dns TEXT NOT NULL DEFAULT '1.1.1.1',
                dns2 TEXT NOT NULL DEFAULT '8.8.8.8',
                public_ip TEXT NOT NULL DEFAULT '',
                is_installed INTEGER NOT NULL DEFAULT 0
            )
            """
        )
        conn.execute("INSERT OR IGNORE INTO settings (id) VALUES (1)")
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS peers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                system_name TEXT UNIQUE NOT NULL,
                display_name TEXT NOT NULL,
                pub_key TEXT NOT NULL DEFAULT '',
                ip_v4 TEXT UNIQUE NOT NULL,
                ip_v6 TEXT UNIQUE NOT NULL,
                status TEXT NOT NULL DEFAULT 'active',
                exp_ts INTEGER NOT NULL DEFAULT 0,
                rx INTEGER NOT NULL DEFAULT 0,
                tx INTEGER NOT NULL DEFAULT 0,
                created_at INTEGER NOT NULL DEFAULT 0
            )
            """
        )
        conn.commit()
    finally:
        conn.close()


def get_settings(db_path: Path = DEFAULT_DB_PATH) -> dict[str, Any]:
    init_db(db_path)
    conn = get_connection(db_path)
    try:
        row = conn.execute("SELECT * FROM settings WHERE id = 1").fetchone()
        return dict(row) if row else {}
    finally:
        conn.close()


def update_settings(db_path: Path = DEFAULT_DB_PATH, **kwargs: Any) -> dict[str, Any]:
    init_db(db_path)
    allowed = {"port", "dns", "dns2", "public_ip", "is_installed"}
    updates = {k: v for k, v in kwargs.items() if k in allowed}
    if not updates:
        return get_settings(db_path)

    cols = ", ".join(f"{k} = ?" for k in updates)
    vals = list(updates.values())
    conn = get_connection(db_path)
    try:
        conn.execute(f"UPDATE settings SET {cols} WHERE id = 1", vals)
        conn.commit()
    finally:
        conn.close()
    return get_settings(db_path)


def list_peers(db_path: Path = DEFAULT_DB_PATH) -> list[dict[str, Any]]:
    init_db(db_path)
    conn = get_connection(db_path)
    try:
        rows = conn.execute("SELECT * FROM peers ORDER BY id ASC").fetchall()
        return [dict(r) for r in rows]
    finally:
        conn.close()


def get_peer(system_name: str, db_path: Path = DEFAULT_DB_PATH) -> dict[str, Any] | None:
    init_db(db_path)
    conn = get_connection(db_path)
    try:
        row = conn.execute(
            "SELECT * FROM peers WHERE system_name = ?", (system_name,)
        ).fetchone()
        return dict(row) if row else None
    finally:
        conn.close()


def allocate_next_ips(db_path: Path = DEFAULT_DB_PATH) -> tuple[str, str]:
    """Allocate the next unused dual-stack peer IP pair (10.7.0.2..254 & fd42:42:42:43::2..254)."""
    init_db(db_path)
    used_v4 = {p["ip_v4"] for p in list_peers(db_path)}
    for octet in range(2, 255):
        cand_v4 = f"10.7.0.{octet}"
        if cand_v4 not in used_v4:
            return cand_v4, f"fd42:42:42:43::{octet}"
    raise RuntimeError("No available IP addresses left in 10.7.0.0/24 subnet.")


def add_peer(
    display_name: str,
    pub_key: str = "",
    exp_days: int = 0,
    ip_v4: str | None = None,
    ip_v6: str | None = None,
    db_path: Path = DEFAULT_DB_PATH,
) -> dict[str, Any]:
    init_db(db_path)
    clean_display = display_name.strip()
    if not clean_display:
        raise ValueError("Peer name is required.")
    sys_name = sanitize_peer_name(clean_display)

    if not ip_v4 or not ip_v6:
        ip_v4, ip_v6 = allocate_next_ips(db_path)

    now = int(time.time())
    exp_ts = now + (int(exp_days) * 86400) if int(exp_days) > 0 else 0

    conn = get_connection(db_path)
    try:
        conn.execute(
            """
            INSERT INTO peers (system_name, display_name, pub_key, ip_v4, ip_v6, status, exp_ts, rx, tx, created_at)
            VALUES (?, ?, ?, ?, ?, 'active', ?, 0, 0, ?)
            """,
            (sys_name, clean_display, pub_key.strip(), ip_v4, ip_v6, exp_ts, now),
        )
        conn.commit()
    except sqlite3.IntegrityError as exc:
        raise ValueError(f"Peer '{sys_name}' already exists.") from exc
    finally:
        conn.close()

    peer = get_peer(sys_name, db_path)
    assert peer is not None
    return peer


def set_peer_pub_key(
    system_name: str, pub_key: str, db_path: Path = DEFAULT_DB_PATH
) -> None:
    init_db(db_path)
    conn = get_connection(db_path)
    try:
        conn.execute(
            "UPDATE peers SET pub_key = ? WHERE system_name = ?",
            (pub_key.strip(), system_name),
        )
        conn.commit()
    finally:
        conn.close()


def toggle_peer_status(system_name: str, db_path: Path = DEFAULT_DB_PATH) -> str:
    init_db(db_path)
    conn = get_connection(db_path)
    try:
        row = conn.execute(
            "SELECT status FROM peers WHERE system_name = ?", (system_name,)
        ).fetchone()
        if not row:
            raise KeyError(f"Peer '{system_name}' not found.")
        new_status = "paused" if row["status"] != "paused" else "active"
        conn.execute(
            "UPDATE peers SET status = ? WHERE system_name = ?",
            (new_status, system_name),
        )
        conn.commit()
        return new_status
    finally:
        conn.close()


def delete_peer(system_name: str, db_path: Path = DEFAULT_DB_PATH) -> bool:
    init_db(db_path)
    conn = get_connection(db_path)
    try:
        cur = conn.execute("DELETE FROM peers WHERE system_name = ?", (system_name,))
        conn.commit()
        return cur.rowcount > 0
    finally:
        conn.close()


def reset_all_peers(db_path: Path = DEFAULT_DB_PATH) -> None:
    init_db(db_path)
    conn = get_connection(db_path)
    try:
        conn.execute("DELETE FROM peers")
        conn.execute("UPDATE settings SET is_installed = 0 WHERE id = 1")
        conn.commit()
    finally:
        conn.close()


def _cli_main(argv: list[str]) -> int:
    init_db()
    if len(argv) < 2:
        print("Usage: python3 -m core.db <get|set-install|reset>")
        return 1
    cmd = argv[1]
    if cmd == "get":
        st = get_settings()
        key = argv[2] if len(argv) > 2 else ""
        if key:
            print(st.get(key, ""))
        else:
            for k, v in st.items():
                print(f"{k}={v}")
        return 0
    if cmd == "set-install":
        update_settings(
            port=int(argv[2]),
            dns=argv[3],
            dns2=argv[4],
            public_ip=argv[5],
            is_installed=int(argv[6]),
        )
        return 0
    if cmd == "next-user":
        print(next_default_username())
        return 0
    if cmd == "count":
        print(len(list_peers()))
        return 0
    if cmd == "list-rebuild":
        for p in list_peers():
            print(f"{p['system_name']}\t{p['ip_v4']}\t{p['ip_v6']}\t{p['status']}")
        return 0
    if cmd == "reset":
        reset_all_peers()
        return 0
    return 1


if __name__ == "__main__":
    raise SystemExit(_cli_main(sys.argv))
