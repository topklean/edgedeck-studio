#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

BIN="core/bin/edgedeck-core"
PORT="${1:-47629}"
SDK="${TENOR_SDK:-tenor}"

if [[ ! -x "$BIN" ]]; then
    echo "Building edgedeck-core first..."
    ./core/edgedeck-core/build.sh
fi

if [[ -z "${TENOR_STDLIB:-}" ]]; then
    for candidate in "core/bin/tenor-stdlib.folio" "$SDK/bin/tenor-stdlib.folio" "$SDK/lib/tenor-stdlib.folio"; do
        if [[ -f "$candidate" ]]; then
            export TENOR_STDLIB="$PWD/$candidate"
            break
        fi
    done
fi

echo "=== 1. One-shot CLI test (core.ping + plugin.list + plugin.call + isolated profiles) ==="
TMP_CFG="$(mktemp -d)"
"$BIN" --config-dir "$TMP_CFG" --once '{"id":1,"method":"core.ping"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":2,"method":"plugin.list"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":3,"method":"plugin.call","params":{"plugin":"hello_counter","method":"onTrigger","arg":"POC"}}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":4,"method":"profiles.list"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":5,"method":"profiles.dashboard.save","params":{"dashboard":{"schemaVersion":1,"pages":[{"pid":"p1","name":"Main","widgets":[]}]}}}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":6,"method":"profiles.dashboard.load"}'
"$BIN" --config-dir "$TMP_CFG" --once "{\"id\":7,\"method\":\"fs.list\",\"params\":{\"dir\":\"$TMP_CFG\",\"mode\":\"file\"}}"
"$BIN" --config-dir "$TMP_CFG" --once "{\"id\":8,\"method\":\"macros.save\",\"params\":{\"path\":\"$TMP_CFG/macros.json\",\"macros\":{\"schemaVersion\":1,\"macros\":[{\"id\":\"m1\",\"name\":\"Demo\",\"mode\":\"sequence\",\"steps\":[{\"actionType\":\"macro_delay\",\"params\":{\"ms\":500}}]}]}}}"
"$BIN" --config-dir "$TMP_CFG" --once "{\"id\":9,\"method\":\"macros.load\",\"params\":{\"path\":\"$TMP_CFG/macros.json\"}}"
"$BIN" --config-dir "$TMP_CFG" --once "{\"id\":10,\"method\":\"twitch.favorites.save\",\"params\":{\"path\":\"$TMP_CFG/favorites-test.json\",\"favorites\":{\"channels\":[\"test\"]}}}"
"$BIN" --config-dir "$TMP_CFG" --once "{\"id\":11,\"method\":\"twitch.favorites.load\",\"params\":{\"path\":\"$TMP_CFG/favorites-test.json\"}}"
"$BIN" --config-dir "$TMP_CFG" --once '{"id":12,"method":"music.dsp.bench","params":{"samples":262144}}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":13,"method":"sd.renderKeySvg","params":{"size":96,"title":"LIVE","subtitle":"OBS","active":true}}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":14,"method":"hal.info"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":15,"method":"hal.metrics"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":16,"method":"hal.display.list"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":17,"method":"hal.audio.list"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":18,"method":"hal.media.list"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":19,"method":"sd.config.save","params":{"config":{"schemaVersion":1,"devices":{}}}}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":20,"method":"sd.config.load"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":21,"method":"hal.camera.config.save","params":{"config":{"schemaVersion":1,"presets":[]}}}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":22,"method":"hal.camera.config.load"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":23,"method":"hal.monitor.sample"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":24,"method":"music.library.stats"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":25,"method":"core.webdeckInfo"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":26,"method":"deck.command","params":{"action":"next"}}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":27,"method":"obs.config.save","params":{"config":{"host":"127.0.0.1","port":4455}}}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":28,"method":"obs.config.load"}'
"$BIN" --config-dir "$TMP_CFG" --once '{"id":29,"method":"twitch.chat.status"}'
"$BIN" --config-dir "$TMP_CFG" --once "{\"id\":30,\"method\":\"plugins.discover\",\"params\":{\"repoRoot\":\"$PWD\",\"includeUser\":false}}"
rm -rf "$TMP_CFG"

echo ""
echo "=== 2. Daemon startup, RAM (VmRSS / RssAnon) & WebSocket JSON-RPC benchmark ==="
LOG_FILE="$(mktemp)"
TMP_DAEMON_CFG="$(mktemp -d)"
"$BIN" --host 127.0.0.1 --port "$PORT" --config-dir "$TMP_DAEMON_CFG" > "$LOG_FILE" 2>&1 &
PID=$!
trap 'kill "$PID" 2>/dev/null || true; rm -rf "$LOG_FILE" "$TMP_DAEMON_CFG"' EXIT

