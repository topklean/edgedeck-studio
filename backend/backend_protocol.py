"""Shared local JSON-lines output; no worker or I/O on import."""
import json


def emit(data):
    print(json.dumps(data, ensure_ascii=False, allow_nan=False), flush=True)
