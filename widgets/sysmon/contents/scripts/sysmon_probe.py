#!/usr/bin/env python3
"""Zero-dependency system telemetry probe for Plasma2000 System Monitor.

Reads CPU (/proc/stat + hwmon temp), RAM/Swap (/proc/meminfo), GPU (nvidia-smi or AMD DRM sysfs),
and Network throughput (/proc/net/dev) using RAM-backed $XDG_RUNTIME_DIR state for exact deltas.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

STATE_FILE = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp") / "plasma2000-sysmon-state.json"


def _load_state() -> dict[str, Any]:
    try:
        if STATE_FILE.exists():
            return json.loads(STATE_FILE.read_text(encoding="utf-8"))
    except Exception:
        pass
    return {}


def _save_state(data: dict[str, Any]) -> None:
    try:
        tmp = STATE_FILE.with_suffix(".tmp")
        tmp.write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")
        tmp.replace(STATE_FILE)
    except Exception:
        pass


def _read_cpu(prev: dict[str, Any]) -> tuple[float, dict[str, int]]:
    line = Path("/proc/stat").read_text(encoding="utf-8").splitlines()[0]
    parts = [int(x) for x in line.split()[1:]]
    idle = parts[3] + (parts[4] if len(parts) > 4 else 0)
    total = sum(parts)
    cur = {"idle": idle, "total": total}
    if prev and "total" in prev:
        dt = total - int(prev["total"])
        di = idle - int(prev["idle"])
        if dt > 0:
            return round(max(0.0, min(100.0, (1.0 - di / dt) * 100.0)), 1), cur
    return 0.0, cur


def _read_cpu_temp() -> int | None:
    hwmon_root = Path("/sys/class/hwmon")
    preferred = ("k10temp", "coretemp", "zenpower", "acpitz")
    found: dict[str, int] = {}
    if hwmon_root.exists():
        for d in hwmon_root.iterdir():
            try:
                name = (d / "name").read_text(encoding="utf-8").strip().lower()
                for tfile in sorted(d.glob("temp*_input")):
                    val = int(tfile.read_text(encoding="utf-8").strip())
                    c = round(val / 1000.0)
                    if 10 <= c <= 120:
                        found.setdefault(name, c)
                        break
            except Exception:
                continue
    for p in preferred:
        if p in found:
            return found[p]
    return next(iter(found.values()), None)


def _read_mem() -> dict[str, Any]:
    vals: dict[str, int] = {}
    for line in Path("/proc/meminfo").read_text(encoding="utf-8").splitlines():
        if ":" not in line:
            continue
        k, rest = line.split(":", 1)
        toks = rest.strip().split()
        if toks:
            try:
                vals[k] = int(toks[0])
            except ValueError:
                pass
    total_kb = vals.get("MemTotal", 1)
    avail_kb = vals.get("MemAvailable", vals.get("MemFree", 0))
    used_kb = max(0, total_kb - avail_kb)
    return {
        "usedGb": round(used_kb / 1048576.0, 1),
        "totalGb": round(total_kb / 1048576.0, 1),
        "pct": round((used_kb / total_kb) * 100.0, 1),
    }


def _read_gpu() -> dict[str, Any]:
    nv = shutil.which("nvidia-smi")
    if nv:
        try:
            out = subprocess.check_output(
                [
                    nv,
                    "--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw",
                    "--format=csv,noheader,nounits",
                ],
                text=True,
                timeout=3,
                stderr=subprocess.DEVNULL,
            ).strip()
            if out:
                cols = [c.strip() for c in out.splitlines()[0].split(",")]
                util = float(cols[1]) if len(cols) > 1 and cols[1] != "[N/A]" else 0.0
                v_used = float(cols[2]) if len(cols) > 2 else 0.0
                v_tot = max(1.0, float(cols[3])) if len(cols) > 3 else 1.0
                temp = int(float(cols[4])) if len(cols) > 4 and cols[4] != "[N/A]" else None
                pwr = round(float(cols[5])) if len(cols) > 5 and cols[5] != "[N/A]" else None
                return {
                    "available": True,
                    "name": cols[0].replace("NVIDIA GeForce ", "").replace("NVIDIA ", ""),
                    "pct": round(util, 1),
                    "vramUsedGb": round(v_used / 1024.0, 1),
                    "vramTotalGb": round(v_tot / 1024.0, 1),
                    "vramPct": round((v_used / v_tot) * 100.0, 1),
                    "tempC": temp,
                    "powerW": pwr,
                }
        except Exception:
            pass

    # AMD DRM sysfs fallback
    for card in sorted(Path("/sys/class/drm").glob("card*/device")):
        busy = card / "gpu_busy_percent"
        if busy.exists():
            try:
                util = float(busy.read_text(encoding="utf-8").strip())
                v_used = int((card / "mem_info_vram_used").read_text().strip()) if (card / "mem_info_vram_used").exists() else 0
                v_tot = int((card / "mem_info_vram_total").read_text().strip()) if (card / "mem_info_vram_total").exists() else 1
                temp = None
                for tfile in card.glob("hwmon/hwmon*/temp1_input"):
                    temp = round(int(tfile.read_text().strip()) / 1000.0)
                    break
                return {
                    "available": True,
                    "name": "AMD GPU",
                    "pct": round(util, 1),
                    "vramUsedGb": round(v_used / (1024**3), 1),
                    "vramTotalGb": round(v_tot / (1024**3), 1),
                    "vramPct": round((v_used / max(1, v_tot)) * 100.0, 1),
                    "tempC": temp,
                    "powerW": None,
                }
            except Exception:
                pass

    return {"available": False, "name": "", "pct": 0.0, "vramUsedGb": 0.0, "vramTotalGb": 0.0, "vramPct": 0.0, "tempC": None, "powerW": None}


def _fmt_rate(bps: float) -> str:
    if bps >= 1048576:
        return f"{bps / 1048576.0:.1f} MB/s"
    if bps >= 1024:
        return f"{bps / 1024.0:.0f} KB/s"
    return f"{bps:.0f} B/s"


def _read_net(prev: dict[str, Any], dt: float) -> tuple[dict[str, Any], dict[str, int]]:
    rx_tot = 0
    tx_tot = 0
    for line in Path("/proc/net/dev").read_text(encoding="utf-8").splitlines()[2:]:
        if ":" not in line:
            continue
        iface, rest = line.split(":", 1)
        iface = iface.strip()
        if iface == "lo" or iface.startswith(("docker", "br-", "veth", "virbr")):
            continue
        cols = rest.split()
        if len(cols) >= 9:
            rx_tot += int(cols[0])
            tx_tot += int(cols[8])
    cur = {"rx": rx_tot, "tx": tx_tot}
    rx_bps = 0.0
    tx_bps = 0.0
    if prev and dt > 0.2 and "rx" in prev:
        rx_bps = max(0.0, (rx_tot - int(prev["rx"])) / dt)
        tx_bps = max(0.0, (tx_tot - int(prev["tx"])) / dt)
    return {
        "rxBps": round(rx_bps, 1),
        "txBps": round(tx_bps, 1),
        "rxText": _fmt_rate(rx_bps),
        "txText": _fmt_rate(tx_bps),
        "rxActive": rx_bps > 1500.0,
        "txActive": tx_bps > 1500.0,
    }, cur


def main() -> int:
    now = time.monotonic()
    prev = _load_state()
    dt = max(0.0, now - float(prev.get("ts", 0.0))) if prev else 0.0

    cpu_pct, cpu_cur = _read_cpu(prev.get("cpu", {}))
    net_info, net_cur = _read_net(prev.get("net", {}), dt)
    _save_state({"ts": now, "cpu": cpu_cur, "net": net_cur})

    load1, load5, _ = os.getloadavg()
    out = {
        "cpuPct": cpu_pct,
        "cpuTempC": _read_cpu_temp(),
        "loadAvg": f"{load1:.2f}",
        "mem": _read_mem(),
        "gpu": _read_gpu(),
        "net": net_info,
    }
    print(json.dumps(out, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