for _ in $(seq 1 50); do
    if grep -q '"core.ready"' "$LOG_FILE" 2>/dev/null; then
        break
    fi
    sleep 0.05
done

cat "$LOG_FILE"
echo "--- Memory (/proc/$PID/status) ---"
grep -E '^(VmRSS|RssAnon|VmSize|Threads):' "/proc/$PID/status" || true

python3 - "$PORT" <<'PY'
import base64, hashlib, json, os, socket, struct, sys, time

port = int(sys.argv[1])
s = socket.create_connection(("127.0.0.1", port), timeout=5)
key = base64.b64encode(os.urandom(16)).decode()
req = (
    f"GET /ws HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\n"
    f"Upgrade: websocket\r\nConnection: Upgrade\r\n"
    f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n"
)
s.sendall(req.encode())
resp = b""
while b"\r\n\r\n" not in resp:
    resp += s.recv(4096)
head, leftover = resp.split(b"\r\n\r\n", 1)
assert b"101" in head.splitlines()[0], f"Handshake failed: {head!r}"
rx_buf = bytearray(leftover)

def send_text(text):
    data = text.encode("utf-8")
    mask = os.urandom(4)
    header = bytearray([0x81])
    n = len(data)
    if n < 126:
        header.append(0x80 | n)
    elif n < 65536:
        header.append(0x80 | 126)
        header += struct.pack("!H", n)
    else:
        header.append(0x80 | 127)
        header += struct.pack("!Q", n)
    header += mask
    masked = bytes(b ^ mask[i % 4] for i, b in enumerate(data))
    s.sendall(header + masked)

def recv_text():
    def read_exact(k):
        while len(rx_buf) < k:
            chunk = s.recv(4096)
            if not chunk:
                raise EOFError("closed")
            rx_buf.extend(chunk)
        out = bytes(rx_buf[:k])
        del rx_buf[:k]
        return out
    h = read_exact(2)
    opcode = h[0] & 0x0F
    rsv1 = (h[0] & 0x40) != 0
    masked = (h[1] & 0x80) != 0
    length = h[1] & 0x7F
    if length == 126:
        length = struct.unpack("!H", read_exact(2))[0]
    elif length == 127:
        length = struct.unpack("!Q", read_exact(8))[0]
    mask_key = read_exact(4) if masked else None
    payload = read_exact(length)
    if mask_key:
        payload = bytes(b ^ mask_key[i % 4] for i, b in enumerate(payload))
    if rsv1:
        import zlib
        payload = zlib.decompress(payload + b"\x00\x00\xff\xff", -zlib.MAX_WBITS)
    try:
        return payload.decode("utf-8")
    except UnicodeDecodeError as e:
        raise RuntimeError(f"WS frame decode error: h={h.hex()} opcode={opcode} rsv1={rsv1} masked={masked} len={length} payload[:32]={payload[:32].hex()}") from e

hello = json.loads(recv_text())
print("WS Hello:", hello.get("event"), "pluginsLoaded=", hello.get("data", {}).get("pluginsLoaded"))

latencies = []
for i in range(1, 101):
    t0 = time.perf_counter()
    send_text(json.dumps({"id": i, "method": "core.ping"}))
    r = json.loads(recv_text())
    assert r.get("ok") is True and r.get("id") == i
    latencies.append((time.perf_counter() - t0) * 1000.0)

latencies.sort()
print(f"WS core.ping (100 calls): median={latencies[50]:.3f} ms, p95={latencies[95]:.3f} ms, min={latencies[0]:.3f} ms")

t0 = time.perf_counter()
send_text(json.dumps({"id": 200, "method": "plugin.call", "params": {"plugin": "hello_counter", "method": "onTrigger", "arg": "WS"}}))
pr1 = json.loads(recv_text())
t1 = (time.perf_counter() - t0) * 1000.0
send_text(json.dumps({"id": 201, "method": "plugin.call", "params": {"plugin": "hello_counter", "method": "onTrigger", "arg": "WS"}}))
pr2 = json.loads(recv_text())
print(f"Plugin call #1 ({t1:.3f} ms):", pr1)
print("Plugin call #2 (state persisted):", pr2)
s.close()
PY

echo "--- Memory after 102 WS calls (/proc/$PID/status) ---"
grep -E '^(VmRSS|RssAnon|VmSize|Threads):' "/proc/$PID/status" || true
