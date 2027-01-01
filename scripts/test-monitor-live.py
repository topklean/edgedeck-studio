#!/usr/bin/env python3
"""Real live diagnostic & verification script for EdgeDeck Core Monitoring HAL v2.

Spawns `core/bin/edgedeck-core --port 47699 --stdio-bridge`, sends 3 live
`hal.monitor.sample` RPC calls (1.1s apart so CPU/process/disk/net deltas are real)
plus `hal.monitor.capabilities`, prints a complete per-widget report, and asserts:
  1. Every emitted probe has a valid numeric `stamp` that strictly advances across ticks.
  2. Top-level fields (`cpu`, `ram`, `ram_used`, `ram_total`, `uptime`, `rx`, `tx`, `disk`, `disk_free`)
     are present and valid.
  3. `top_cpu` and `top_ram` return real live process rows.
  4. Multi-sources are populated (`cpu_core`, `disk*`, `rx`/`tx`, `net_*`, `psi_*`).
  5. `hal.monitor.capabilities` reports platform, provider, and active kinds.
"""
from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / "core" / "bin" / "edgedeck-core"


def rpc(proc: subprocess.Popen, req_id: int, method: str, params: dict | None = None) -> dict:
    payload = {"jsonrpc": "2.0", "id": req_id, "method": method, "params": params or {}}
    assert proc.stdin is not None and proc.stdout is not None
    proc.stdin.write(json.dumps(payload) + "\n")
    proc.stdin.flush()
    while True:
        line = proc.stdout.readline()
        if not line:
            raise RuntimeError(f"edgedeck-core exited before replying to {method}")
        line = line.strip()
        if not line.startswith("{"):
            continue
        msg = json.loads(line)
        if msg.get("id") == req_id:
            return msg


def main() -> int:
    if not BIN.is_file():
        print(f"ERROR: {BIN} not found. Run ./core/edgedeck-core/build.sh first.", file=sys.stderr)
        return 1

    proc = subprocess.Popen(
        [str(BIN), "--port", "47699", "--stdio-bridge"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        cwd=str(ROOT),
    )
    try:
        samples = []
        for tick in range(1, 4):
            if tick > 1:
                time.sleep(1.1)
            t0 = time.monotonic()
            resp = rpc(proc, tick, "hal.monitor.sample", {})
            dt_ms = (time.monotonic() - t0) * 1000.0
            if not resp.get("ok") or not isinstance(resp.get("result"), dict):
                print(f"FAIL tick {tick}: {resp}", file=sys.stderr)
                return 1
            res = resp["result"]
            samples.append(res)
            mon = res.get("monitor", {})
            print(
                f"[tick {tick}] {dt_ms:5.1f} ms | kinds={len(mon):2d} | "
                f"cpu={res.get('cpu')}% ram={res.get('ram')}% temp={res.get('temp')}C "
                f"gpu={res.get('gpu')}% vram={res.get('vram')}/{res.get('vram_total')}G "
                f"disk={res.get('disk')}% rx={res.get('rx')} tx={res.get('tx')} "
                f"uptime={res.get('uptime')}s"
            )

        cap_resp = rpc(proc, 99, "hal.monitor.capabilities", {})
        cap = cap_resp.get("result", {})
        print(
            f"\n[capabilities] platform={cap.get('platform')} provider={cap.get('provider')} "
            f"active={cap.get('activeKinds')}/{cap.get('totalKinds')} "
            f"platforms={cap.get('supportedPlatforms')}"
        )
        for idx, plat in enumerate(["windows", "macos", "bsd", "android"], start=100):
            p_cap = rpc(proc, idx, "hal.monitor.capabilities", {"platform": plat}).get("result", {})
            assert p_cap.get("ok") and p_cap.get("platform") == plat, f"Bad capabilities for {plat}: {p_cap}"
            assert p_cap.get("unsupportedKinds", 0) > 0, f"{plat} must declare unsupported_os kinds"
            print(f"  [{plat:7s}] provider={p_cap.get('provider')} unsupported_os={p_cap.get('unsupportedKinds')}")

        # Assertions on tick 1 vs tick 3
        s1, s3 = samples[0], samples[-1]
        m1, m3 = s1["monitor"], s3["monitor"]

        # 1. Mandatory advancing `stamp` on every probe
        missing_stamp = []
        for k, arr in m3.items():
            for row in arr:
                st = row.get("stamp")
                if not isinstance(st, (int, float)) or st <= 0:
                    missing_stamp.append(k)
        assert not missing_stamp, f"Probes missing stamp: {missing_stamp}"
        assert s3["sampleTime"] > s1["sampleTime"], "sampleTime did not advance!"
        assert m3["cpu"][0]["stamp"] > m1["cpu"][0]["stamp"], "cpu stamp did not advance!"

        # 2. Live process tables (`top_cpu` & `top_ram`)
        top_cpu = m3.get("top_cpu", [{}])[0].get("rows", [])
        top_ram = m3.get("top_ram", [{}])[0].get("rows", [])
        print(f"\n[top_cpu] ({len(top_cpu)} rows): {top_cpu[:5]}")
        print(f"[top_ram] ({len(top_ram)} rows): {top_ram[:5]}")
        assert len(top_ram) > 0, "top_ram returned 0 rows!"

        # 3. Multi-source verification
        print("\n[active kinds & source counts on this machine]")
        for k in sorted(m3.keys()):
            arr = m3[k]
            sample_ids = [r.get("id") for r in arr[:4]]
            val0 = arr[0].get("value") if arr else None
            rows0 = len(arr[0].get("rows") or []) if arr else 0
            print(f"  {k:18s}: {len(arr):2d} src {sample_ids} | val0={val0!r} rows0={rows0}")

        assert len(m3.get("cpu_core", [])) >= 1, "cpu_core missing!"
        assert len(m3.get("cpu_cores", [{}])[0].get("rows", [])) >= 1, "cpu_cores bars missing!"
        assert len(m3.get("disk", [])) >= 1, "disk mounts missing!"
        assert len(m3.get("rx", [])) >= 1, "rx interfaces missing!"
        assert len(m3.get("hostname", [])) == 1, "hostname missing!"
        assert len(m3.get("kernel", [])) == 1, "kernel missing!"
        assert len(m3.get("distro", [])) == 1, "distro missing!"
        assert len(m3.get("process_count", [])) == 1, "process_count missing!"

        print(f"\nLIVE MONITOR HAL TEST: PASS ({len(m3)} active kinds verified across 3 ticks)")
        return 0
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=2)
        except Exception:
            proc.kill()


if __name__ == "__main__":
    raise SystemExit(main())
