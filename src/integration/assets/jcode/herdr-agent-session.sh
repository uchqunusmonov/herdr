#!/bin/sh
# installed by herdr
# managed by herdr; reinstalling or updating the integration overwrites this file.
# add custom hooks beside this file instead of editing it.
# HERDR_INTEGRATION_ID=jcode
# HERDR_INTEGRATION_VERSION=1

set -eu

[ "${1:-}" = "session" ] || exit 0
[ "${HERDR_ENV:-}" = "1" ] || exit 0
[ -n "${HERDR_SOCKET_PATH:-}" ] || exit 0
[ -n "${HERDR_PANE_ID:-}" ] || exit 0
command -v python3 >/dev/null 2>&1 || exit 0

python3 - <<'PY' 2>/dev/null || true
import json
import os
import random
import socket
import time

source = "herdr:jcode"
pane_id = os.environ.get("HERDR_PANE_ID")
socket_path = os.environ.get("HERDR_SOCKET_PATH")
if not pane_id or not socket_path:
    raise SystemExit(0)

payload = {}
raw_payload = os.environ.get("JCODE_HOOK_PAYLOAD")
if raw_payload:
    try:
        parsed = json.loads(raw_payload)
        if isinstance(parsed, dict):
            payload = parsed
    except Exception:
        payload = {}


def field_text(env_key, payload_key):
    value = os.environ.get(env_key)
    if isinstance(value, str) and value.strip():
        return value.strip()
    fallback = payload.get(payload_key)
    if isinstance(fallback, str) and fallback.strip():
        return fallback.strip()
    return None


hook_event = field_text("JCODE_HOOK_EVENT", "event")
if hook_event not in (None, "session_start"):
    raise SystemExit(0)

session_id = field_text("JCODE_HOOK_SESSION_ID", "session_id")
if not session_id:
    raise SystemExit(0)

raw_source = field_text("JCODE_HOOK_SOURCE", "source")
source_map = {
    "create": "startup",
    "attach": "startup",
    "startup": "startup",
    "resume": "resume",
}
session_start_source = source_map.get(raw_source) if raw_source else None

request_id = f"{source}:{int(time.time() * 1000)}:{random.randrange(1_000_000):06d}"
report_seq = time.time_ns()
params = {
    "pane_id": pane_id,
    "source": source,
    "agent": "jcode",
    "seq": report_seq,
    "agent_session_id": session_id,
}
if session_start_source:
    params["session_start_source"] = session_start_source

request = {
    "id": request_id,
    "method": "pane.report_agent_session",
    "params": params,
}

try:
    client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    client.settimeout(0.5)
    client.connect(socket_path)
    client.sendall((json.dumps(request) + "\n").encode("utf-8"))
    try:
        client.recv(4096)
    except Exception:
        pass
    client.close()
except Exception:
    pass
PY
