"""Hourly expiry enforcement for BlueFalcon Server WireGuard peers."""

from __future__ import annotations

import subprocess
import time
from pathlib import Path

from .db import DEFAULT_DB_PATH, delete_peer, list_peers

MODULE_DIR = Path(__file__).resolve().parent.parent
PEER_OPS = MODULE_DIR / "core" / "peer_ops.sh"


def enforce_expiries(
    db_path: Path = DEFAULT_DB_PATH,
    apply_wg: bool = True,
) -> list[str]:
    """Remove all WireGuard peers whose exp_ts has passed. Returns removed peer names."""
    now = int(time.time())
    removed: list[str] = []

    for peer in list_peers(db_path):
        exp_ts = int(peer.get("exp_ts") or 0)
        if exp_ts > 0 and exp_ts < now:
            sys_name = peer["system_name"]
            pub_key = peer.get("pub_key") or ""
            if apply_wg and PEER_OPS.is_file():
                subprocess.run(
                    ["bash", str(PEER_OPS), "delete_peer", sys_name, pub_key],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    check=False,
                )
            delete_peer(sys_name, db_path=db_path)
            removed.append(sys_name)

    return removed


if __name__ == "__main__":
    enforce_expiries()
